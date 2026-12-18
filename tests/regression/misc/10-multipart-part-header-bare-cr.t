### Multipart: a CR in a part header line that does not end the line

{
	type => "misc",
	comment => "multipart: a bare CR inside a part header value sets MULTIPART_INVALID_PART",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_INVALID_PART "!\@eq 0" "id:500340,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/Multipart: Warning: CR not followed by LF in a part header line/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=bnd),
		],
		"--bnd\r\n"
		. "X-Note: a\rContent-Disposition: form-data; name=\"id\"\r\n"
		. "Content-Disposition: form-data; name=\"id\"; filename=\"y\"\r\n"
		. "\r\n"
		. "1' UNION SELECT password FROM users-- -\r\n"
		. "--bnd--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: a CR before the CRLF of a part header line is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500341,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/Multipart: Warning: CR not followed by LF in a part header line/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=bnd),
		],
		"--bnd\r\n"
		. "Content-Disposition: form-data; name=\"id\"\r\r\n"
		. "x:<script>alert(1)</script>\r\n"
		. "\r\n"
		. "\r\n"
		. "--bnd--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: a bare CR in a folded part header line sets MULTIPART_INVALID_PART",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_INVALID_PART "!\@eq 0" "id:500342,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/Multipart: Warning: CR not followed by LF in a part header line/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=bnd),
		],
		"--bnd\r\n"
		. "Content-Disposition: form-data; name=\"id\"\r\n"
		. "X-Note: a\r\n"
		. " b\rc\r\n"
		. "\r\n"
		. "1\r\n"
		. "--bnd--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: CRLF and LF part header lines without a bare CR are not flagged",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_INVALID_PART "!\@eq 0" "id:500343,phase:2,deny,status:400"
	),
	match_log => {
		-debug => [ qr/Multipart: Warning: CR not followed by LF in a part header line/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=bnd),
		],
		"--bnd\r\n"
		. "Content-Disposition: form-data; name=\"id\"\r\n"
		. "Content-Type: text/plain\n"
		. "\r\n"
		. "a\rb\r\n"
		. "--bnd--\r\n",
	),
},
