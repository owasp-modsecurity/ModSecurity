### Multipart: Content-Disposition parameter syntax that backends read differently

{
	type => "misc",
	comment => "multipart: whitespace after = of filename is an invalid part header",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule REQBODY_ERROR "!\@eq 0" "id:500350,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/Invalid Content-Disposition header \(filename\)/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"id\"; filename= \"x\"\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: tab after = of filename is an invalid part header",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule REQBODY_ERROR "!\@eq 0" "id:500351,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/Invalid Content-Disposition header \(filename\)/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"id\"; filename=\t\"x\"\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: whitespace after = of name is an invalid part header",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule REQBODY_ERROR "!\@eq 0" "id:500352,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/Invalid Content-Disposition header \(name\)/s, 1 ],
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
		. "Content-Disposition: form-data; name= \"id\"\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: whitespace before = of name is an invalid part header",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule REQBODY_ERROR "!\@eq 0" "id:500353,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/Invalid Content-Disposition header \(name\)/s, 1 ],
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
		. "Content-Disposition: form-data; name =\"id\"\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: whitespace after = of filename* is an invalid part header",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule REQBODY_ERROR "!\@eq 0" "id:500354,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/Invalid Content-Disposition header \(filename\)/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"id\"; filename=\"x\"; filename*= UTF-8''x\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: unquoted filename with { } sets MULTIPART_INVALID_QUOTING",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_INVALID_QUOTING "!\@eq 0" "id:500355,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/invalid character in an unquoted Content-Disposition value: \{x\}/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"id\"; filename={x}\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: unquoted filename * is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500356,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/invalid character in an unquoted Content-Disposition value: \*/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"id\"; filename=*\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: unquoted filename with * inside is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500357,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/invalid character in an unquoted Content-Disposition value: shell\.php\*\.txt/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"id\"; filename=shell.php*.txt\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: unquoted name with { } is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500358,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/invalid character in an unquoted Content-Disposition value: \{id\}/s, 1 ],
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
		. "Content-Disposition: form-data; name={id}\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: trailing semicolon after filename sets MULTIPART_INVALID_QUOTING",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_INVALID_QUOTING "!\@eq 0" "id:500359,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/trailing semicolon after the Content-Disposition filename value/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"id\"; filename=\"a.txt\";\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: trailing whitespace after filename sets MULTIPART_INVALID_QUOTING",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_INVALID_QUOTING "!\@eq 0" "id:500360,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/trailing whitespace after the Content-Disposition filename value/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"id\"; filename=\"a.txt\" \r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: trailing semicolon after an unquoted filename is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500361,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/trailing semicolon after the Content-Disposition filename value/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"id\"; filename=a.txt;\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: trailing semicolon after name is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500362,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/trailing semicolon after the Content-Disposition name value/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"id\";\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: trailing tab after name is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500363,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/trailing whitespace after the Content-Disposition name value/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"id\"\t\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: no blank before filename is no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500364,phase:2,deny,status:400"
		SecRule FILES_NAMES "\@streq id" "id:500365,phase:2,deny,status:403"
	),
	match_log => {
		-debug => [ qr/invalid character in an unquoted|trailing (?:semicolon|whitespace) after/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; name=\"id\";filename=\"a.txt\"\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: unquoted filename is no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500366,phase:2,deny,status:400"
		SecRule FILES_NAMES "\@streq id" "id:500367,phase:2,deny,status:403"
	),
	match_log => {
		-debug => [ qr/invalid character in an unquoted|trailing (?:semicolon|whitespace) after/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; name=\"id\"; filename=a.txt\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: unquoted filename with RFC 9110 token characters other than * and ' is no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500368,phase:2,deny,status:400"
		SecRule FILES_NAMES "\@streq id" "id:500369,phase:2,deny,status:403"
	),
	match_log => {
		-debug => [ qr/invalid character in an unquoted|trailing (?:semicolon|whitespace) after/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; name=\"id\"; filename=a!#\$%&+-.^_`|~b\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: blank after an unquoted name before ; sets MULTIPART_INVALID_QUOTING",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_INVALID_QUOTING "!\@eq 0" "id:500397,phase:2,deny,status:400"
		SecRule FILES_NAMES "\@streq id" "id:500398,phase:2,deny,status:403"
	),
	match_log => {
		debug => [ qr/whitespace after the unquoted Content-Disposition name value/s, 1 ],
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
		. "Content-Disposition: form-data; name=id ; filename=\"a.txt\"\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: tab after an unquoted name before ; sets MULTIPART_INVALID_QUOTING",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_INVALID_QUOTING "!\@eq 0" "id:500397,phase:2,deny,status:400"
		SecRule FILES_NAMES "\@streq id" "id:500398,phase:2,deny,status:403"
	),
	match_log => {
		debug => [ qr/whitespace after the unquoted Content-Disposition name value/s, 1 ],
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
		. "Content-Disposition: form-data; name=id\t; filename=\"a.txt\"\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: unquoted name followed by \"; \" is no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_INVALID_QUOTING "!\@eq 0" "id:500397,phase:2,deny,status:400"
		SecRule FILES_NAMES "\@streq id" "id:500398,phase:2,deny,status:403"
	),
	match_log => {
		-debug => [ qr/whitespace after the unquoted/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; name=id; filename=\"a.txt\"\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},
