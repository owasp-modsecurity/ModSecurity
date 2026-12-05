### FILES_TMP_CONTENT holds the content of each uploaded file

# Content check: the value must be exactly the 10 uploaded bytes (value and
# length). This case is not a regression guard for the out-of-bounds store:
# it also passes without the fix on a normal build, because the stray NUL of
# the old code lands in unused pool memory. Only a build with AddressSanitizer
# (and APR pool debugging) reports that store for a small upload.
{
	type => "target",
	comment => "FILES_TMP_CONTENT (whole content, correct length)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecTmpDir "$ENV{TEMP_DIR}"
		SecTmpSaveUploadedFiles On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule FILES_TMP_CONTENT "\@streq 0123456789" "id:1,phase:2,deny,status:403,t:none"
	),
	match_log => {
		debug => [ qr/Target value: "0123456789"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "multipart/form-data; boundary=0000",
		],
		normalize_raw_request_data(
			q(
				--0000
				Content-Disposition: form-data; name="upload"; filename="a.txt"

				0123456789
				--0000--
			),
		),
	),
},

# The terminator of the copy of one file must not land in the copy of another.
# Before the fix it was stored at offset 2 * length instead of length. With
# 64-bit Linux and the APR 1.7 pool allocator on a freshly started server, the
# copy of the 150000-byte "b" gets its own 151552-byte pool node directly below
# the node holding the copy of "a", so the stray NUL hit
# a_copy[2 * 150000 - 151552] = a_copy[148448], the first byte of the
# signature, and the rule no longer matched. This depends on the pool layout:
# with another APR version, pointer width, allocator or server (IIS,
# standalone) the offset differs and this case can pass even without the fix.
# The layout-independent check is a build with AddressSanitizer, which reports
# the old store for any upload size.
{
	type => "target",
	comment => "FILES_TMP_CONTENT (signature in the first file, second file of 150000 bytes)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecTmpDir "$ENV{TEMP_DIR}"
		SecTmpSaveUploadedFiles On
		SecRule FILES_TMP_CONTENT "\@contains EICAR-STANDARD-ANTIVIRUS-TEST-FILE" "id:1,phase:2,deny,status:403,t:none"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "multipart/form-data; boundary=0000",
		],
		qq(--0000\r\nContent-Disposition: form-data; name="a"; filename="a.bin"\r\n\r\n)
		. ("A" x 148448) . "EICAR-STANDARD-ANTIVIRUS-TEST-FILE" . ("A" x 251518)
		. qq(\r\n--0000\r\nContent-Disposition: form-data; name="b"; filename="b.bin"\r\n\r\n)
		. ("B" x 150000)
		. qq(\r\n--0000--\r\n),
	),
},

# Short read: the temporary file holds fewer bytes than the part length.
# The only way to get there from a request is a separate defect of the
# multipart parser: with SecUploadFileLimit 1 only the first buffer of the
# file is written to disk, but the part length still counts the whole file.
# When that defect is fixed in msc_multipart.c, the file will be complete and
# this case must be rewritten or dropped.
# FILES_TMP_CONTENT must still be created from what is on disk (the 403), and
# the short read is logged at debug level 4 only (not in the error log). The
# 403 is also returned without the fix (the old stray NUL stays inside the
# 10001-byte buffer here), so this case checks the new log message, not the
# read bound.
{
	type => "target",
	comment => "FILES_TMP_CONTENT (temporary file shorter than the part, SecUploadFileLimit 1)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecTmpDir "$ENV{TEMP_DIR}"
		SecTmpSaveUploadedFiles On
		SecUploadFileLimit 1
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRule FILES_TMP_CONTENT "\@rx ^C{1,9999}\$" "id:1,phase:2,deny,status:403,t:none"
	),
	match_log => {
		debug => [ qr/\[4\] Variable FILES_TMP_CONTENT:upload: read \d+ of 10000 bytes from temporary file /, 1 ],
		-error => [ qr/Variable FILES_TMP_CONTENT:upload: read /, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "multipart/form-data; boundary=0000",
		],
		qq(--0000\r\nContent-Disposition: form-data; name="upload"; filename="c.bin"\r\n\r\n)
		. ("C" x 10000)
		. qq(\r\n--0000--\r\n),
	),
},

# Binary content: CR LF, 0x1A and an embedded NUL must reach the rule
# unchanged, and the value length must come from the bytes read, not from
# strlen(). The temporary file is read in binary mode ("rb"); on Windows
# (IIS) the old text-mode read turned CR LF into LF and stopped at 0x1A. On
# POSIX both modes are the same, so this case passes without the fix there;
# it pins the behaviour.
{
	type => "target",
	comment => "FILES_TMP_CONTENT (binary content: CR LF, 0x1A, NUL)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecTmpDir "$ENV{TEMP_DIR}"
		SecTmpSaveUploadedFiles On
		SecRule FILES_TMP_CONTENT "\@rx \\A\\x1aA\\r\\nB\\x1aC\\x00D\\r\\n\\z" "id:1,phase:2,deny,status:403,t:none"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "multipart/form-data; boundary=0000",
		],
		qq(--0000\r\nContent-Disposition: form-data; name="upload"; filename="d.bin"\r\n\r\n)
		. "\x1aA\r\nB\x1aC\x00D\r\n"
		. qq(\r\n--0000--\r\n),
	),
},
# A temporary file the server cannot read back (SecUploadFileMode 0200 makes it
# write-only): the variable is not created, and the failure must reach the
# error log with the debug log off. Needs a test server that does not run as
# root (root reads the file anyway, and the rule then denies).
{
	type => "target",
	comment => "FILES_TMP_CONTENT (temporary file not readable, logged without debug log)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecTmpDir "$ENV{TEMP_DIR}"
		SecTmpSaveUploadedFiles On
		SecUploadFileMode 0200
		SecDebugLogLevel 0
		SecRule FILES_TMP_CONTENT "\@contains x" "id:500408,phase:2,deny,status:403,t:none"
	),
	match_log => {
		error => [ qr/Variable FILES_TMP_CONTENT:upload not created, failed to open temporary file/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "multipart/form-data; boundary=0000",
		],
		qq(--0000\r\nContent-Disposition: form-data; name="upload"; filename="a.txt"\r\n\r\n)
		. "xxxx"
		. qq(\r\n--0000--\r\n),
	),
},
