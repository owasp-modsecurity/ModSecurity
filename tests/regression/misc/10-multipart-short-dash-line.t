### Multipart: lines that start with "--" and are 3 bytes or shorter

# "--" LF inside a part
{
	type => "misc",
	comment => "multipart: \"--\" LF line is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500310,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/Invalid part \(bare "--" line\)/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=ab),
		],
		"--ab\r\n"
		. "Content-Disposition: form-data; name=\"f\"; filename=\"x\"\r\n"
		. "\r\n"
		. "--\n"
		. "Content-Disposition: form-data; name=\"id\"\n"
		. "\n"
		. "1' UNION SELECT password FROM users-- -\n"
		. "--\n"
		. "x\r\n"
		. "--ab--\r\n",
	),
},

# "--" NUL LF inside a part
{
	type => "misc",
	comment => "multipart: \"--\" NUL LF line is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500311,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/Invalid part \(bare "--" line\)/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=ab),
		],
		"--ab\r\n"
		. "Content-Disposition: form-data; name=\"f\"; filename=\"x\"\r\n"
		. "\r\n"
		. "--\x00\n"
		. "x\r\n"
		. "--ab--\r\n",
	),
},

# "--" CRLF (4 bytes) was tested before: it stays an unmatched boundary only
{
	type => "misc",
	comment => "multipart: \"--\" CRLF line sets MULTIPART_UNMATCHED_BOUNDARY only",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500312,phase:2,deny,status:400"
		SecRule MULTIPART_UNMATCHED_BOUNDARY "\@eq 1" "id:500316,phase:2,deny,status:403"
	),
	match_log => {
		-debug => [ qr/bare "--" line/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=ab),
		],
		"--ab\r\n"
		. "Content-Disposition: form-data; name=\"f\"; filename=\"x\"\r\n"
		. "\r\n"
		. "--\r\n"
		. "x\r\n"
		. "--ab--\r\n",
	),
},

# "--a" NUL CRLF with the one-character boundary "a"
{
	type => "misc",
	comment => "multipart: \"--a\" NUL line with boundary \"a\" is an invalid boundary",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule REQBODY_ERROR "!\@eq 0" "id:500313,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/Multipart: Invalid boundary: --a/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=a),
		],
		"--a\r\n"
		. "Content-Disposition: form-data; name=\"x\"; filename=\"a.txt\"\r\n"
		. "\r\n"
		. "hello\r\n"
		. "--a\x00\r\n"
		. "Content-Disposition: form-data; name=\"id\"\r\n"
		. "\r\n"
		. "1' UNION SELECT password FROM users-- -\r\n"
		. "--a--\r\n",
	),
},

# No strict error for longer lines that start with "--"
{
	type => "misc",
	comment => "multipart: longer lines that start with \"--\" are no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500314,phase:2,deny,status:400"
		SecRule MULTIPART_UNMATCHED_BOUNDARY "\@eq 1" "id:500315,phase:2,deny,status:403"
	),
	match_log => {
		-debug => [ qr/bare "--" line/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=ab),
		],
		"--ab\r\n"
		. "Content-Disposition: form-data; name=\"f\"; filename=\"x\"\r\n"
		. "\r\n"
		. "--x\n"
		. "--x\x00\n"
		. "-----BEGIN CERTIFICATE-----\r\n"
		. "--\tx\r\n"
		. "--ab--\r\n",
	),
},
