### Multipart: RFC 2047 encoded-word in a Content-Disposition name

{
	type => "misc",
	comment => "multipart: Q encoding, upper case, in a quoted name is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500340,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/RFC 2047 encoded-word in a quoted Content-Disposition name/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"=?UTF-8?Q?id?=\"\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: Q encoding, upper case, in a quoted name sets MULTIPART_INVALID_QUOTING",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_INVALID_QUOTING "!\@eq 0" "id:500341,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/RFC 2047 encoded-word in a quoted Content-Disposition name/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"=?UTF-8?Q?id?=\"\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: q encoding, lower case, in a quoted name is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500342,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/RFC 2047 encoded-word in a quoted Content-Disposition name/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"=?utf-8?q?id?=\"\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: b encoding, lower case, in a quoted name is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500343,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/RFC 2047 encoded-word in a quoted Content-Disposition name/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"=?utf-8?b?aWQ=?=\"\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: B encoding, upper case, in a quoted name is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500344,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/RFC 2047 encoded-word in a quoted Content-Disposition name/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"=?UTF-8?B?PHNjcmlwdD5hbGVydCgxKTwvc2NyaXB0Pg==?=\"\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: charset with an RFC 2231 language in a quoted name is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500345,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/RFC 2047 encoded-word in a quoted Content-Disposition name/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"=?utf-8*en?Q?id?=\"\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: encoded-word inside other text in a quoted name is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500346,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/RFC 2047 encoded-word in a quoted Content-Disposition name/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"user=?utf-8?Q?id?=x\"\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: encoded-word after a first =? that is none in a quoted name is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500347,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/RFC 2047 encoded-word in a quoted Content-Disposition name/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"=?x?= =?utf-8?Q?id?=\"\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: encoded-word with an empty charset and text in a quoted name is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500348,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/RFC 2047 encoded-word in a quoted Content-Disposition name/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"=??Q??=\"\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: encoded-word in a single-quoted name is logged (the single quote alone is a strict error already)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500349,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/RFC 2047 encoded-word in a quoted Content-Disposition name/s, 1 ],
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
		. "Content-Disposition: form-data; name='=?utf-8?Q?id?='\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: encoded-word in a quoted name followed by a filename is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500350,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/RFC 2047 encoded-word in a quoted Content-Disposition name/s, 1 ],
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
		. "Content-Disposition: form-data; name=\"=?utf-8?Q?id?=\"; filename=\"a.txt\"\r\n"
		. "Content-Type: application/octet-stream\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: =?x?= in a quoted name is not an encoded-word",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500351,phase:2,deny,status:400"
	),
	match_log => {
		-debug => [ qr/RFC 2047 encoded-word/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; name=\"=?x?=\"\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: unknown encoding letter in a quoted name is not an encoded-word",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500352,phase:2,deny,status:400"
	),
	match_log => {
		-debug => [ qr/RFC 2047 encoded-word/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; name=\"=?utf-8?X?id?=\"\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: encoded-word without its end in a quoted name is not an encoded-word",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500353,phase:2,deny,status:400"
	),
	match_log => {
		-debug => [ qr/RFC 2047 encoded-word/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; name=\"=?utf-8?Q?id\"\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: encoded-word end sharing the encoding's question mark is not an encoded-word",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500354,phase:2,deny,status:400"
	),
	match_log => {
		-debug => [ qr/RFC 2047 encoded-word/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; name=\"=?utf-8?Q?=\"\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: =? with no question mark after it in a quoted name is not an encoded-word",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500355,phase:2,deny,status:400"
	),
	match_log => {
		-debug => [ qr/RFC 2047 encoded-word/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; name=\"a?=b=?utf-8\"\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: encoding of more than one letter in a quoted name is not an encoded-word",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500356,phase:2,deny,status:400"
	),
	match_log => {
		-debug => [ qr/RFC 2047 encoded-word/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; name=\"=?utf-8?Qx?=\"\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: plain quoted name is no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500357,phase:2,deny,status:400"
	),
	match_log => {
		-debug => [ qr/RFC 2047 encoded-word/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; name=\"id\"\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: encoded-word in filename (.NET upload shape) is no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500358,phase:2,deny,status:400"
	),
	match_log => {
		-debug => [ qr/RFC 2047 encoded-word/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; name=file; filename=\"=?utf-8?B?w6lhLnR4dA==?=\"; filename*=utf-8''%C3%A9a.txt\r\n"
		. "Content-Type: application/octet-stream\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: encoded-word in a quoted filename without filename* is no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500359,phase:2,deny,status:400"
	),
	match_log => {
		-debug => [ qr/RFC 2047 encoded-word/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; name=\"file\"; filename=\"=?utf-8?B?w6lhLnR4dA==?=\"\r\n"
		. "Content-Type: application/octet-stream\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: encoded-word in an unquoted name is rejected as a parse error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule REQBODY_ERROR "!\@eq 0" "id:500360,phase:2,deny,status:400"
	),
	match_log => {
		-debug => [ qr/RFC 2047 encoded-word/s, 1 ],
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
		. "Content-Disposition: form-data; name==?UTF-8?Q?id?=\r\n"
		. "\r\n"
		. "1-2\r\n"
		. "--b--\r\n",
	),
},
