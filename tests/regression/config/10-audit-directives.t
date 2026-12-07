### SecAudit* directive tests

# SecAuditEngine
{
	type => "config",
	comment => "SecAuditEngine On",
	conf => qq(
		SecAuditEngine On
		SecAuditLog $ENV{AUDIT_LOG}
	),
	match_log => {
		audit => [ qr/./, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "config",
	comment => "SecAuditEngine Off",
	conf => qq(
		SecAuditEngine Off
		SecAuditLog $ENV{AUDIT_LOG}
	),
	match_log => {
		-audit => [ qr/./, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "config",
	comment => "SecAuditEngine RelevantOnly (pos)",
	conf => qq(
		SecRuleEngine On
		SecAuditEngine RelevantOnly
		SecAuditLog $ENV{AUDIT_LOG}
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecResponseBodyAccess On
		SecDefaultAction "phase:2,log,auditlog,pass"
		SecRule REQUEST_URI "." "phase:4,deny,id:500251"
	),
	match_log => {
		audit => [ qr/./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "config",
	comment => "SecAuditEngine RelevantOnly (neg)",
	conf => qq(
		SecAuditEngine RelevantOnly
		SecAuditLog $ENV{AUDIT_LOG}
		SecResponseBodyAccess On
		SecDefaultAction "phase:2,log,auditlog,pass"
	),
	match_log => {
		-audit => [ qr/./, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},

# SecAuditLogType & SecAuditLogStorageDir
{
	type => "config",
	comment => "SecAuditLogType Serial",
	conf => qq(
		SecAuditEngine On
		SecAuditLog $ENV{AUDIT_LOG}
		SecAuditLogType Serial
	),
	match_log => {
		audit => [ qr/./, 1 ],
	},
	match_response => {
		status => qr/^404$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/bogus",
	),
},

# SecAuditLogRelevantStatus
{
	type => "config",
	comment => "SecAuditLogRelevantStatus (pos)",
	conf => qq(
		SecAuditEngine RelevantOnly
		SecAuditLog $ENV{AUDIT_LOG}
		SecAuditLogRelevantStatus "^4"
	),
	match_log => {
		audit => [ qr/./, 1 ],
	},
	match_response => {
		status => qr/^404$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/bogus",
	),
},
{
	type => "config",
	comment => "SecAuditLogRelevantStatus (neg)",
	conf => qq(
		SecAuditEngine RelevantOnly
		SecAuditLog $ENV{AUDIT_LOG}
		SecAuditLogRelevantStatus "^4"
	),
	match_log => {
		-audit => [ qr/./, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},

# SecAuditLogParts
{
	type => "config",
	comment => "SecAuditLogParts (minimal)",
	conf => qq(
		SecAuditEngine On
		SecAuditLog $ENV{AUDIT_LOG}
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecAuditLogParts "AZ"
	),
	match_log => {
		audit => [ qr/-A--.*-Z--/s, 1 ],
		-audit => [ qr/-[B-Y]--/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"a=1r&=2",
	),
},
{
	type => "config",
	comment => "SecAuditLogParts (default)",
	conf => qq(
		SecAuditEngine On
		SecAuditLog $ENV{AUDIT_LOG}
		SecRequestBodyAccess On
		SecResponseBodyAccess On
	),
	match_log => {
		audit => [ qr/-A--.*-B--.*-F--.*-H--.*-Z--/s, 1 ],
		-audit => [ qr/-[DEGIJK]--/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"a=1r&=2",
	),
},
{
	type => "config",
	comment => "SecAuditLogParts (all)",
	conf => qq(
		SecRuleEngine On
		SecAuditEngine On
		SecAuditLog $ENV{AUDIT_LOG}
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecAuditLogParts "ABCDEFGHIJKZ"
		SecAction "phase:4,log,auditlog,allow,id:500086"
	),
	match_log => {
		audit => [ qr/-A--.*-B--.*-C--.*-F--.*-E--.*-H--.*-K--.*-Z--/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"a=1r&=2",
	),
},

# SecAuditLogFormat (these tests need a build with yajl: the directive does
# not exist without it, so they are skipped on a build without yajl)
#
# These cases check that the JSON audit logger writes request and response
# body chunks by their length: no byte is stored past a chunk, and NUL bytes
# are logged as data. They guard against a logger that terminates a chunk
# with a NUL at chunk->data[chunk->length] and measures it with strlen(): a
# full in-memory request body chunk is 8192 bytes long, so that store lands
# one byte past the buffer, and each logged chunk ends at its first NUL byte.
#
# The two full-chunk cases without a NUL byte ("longer than one chunk" and
# "exactly one full chunk") detect the out-of-bounds store only under
# AddressSanitizer or valgrind: on a normal build the stray byte lands in
# malloc padding and the logged body is the same. On a normal build they only
# check that a full chunk is logged whole. The cases with a NUL byte are the
# real regression guards: a strlen()-based logger fails them on every build.
{
	type => "config",
	skip => ($HAVE_YAJL ? 0 : "needs a build with yajl"),
	comment => "SecAuditLogFormat JSON (request body longer than one chunk)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecAuditEngine RelevantOnly
		SecAuditLog $ENV{AUDIT_LOG}
		SecAuditLogFormat JSON
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:500087,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule ARGS:attack "\@streq yes" "id:500088,phase:2,deny,status:403"
	),
	match_log => {
		# 9025 bytes of JSON stay in the request body storage chunks: a full
		# chunk of 8192 bytes and one of 833. Catches the out-of-bounds
		# store only under ASan/valgrind (see above)
		audit => [ qr/"body":\["\{\\"pad\\":\\"A{8184}","A{816}\\",\\"attack\\":\\"yes\\"\}"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		'{"pad":"' . ('A' x 9000) . '","attack":"yes"}',
	),
},
{
	type => "config",
	skip => ($HAVE_YAJL ? 0 : "needs a build with yajl"),
	comment => "SecAuditLogFormat JSON (request body with a NUL byte)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecAuditEngine RelevantOnly
		SecAuditLog $ENV{AUDIT_LOG}
		SecAuditLogFormat JSON
		SecRule ARGS:attack "\@streq yes" "id:500089,phase:2,deny,status:403"
	),
	match_log => {
		audit => [ qr/"body":\["user=bob\\u0000&attack=yes"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"user=bob\x00&attack=yes",
	),
},
{
	type => "config",
	skip => ($HAVE_YAJL ? 0 : "needs a build with yajl"),
	comment => "SecAuditLogFormat JSON (request body exactly one full chunk)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecAuditEngine RelevantOnly
		SecAuditLog $ENV{AUDIT_LOG}
		SecAuditLogFormat JSON
		SecAuditLogParts ABCFHZ
		SecRule ARGS_GET:attack "\@streq yes" "id:500090,phase:2,deny,status:403"
	),
	match_log => {
		# no body processor: 8192 bytes in one full chunk. Catches the
		# out-of-bounds store only under ASan/valgrind (see above)
		audit => [ qr/"body":\["B{8192}"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?attack=yes",
		[
			"Content-Type" => "text/plain",
		],
		('B' x 8192),
	),
},
{
	type => "config",
	skip => ($HAVE_YAJL ? 0 : "needs a build with yajl"),
	comment => "SecAuditLogFormat JSON (request body with a NUL byte, no body processor)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecAuditEngine RelevantOnly
		SecAuditLog $ENV{AUDIT_LOG}
		SecAuditLogFormat JSON
		SecAuditLogParts ABCFHZ
		SecRule ARGS_GET:attack "\@streq yes" "id:500091,phase:2,deny,status:403"
	),
	match_log => {
		# NUL as the last byte of a full chunk: fails without the fix on
		# every build (and shows the out-of-bounds store under ASan)
		audit => [ qr/"body":\["C{8191}\\u0000","C{10}"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?attack=yes",
		[
			"Content-Type" => "text/plain",
		],
		('C' x 8191) . "\x00" . ('C' x 10),
	),
},
{
	type => "config",
	skip => ($HAVE_YAJL ? 0 : "needs a build with yajl"),
	comment => "SecAuditLogFormat JSON (request body stored on disk)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyInMemoryLimit 1024
		SecTmpDir "$ENV{TEMP_DIR}"
		SecAuditEngine RelevantOnly
		SecAuditLog $ENV{AUDIT_LOG}
		SecAuditLogFormat JSON
		SecAuditLogParts ABCFHZ
		SecRule ARGS_GET:attack "\@streq yes" "id:500092,phase:2,deny,status:403"
	),
	match_log => {
		# read back from the temporary file 8192 bytes at a time, which also
		# shows that the body really went to disk; the zero-length read at
		# the end of the file is not logged (as with in-memory storage)
		audit => [ qr/"body":\["D{8192}","D{808}\\u0000E"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?attack=yes",
		[
			"Content-Type" => "text/plain",
		],
		('D' x 9000) . "\x00E",
	),
},
{
	type => "config",
	skip => ($HAVE_YAJL ? 0 : "needs a build with yajl"),
	comment => "SecAuditLogFormat JSON (sanitiseArg masks a value after a NUL byte)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecAuditEngine RelevantOnly
		SecAuditLog $ENV{AUDIT_LOG}
		SecAuditLogFormat JSON
		SecAction "id:500093,phase:2,pass,nolog,sanitiseArg:password"
		SecRule ARGS:attack "\@streq yes" "id:500094,phase:2,deny,status:403"
	),
	match_log => {
		# the data after the NUL byte is logged and masked like the rest
		audit => [ qr/"body":\["user=bob\\u0000&password=\*{6}&attack=yes"\]/, 1 ],
		-audit => [ qr/password=secret/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"user=bob\x00&password=secret&attack=yes",
	),
},
{
	type => "config",
	skip => ($HAVE_YAJL ? 0 : "needs a build with yajl"),
	comment => "SecAuditLogFormat JSON (response body with NUL bytes)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		SecAuditEngine On
		SecAuditLog $ENV{AUDIT_LOG}
		SecAuditLogFormat JSON
		SecAuditLogParts ABEFHZ
	),
	match_log => {
		# 8k.txt is 8192 NUL bytes served without a Content-Type (hence
		# "null" above); the whole response body is logged, NUL bytes
		# included
		audit => [ qr/"body":"(?:\\u0000){8192}"/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/8k.txt",
	),
},
