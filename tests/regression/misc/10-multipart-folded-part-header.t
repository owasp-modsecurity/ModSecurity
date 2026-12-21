### Multipart: folded part headers

# The folded value is the first line and each continuation line joined by one space
{
	type => "misc",
	comment => "multipart: folded part headers keep their joined values",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule REQBODY_ERROR "!\@eq 0" "id:500350,phase:2,deny,status:400"
		SecRule MULTIPART_PART_HEADERS:id "\@rx ^X-A: a b c\$" "id:500351,phase:2,pass,setvar:tx.xa=1"
		SecRule MULTIPART_PART_HEADERS:id "\@rx ^Content-Disposition: form-data; name=\\x22id\\x22\$" "id:500352,phase:2,pass,setvar:tx.cd=1"
		SecRule MULTIPART_PART_HEADERS:id "\@rx ^X-B: d\$" "id:500353,phase:2,pass,setvar:tx.xb=1"
		SecRule ARGS:id "\@streq value" "id:500354,phase:2,pass,setvar:tx.arg=1"
		SecRule TX:xa "\@eq 1" "id:500355,phase:2,chain,deny,status:403"
			SecRule TX:cd "\@eq 1" "chain"
			SecRule TX:xb "\@eq 1" "chain"
			SecRule TX:arg "\@eq 1"
	),
	match_log => {
		debug => [ qr/Multipart: Added part header line "X-A: a b c"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=bnd),
		],
		"--bnd\r\n"
		. "Content-Disposition: form-data;\r\n"
		. "  name=\"id\"\r\n"
		. "X-A: a\r\n"
		. " b\r\n"
		. "\tc\r\n"
		. "X-B: d\r\n"
		. "\r\n"
		. "value\r\n"
		. "--bnd--\r\n",
	),
},

# A folded value of exactly 4096 bytes is accepted
{
	type => "misc",
	comment => "multipart: a folded part header of 4096 bytes is accepted",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRequestBodyAccess On
		SecRule REQBODY_ERROR "!\@eq 0" "id:500356,phase:2,deny,status:400"
		SecRule MULTIPART_PART_HEADERS:id "\@rx ^X-A: a {4095}\$" "id:500357,phase:2,deny,status:403"
	),
	match_log => {
		-debug => [ qr/Part header too long/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=bnd),
		],
		"--bnd\r\n"
		. "Content-Disposition: form-data; name=\"id\"\r\n"
		. "X-A: a\r\n"
		. (" \r\n" x 4095)
		. "\r\n"
		. "1\r\n"
		. "--bnd--\r\n",
	),
},

# One more continuation line makes it too long
{
	type => "misc",
	comment => "multipart: a folded part header over 4096 bytes is too long",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRequestBodyAccess On
		SecRule REQBODY_ERROR "!\@eq 0" "id:500358,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/Part header too long/s, 1 ],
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
		. "X-A: a\r\n"
		. (" \r\n" x 4096)
		. "\r\n"
		. "1\r\n"
		. "--bnd--\r\n",
	),
},

# Many folded headers in one part
{
	type => "misc",
	comment => "multipart: many folded part headers in one part",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRequestBodyAccess On
		SecRule REQBODY_ERROR "!\@eq 0" "id:500359,phase:2,deny,status:400"
		SecRule &MULTIPART_PART_HEADERS:id "\@eq 65" "id:500360,phase:2,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=bnd),
		],
		"--bnd\r\n"
		. "Content-Disposition: form-data; name=\"id\"\r\n"
		. join("", map { "X-$_: a\r\n" . (" \r\n" x 1000) } (1 .. 64))
		. "\r\n"
		. "1\r\n"
		. "--bnd--\r\n",
	),
},

# A folded header whose first line has an empty value
{
	type => "misc",
	comment => "multipart: a folded part header with an empty first value",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRequestBodyAccess On
		SecRule REQBODY_ERROR "!\@eq 0" "id:500361,phase:2,deny,status:400"
		SecRule MULTIPART_PART_HEADERS:id "\@rx ^X-A:  b c\$" "id:500362,phase:2,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=bnd),
		],
		"--bnd\r\n"
		. "Content-Disposition: form-data; name=\"id\"\r\n"
		. "X-A:\r\n"
		. " b\r\n"
		. " c\r\n"
		. "\r\n"
		. "1\r\n"
		. "--bnd--\r\n",
	),
},
