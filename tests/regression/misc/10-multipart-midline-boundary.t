### Multipart: "--" + boundary in the middle of a line

# Delimiter after a 4096-byte run of data in the same line
{
	type => "misc",
	comment => "multipart: boundary in the middle of a line after 4096 bytes",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500300,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/Invalid part \(boundary in the middle of a line\)/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=x7dK2mQ9),
		],
		"--x7dK2mQ9\r\n"
		. "Content-Disposition: form-data; name=\"attachment\"; filename=\"a.txt\"\r\n"
		. "Content-Type: text/plain\r\n"
		. "\r\n"
		. ("x" x 4096) . "--x7dK2mQ9\r\n"
		. "Content-Disposition: form-data; name=\"id\"\r\n"
		. "\r\n"
		. "1' UNION SELECT username, password FROM users-- -\r\n"
		. "--x7dK2mQ9--\r\n",
	),
},

# Delimiter split across two parser buffers
{
	type => "misc",
	comment => "multipart: boundary split across two buffers",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500301,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/Invalid part \(boundary in the middle of a line\)/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=x7dK2mQ9),
		],
		"--x7dK2mQ9\r\n"
		. "Content-Disposition: form-data; name=\"attachment\"; filename=\"a.txt\"\r\n"
		. "Content-Type: text/plain\r\n"
		. "\r\n"
		. ("x" x 4090) . "--x7dK2mQ9\r\n"
		. "Content-Disposition: form-data; name=\"id\"\r\n"
		. "\r\n"
		. "1' UNION SELECT username, password FROM users-- -\r\n"
		. "--x7dK2mQ9--\r\n",
	),
},

# Delimiter in the middle of a short line
{
	type => "misc",
	comment => "multipart: boundary in the middle of a short line is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500302,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/Invalid part \(boundary in the middle of a line\)/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=x7dK2mQ9),
		],
		"--x7dK2mQ9\r\n"
		. "Content-Disposition: form-data; name=\"attachment\"; filename=\"a.txt\"\r\n"
		. "Content-Type: text/plain\r\n"
		. "\r\n"
		. ("x" x 100) . "--x7dK2mQ9\r\n"
		. "Content-Disposition: form-data; name=\"id\"\r\n"
		. "\r\n"
		. "1\r\n"
		. "--x7dK2mQ9--\r\n",
	),
},

# MULTIPART_UNMATCHED_BOUNDARY is set for a delimiter after 4096 bytes too
{
	type => "misc",
	comment => "multipart: boundary after 4096 bytes in a part, MULTIPART_UNMATCHED_BOUNDARY is 2",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "\@eq 2" "id:500303,phase:2,deny,status:403"
	),
	match_log => {
		debug => [ qr/Invalid part \(boundary in the middle of a line\)/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=x7dK2mQ9),
		],
		"--x7dK2mQ9\r\n"
		. "Content-Disposition: form-data; name=\"attachment\"; filename=\"a.txt\"\r\n"
		. "\r\n"
		. ("x" x 5000) . "--x7dK2mQ9 trailing data\r\n"
		. "--x7dK2mQ9--\r\n",
	),
},

# The same delimiter before the first boundary: the value is not promoted
{
	type => "misc",
	comment => "multipart: boundary after 4096 bytes in the preamble, MULTIPART_UNMATCHED_BOUNDARY stays 1",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "\@eq 1" "id:500308,phase:2,deny,status:403"
	),
	match_log => {
		debug => [ qr/Invalid part \(boundary in the middle of a line\)/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=x7dK2mQ9),
		],
		("x" x 5000) . "--x7dK2mQ9 trailing data\r\n"
		. "--x7dK2mQ9\r\n"
		. "Content-Disposition: form-data; name=\"a\"\r\n"
		. "\r\n"
		. "b\r\n"
		. "--x7dK2mQ9--\r\n",
	),
},

# A boundary that starts with "-": partial matches must not hide the delimiter
{
	type => "misc",
	comment => "multipart: boundary starting with a dash in the middle of a long line",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500304,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/Invalid part \(boundary in the middle of a line\)/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=-ab),
		],
		"---ab\r\n"
		. "Content-Disposition: form-data; name=\"attachment\"; filename=\"a.txt\"\r\n"
		. "\r\n"
		. ("x" x 4200) . "----ab\r\n"
		. "Content-Disposition: form-data; name=\"id\"\r\n"
		. "\r\n"
		. "1\r\n"
		. "---ab--\r\n",
	),
},

# No false positive: long lines and a boundary made of dashes and digits
{
	type => "misc",
	comment => "multipart: long lines without a boundary are no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500305,phase:2,deny,status:400"
		SecRule MULTIPART_UNMATCHED_BOUNDARY "!\@eq 0" "id:500306,phase:2,deny,status:403"
		SecRule ARGS:id "\@streq 1" "id:500307,phase:2,deny,status:406"
	),
	match_log => {
		-debug => [ qr/boundary in the middle of a line/s, 1 ],
	},
	match_response => {
		status => qr/^406$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=------------------------756b6d74fa1a8ee2),
		],
		"--------------------------756b6d74fa1a8ee2\r\n"
		. "Content-Disposition: form-data; name=\"attachment\"; filename=\"a.txt\"\r\n"
		. "\r\n"
		. ("x-" x 5000) . "------------------------756b6d74fa1a8ee\r\n"
		. "--------------------------756b6d74fa1a8ee2\r\n"
		. "Content-Disposition: form-data; name=\"id\"\r\n"
		. "\r\n"
		. "1\r\n"
		. "--------------------------756b6d74fa1a8ee2--\r\n",
	),
},
