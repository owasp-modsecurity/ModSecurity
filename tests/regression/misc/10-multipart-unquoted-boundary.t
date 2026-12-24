### Multipart: unquoted boundary with characters that need quoting

# Comma
{
	type => "misc",
	comment => "multipart: unquoted boundary with a comma sets MULTIPART_INVALID_QUOTING",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_INVALID_QUOTING "!\@eq 0" "id:500320,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/unquoted boundary contains a character that requires quoting: abc,def/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=abc,def),
		],
		"--abc,def\r\n"
		. "Content-Disposition: form-data; name=\"x\"; filename=\"a.txt\"\r\n"
		. "\r\n"
		. "--abc\r\n"
		. "Content-Disposition: form-data; name=\"id\"\r\n"
		. "\r\n"
		. "<script>alert(1)</script>\r\n"
		. "--abc--\r\n"
		. "--abc,def--\r\n",
	),
},

# Apostrophes
{
	type => "misc",
	comment => "multipart: unquoted boundary with apostrophes is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500321,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/unquoted boundary contains a character that requires quoting: 'abc'/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary='abc'),
		],
		"--'abc'\r\n"
		. "Content-Disposition: form-data; name=\"x\"; filename=\"a.txt\"\r\n"
		. "\r\n"
		. "--abc\r\n"
		. "Content-Disposition: form-data; name=\"id\"\r\n"
		. "\r\n"
		. "1\r\n"
		. "--abc--\r\n"
		. "--'abc'--\r\n",
	),
},

# Slash, with the delimiter of the shorter boundary after a bare CR
{
	type => "misc",
	comment => "multipart: unquoted boundary with a slash is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500322,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/unquoted boundary contains a character that requires quoting: ab\/cd/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=ab/cd),
		],
		"--ab/cd\r\n"
		. "Content-Disposition: form-data; name=\"f\"; filename=\"x\"\r\n"
		. "\r\n"
		. "x\r--ab\r\n"
		. "Content-Disposition: form-data; name=\"id\"\r\n"
		. "\r\n"
		. "1' UNION SELECT password FROM users-- -\r--ab--\r\n"
		. "--ab/cd--\r\n",
	),
},

# Inner space and the other tspecials
{
	type => "misc",
	comment => "multipart: unquoted boundary with space and ( ) : = ? is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500323,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/unquoted boundary contains a character that requires quoting/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=a b(c):d=e?f),
		],
		"--a b(c):d=e?f\r\n"
		. "Content-Disposition: form-data; name=\"id\"\r\n"
		. "\r\n"
		. "1\r\n"
		. "--a b(c):d=e?f--\r\n",
	),
},

# A quoted boundary may hold these characters (it is flagged as quoted only)
{
	type => "misc",
	comment => "multipart: quoted boundary with a comma is not flagged as invalid quoting",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_INVALID_QUOTING "!\@eq 0" "id:500324,phase:2,deny,status:400"
		SecRule MULTIPART_BOUNDARY_QUOTED "\@eq 1" "id:500325,phase:2,deny,status:403"
	),
	match_log => {
		-debug => [ qr/requires quoting/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary="abc,def"),
		],
		"--abc,def\r\n"
		. "Content-Disposition: form-data; name=\"id\"\r\n"
		. "\r\n"
		. "1\r\n"
		. "--abc,def--\r\n",
	),
},

# Letters, digits and + _ - . stay valid unquoted
{
	type => "misc",
	comment => "multipart: unquoted boundary with letters, digits and + _ - . is no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500326,phase:2,deny,status:400"
		SecRule ARGS:id "\@streq 1" "id:500327,phase:2,deny,status:406"
	),
	match_log => {
		-debug => [ qr/requires quoting/s, 1 ],
	},
	match_response => {
		status => qr/^406$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=----WebKitFormBoundary+7MA4_YWxk.TrZu0gW),
		],
		"------WebKitFormBoundary+7MA4_YWxk.TrZu0gW\r\n"
		. "Content-Disposition: form-data; name=\"id\"\r\n"
		. "\r\n"
		. "1\r\n"
		. "------WebKitFormBoundary+7MA4_YWxk.TrZu0gW--\r\n",
	),
},
