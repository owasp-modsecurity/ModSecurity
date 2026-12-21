### Multipart: lines that start with "--" and are 3 bytes or shorter, and bare "--" lines
#
# Every line that starts with "--" and does not match the boundary sets
# MULTIPART_UNMATCHED_BOUNDARY, whatever its length; a bare "--" line is no
# strict error (it is ordinary data in SQL dumps and binary files). The
# unmatched rules use "!@eq 0", as rule 200004 of modsecurity.conf-recommended
# does, so they hold for the values 1 and 2.

# "--" LF inside a part
{
	type => "misc",
	comment => "multipart: \"--\" LF line is an unmatched boundary, no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500310,phase:2,deny,status:400"
		SecRule MULTIPART_UNMATCHED_BOUNDARY "!\@eq 0" "id:500311,phase:2,deny,status:403"
	),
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
	comment => "multipart: \"--\" NUL LF line is an unmatched boundary, no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500312,phase:2,deny,status:400"
		SecRule MULTIPART_UNMATCHED_BOUNDARY "!\@eq 0" "id:500313,phase:2,deny,status:403"
	),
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
		. "--\x00\n"
		. "x\r\n"
		. "--ab--\r\n",
	),
},

# "--" NUL CRLF inside a part
{
	type => "misc",
	comment => "multipart: \"--\" NUL CRLF line is an unmatched boundary, no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500314,phase:2,deny,status:400"
		SecRule MULTIPART_UNMATCHED_BOUNDARY "!\@eq 0" "id:500315,phase:2,deny,status:403"
	),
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
		. "--\x00\r\n"
		. "x\r\n"
		. "--ab--\r\n",
	),
},

# "--" NUL "x" CRLF inside a part
{
	type => "misc",
	comment => "multipart: \"--\" NUL \"x\" CRLF line is an unmatched boundary, no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500316,phase:2,deny,status:400"
		SecRule MULTIPART_UNMATCHED_BOUNDARY "!\@eq 0" "id:500317,phase:2,deny,status:403"
	),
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
		. "--\x00x\r\n"
		. "x\r\n"
		. "--ab--\r\n",
	),
},

# "--" CRLF followed by a part header
{
	type => "misc",
	comment => "multipart: \"--\" CRLF line followed by a part header is an unmatched boundary, no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500318,phase:2,deny,status:400"
		SecRule MULTIPART_UNMATCHED_BOUNDARY "!\@eq 0" "id:500319,phase:2,deny,status:403"
	),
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
		. "data\r\n"
		. "--\r\n"
		. "Content-Disposition: form-data; name=\"id\"\r\n"
		. "\r\n"
		. "1' UNION SELECT password FROM users-- -\r\n"
		. "--ab--\r\n",
	),
},

# "--" SP LF (transport padding)
{
	type => "misc",
	comment => "multipart: \"--\" SP LF line is an unmatched boundary, no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500320,phase:2,deny,status:400"
		SecRule MULTIPART_UNMATCHED_BOUNDARY "!\@eq 0" "id:500321,phase:2,deny,status:403"
	),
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
		. "data\r\n"
		. "-- \n"
		. "more\r\n"
		. "--ab--\r\n",
	),
},

# "--" TAB CRLF (transport padding)
{
	type => "misc",
	comment => "multipart: \"--\" TAB CRLF line is an unmatched boundary, no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500322,phase:2,deny,status:400"
		SecRule MULTIPART_UNMATCHED_BOUNDARY "!\@eq 0" "id:500323,phase:2,deny,status:403"
	),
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
		. "data\r\n"
		. "--\t\r\n"
		. "more\r\n"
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
		SecRule REQBODY_ERROR "!\@eq 0" "id:500324,phase:2,deny,status:400"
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

# LF-only file part with bare "--" lines (SQL dump): no strict error
{
	type => "misc",
	comment => "multipart: LF-only file part with bare \"--\" lines is no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500325,phase:2,deny,status:400"
		SecRule MULTIPART_UNMATCHED_BOUNDARY "!\@eq 0" "id:500326,phase:2,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=ab),
		],
		"--ab\r\n"
		. "Content-Disposition: form-data; name=\"f\"; filename=\"dump.sql\"\r\n"
		. "Content-Type: application/sql\r\n"
		. "\r\n"
		. "--\n"
		. "-- Table structure for table `t`\n"
		. "--\n"
		. "\n"
		. "CREATE TABLE `t` (`id` int);\n"
		. "\r\n"
		. "--ab--\r\n",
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
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500327,phase:2,deny,status:400"
		SecRule MULTIPART_UNMATCHED_BOUNDARY "!\@eq 0" "id:500328,phase:2,deny,status:403"
	),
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
