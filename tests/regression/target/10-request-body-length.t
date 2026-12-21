### REQUEST_BODY_LENGTH and FULL_REQUEST_LENGTH
#
# Both variables count the whole request body, whether it is kept in
# memory or written to a temporary file (SecRequestBodyInMemoryLimit).

# Body kept in memory
{
	type => "target",
	comment => "REQUEST_BODY_LENGTH (urlencoded, in memory)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_BODY_LENGTH "\@eq 19" "phase:2,deny,status:403,id:500400"
	),
	match_log => {
		debug => [ qr/against REQUEST_BODY_LENGTH.*Target value: "19"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"arg1=val1&arg2=val2",
	),
},

# Body written to disk in the first bucket (Content-Length known)
{
	type => "target",
	comment => "REQUEST_BODY_LENGTH (multipart, stored on disk)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyInMemoryLimit 1024
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_BODY_LENGTH "\@eq 20125" "phase:2,deny,status:403,id:500401"
	),
	match_log => {
		debug => [ qr/Input filter: Wrote 0 bytes from memory to disk\..*against REQUEST_BODY_LENGTH.*Target value: "20125"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "multipart/form-data; boundary=0000",
		],
		"--0000\r\n"
		. "Content-Disposition: form-data; name=\"file\"; filename=\"f.txt\"\r\n"
		. "Content-Type: application/octet-stream\r\n"
		. "\r\n"
		. ("A" x 20000)
		. "\r\n--0000--\r\n",
	),
},
{
	type => "target",
	comment => "FULL_REQUEST_LENGTH (multipart, stored on disk)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyInMemoryLimit 1024
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule FULL_REQUEST_LENGTH "\@gt 20125" "phase:2,deny,status:403,id:500402"
	),
	match_log => {
		debug => [ qr/Input filter: Wrote 0 bytes from memory to disk\..*against FULL_REQUEST_LENGTH.*Target value: "20\d\d\d"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "multipart/form-data; boundary=0000",
		],
		"--0000\r\n"
		. "Content-Disposition: form-data; name=\"file\"; filename=\"f.txt\"\r\n"
		. "Content-Type: application/octet-stream\r\n"
		. "\r\n"
		. ("A" x 20000)
		. "\r\n--0000--\r\n",
	),
},

# Multipart upload larger than the default SecRequestBodyInMemoryLimit
# (131072), moved to disk part-way
{
	type => "target",
	comment => "REQUEST_BODY_LENGTH (multipart, over the default in-memory limit)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_BODY_LENGTH "\@gt 150000" "phase:2,deny,status:403,id:500407"
	),
	match_log => {
		debug => [ qr/Input filter: Wrote [1-9]\d* bytes from memory to disk\..*against REQUEST_BODY_LENGTH.*Target value: "200125"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "multipart/form-data; boundary=0000",
		],
		"--0000\r\n"
		. "Content-Disposition: form-data; name=\"file\"; filename=\"f.txt\"\r\n"
		. "Content-Type: application/octet-stream\r\n"
		. "\r\n"
		. ("A" x 200000)
		. "\r\n--0000--\r\n",
	),
},

# Body that moves from memory to disk part-way (chunked, no body processor)
{
	type => "target",
	comment => "REQUEST_BODY_LENGTH (text/plain, chunked, moved to disk part-way)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyInMemoryLimit 1024
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_BODY_LENGTH "\@eq 5000" "phase:2,deny,status:403,id:500403"
	),
	match_log => {
		debug => [ qr/Input filter: Wrote [1-9]\d* bytes from memory to disk\..*against REQUEST_BODY_LENGTH.*Target value: "5000"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(
		qq(
			POST /test.txt HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			User-Agent: $ENV{USER_AGENT}
			Content-Type: text/plain
			Transfer-Encoding: chunked

		),
	) . encode_chunked("B" x 5000, 100),
},

# SecRequestBodyLimitAction ProcessPartial: the length of a body kept in
# memory stays capped at SecRequestBodyLimit
{
	type => "target",
	comment => "REQUEST_BODY_LENGTH (urlencoded, ProcessPartial, capped at the limit)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyLimit 1000
		SecRequestBodyLimitAction ProcessPartial
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_BODY_LENGTH "\@eq 1000" "phase:2,deny,status:403,id:500404"
	),
	match_log => {
		debug => [ qr/against REQUEST_BODY_LENGTH.*Target value: "1000"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"a=" . ("C" x 2998),
	),
},

# An error at the end of a JSON body is reported the same way whether the
# body is kept in memory or stored on disk from its first byte (the request
# body phase ends with an internal error before phase 2). The first test
# shows the existing in-memory behaviour the second one has to match.
{
	type => "target",
	comment => "JSON parser error (truncated JSON, in memory)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "^application/json" "phase:1,pass,nolog,id:500405,ctl:requestBodyProcessor=JSON"
	),
	match_log => {
		-debug => [ qr/switching to disk/, 1 ],
		debug => [ qr/JSON parser error: parse error: premature EOF/, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		"{\"a\":\"" . ("D" x 3000),
	),
},
{
	type => "target",
	comment => "JSON parser error (truncated JSON, stored on disk)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyInMemoryLimit 16
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "^application/json" "phase:1,pass,nolog,id:500406,ctl:requestBodyProcessor=JSON"
	),
	match_log => {
		debug => [ qr/Input filter: Wrote 0 bytes from memory to disk\..*JSON parser error: parse error: premature EOF/s, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		"{\"a\":\"" . ("D" x 3000),
	),
},
