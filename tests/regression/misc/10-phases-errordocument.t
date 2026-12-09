### Requests Apache fails on its own and redirects to a local ErrorDocument

# Control: the 404 comes from the handler, after phase 2
{
	type => "misc",
	comment => "local ErrorDocument (request failed by the handler)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		ErrorDocument 404 /test.txt
		SecRule ARGS:a "\@streq attack" "phase:2,deny,status:403,log,id:500420"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\)/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
		-content => qr/TEST/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/no/such?a=attack",
	),
},

# An encoded slash makes Apache return 404 before the fixups hook
{
	type => "misc",
	comment => "local ErrorDocument (request failed before phase 2)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		ErrorDocument 404 /test.txt
		SecRule ARGS:a "\@streq attack" "phase:2,deny,status:403,log,id:500421"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\)/, 1 ],
	},
	match_response => {
		-content => qr/TEST/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/no%2Fsuch?a=attack",
	),
},
{
	type => "misc",
	comment => "local ErrorDocument (request failed before phase 2, rules see the URI of the client)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		ErrorDocument 404 /test.txt
		SecRule REQUEST_URI "\@contains attack" "phase:2,deny,status:403,log,id:500422"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\)/, 1 ],
	},
	match_response => {
		-content => qr/TEST/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/no%2Fsuch/attack",
	),
},
{
	type => "misc",
	comment => "local ErrorDocument (request failed before phase 2, body inspected)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		ErrorDocument 404 /test.txt
		SecRule ARGS_POST:a "\@streq attack" "phase:2,deny,status:403,log,id:500423"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\)/, 1 ],
	},
	match_response => {
		-content => qr/TEST/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/no%2Fsuch",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"a=attack",
	),
},
{
	type => "misc",
	comment => "local ErrorDocument (request failed before phase 2, no match)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
		ErrorDocument 404 /test.txt
		SecRule ARGS:a "\@streq attack" "phase:2,deny,status:403,log,id:500424"
	),
	match_log => {
		debug => [ qr/Starting phase REQUEST_BODY\./, 1 ],
		-error => [ qr/Access denied/, 1 ],
	},
	match_response => {
		status => qr/^404$/,
		content => qr/TEST/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/no%2Fsuch?a=b",
	),
},
{
	type => "misc",
	comment => "local ErrorDocument (request failed before phase 2, proxy)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		ErrorDocument 404 /test2.txt
		SecRule ARGS:a "\@streq attack" "phase:2,proxy:'http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt',id:500425"
	),
	match_log => {
		error => [ qr/Access denied using proxy to \(phase 2\)/, 1 ],
	},
	match_response => {
		content => qr/^TEST$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/no%2Fsuch?a=attack",
	),
},

# Our own interception is not inspected again
{
	type => "misc",
	comment => "local ErrorDocument (request intercepted in phase 1)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
		ErrorDocument 403 /test.txt
		SecRule ARGS:a "\@streq attack" "phase:1,deny,status:403,log,id:500426"
		SecRule ARGS:a "\@streq attack" "phase:2,deny,status:403,log,id:500427"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)/, 1 ],
		-debug => [ qr/Starting phase REQUEST_BODY\.|Second phase starting/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
		content => qr/TEST/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?a=attack",
	),
},
{
	type => "misc",
	comment => "local ErrorDocument (request body over the limit)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyLimit 16
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
		ErrorDocument 413 /test.txt
	),
	match_log => {
		error => [ qr/Request body \(Content-Length\) is larger than the configured limit \(16\)/, 1 ],
		-debug => [ qr/Starting phase REQUEST_BODY\./, 1 ],
	},
	match_response => {
		status => qr/^413$/,
		content => qr/TEST/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"a=0123456789012345678901234567890123456789",
	),
},

# Requests httpd refuses while reading them (no Host header): no transaction was created
{
	type => "misc",
	comment => "local ErrorDocument 400, request refused while it was read (phase 1)",
	conf => qq(
		SecRuleEngine On
		ErrorDocument 400 /test.txt
		SecRule REQUEST_LINE "\@contains attack" "phase:1,deny,status:403,log,id:500428"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)/, 1 ],
	},
	match_response => {
		-content => qr/TEST/,
	},
	request => normalize_raw_request_data(
		qq(
			GET /?a=attack HTTP/1.1
			Connection: close

		),
	),
},
{
	type => "misc",
	comment => "local ErrorDocument 400, request refused while it was read (phase 5, audit log)",
	conf => qq(
		SecRuleEngine On
		SecAuditEngine RelevantOnly
		SecAuditLogRelevantStatus "^400\$"
		SecAuditLog $ENV{AUDIT_LOG}
		ErrorDocument 400 /test.txt
		SecAction "phase:5,pass,log,id:500429,msg:'ran phase 5'"
	),
	match_log => {
		error => [ qr/ran phase 5/, 1 ],
		audit => [ qr/-B--\nGET \/\?a=1 HTTP\/1\.1\n/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => normalize_raw_request_data(
		qq(
			GET /?a=1 HTTP/1.1
			Connection: close

		),
	),
},
{
	type => "misc",
	comment => "local ErrorDocument 400, request refused while it was read (phase 2)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		ErrorDocument 400 /test.txt
		SecRule ARGS:a "\@streq attack" "phase:2,deny,status:403,log,id:500430"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\)/, 1 ],
	},
	match_response => {
		-content => qr/TEST/,
	},
	request => normalize_raw_request_data(
		qq(
			GET /?a=attack HTTP/1.1
			Connection: close

		),
	),
},
{
	type => "misc",
	comment => "local ErrorDocument 417, unknown Expect value (phase 1)",
	conf => qq(
		SecRuleEngine On
		ErrorDocument 417 /test.txt
		SecRule REQUEST_HEADERS:Expect "\@streq attack" "phase:1,deny,status:403,log,id:500431"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)/, 1 ],
	},
	match_response => {
		-content => qr/TEST/,
	},
	request => normalize_raw_request_data(
		qq(
			GET / HTTP/1.1
			Host: $ENV{SERVER_NAME}
			Expect: attack
			Connection: close

		),
	),
},
{
	type => "misc",
	comment => "local ErrorDocument 400, refused request without match is served",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
		ErrorDocument 400 /test.txt
		SecRule ARGS:a "\@streq attack" "phase:2,deny,status:403,log,id:500432"
	),
	match_log => {
		debug => [ qr/Request refused by the server before inspection.*Starting phase REQUEST_BODY\./s, 1 ],
		-error => [ qr/Access denied/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
		content => qr/TEST/,
	},
	request => normalize_raw_request_data(
		qq(
			GET /?a=b HTTP/1.1
			Connection: close

		),
	),
},
{
	type => "misc",
	comment => "local ErrorDocument 400, malformed request line (phase 1 runs)",
	conf => qq(
		SecRuleEngine On
		ErrorDocument 400 /test.txt
		SecAction "phase:1,pass,log,id:500433,msg:'ran phase 1'"
	),
	match_log => {
		error => [ qr/ran phase 1/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
		content => qr/TEST/,
	},
	request => normalize_raw_request_data(
		qq(
			GET  HTTP/1.1
			Connection: close

		),
	),
},
{
	type => "misc",
	comment => "local ErrorDocument 400, refused request, phase 1 redirect blocks the error document (httpd sends its own 400)",
	conf => qq(
		SecRuleEngine On
		ErrorDocument 400 /test.txt
		SecRule REQUEST_LINE "\@contains attack" "phase:1,redirect:http://www.example.com/blocked,log,id:500434"
	),
	match_log => {
		error => [ qr/Access denied with redirection to http:\/\/www\.example\.com\/blocked/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
		-content => qr/TEST/,
	},
	request => normalize_raw_request_data(
		qq(
			GET /?a=attack HTTP/1.1
			Connection: close

		),
	),
},
{
	type => "misc",
	comment => "local ErrorDocument 400, refused POST, REQUEST_METHOD is the client's method",
	conf => qq(
		SecRuleEngine On
		ErrorDocument 400 /test.txt
		SecRule REQUEST_METHOD "\@streq POST" "phase:1,deny,status:403,log,id:500435"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)/, 1 ],
	},
	match_response => {
		-content => qr/TEST/,
	},
	request => normalize_raw_request_data(
		qq(
			POST / HTTP/1.1
			Content-Length: 0
			Connection: close

		),
	),
},
