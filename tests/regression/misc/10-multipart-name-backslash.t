### Multipart: backslash in a quoted Content-Disposition name

# Backslash before an ordinary character
{
	type => "misc",
	comment => "multipart: backslash before a letter in a quoted name sets MULTIPART_INVALID_QUOTING",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_INVALID_QUOTING "!\@eq 0" "id:500330,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/backslash in a quoted Content-Disposition name/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; name=\"i\\d\"\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

# Escaped backslash before the closing quote, followed by a filename
{
	type => "misc",
	comment => "multipart: escaped backslash at the end of a quoted name is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500331,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/backslash in a quoted Content-Disposition name/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; name=\"user[name]\\\\\"; filename=\"a.txt\"\r\n"
		. "\r\n"
		. "1' OR 1=1-- -\r\n"
		. "--b--\r\n",
	),
},

# Escaped quote
{
	type => "misc",
	comment => "multipart: escaped quote in a quoted name is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500332,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/backslash in a quoted Content-Disposition name/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; name=\"a\\\"b\"\r\n"
		. "\r\n"
		. "1\r\n"
		. "--b--\r\n",
	),
},

# A backslash in a quoted filename (Windows path) is still accepted
{
	type => "misc",
	comment => "multipart: backslash in a quoted filename is no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500333,phase:2,deny,status:400"
		SecRule FILES:f "\@contains file.txt" "id:500334,phase:2,deny,status:406"
	),
	match_log => {
		-debug => [ qr/backslash in a quoted Content-Disposition name/s, 1 ],
	},
	match_response => {
		status => qr/^406$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; name=\"f\"; filename=\"C:\\dir\\file.txt\"\r\n"
		. "\r\n"
		. "data\r\n"
		. "--b--\r\n",
	),
},
