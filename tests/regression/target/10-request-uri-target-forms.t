### REQUEST_URI, REQUEST_FILENAME and REQUEST_BASENAME for request targets
### that are not in origin form: a target without a path is served as "/",
### so the variables hold "/" as the path (RFC 9112, section 3.2.1), or "*"
### for OPTIONS, as httpd does.

# query-only target
{
	type => "target",
	comment => "REQUEST_URI (query-only target)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_URI "\@streq /?a=b" "id:500960,phase:1,deny,status:403,log"
	),
	match_log => {
		error => [ qr/\[id "500960"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(
		qq(
			GET ?a=b HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Connection: close

		),
	),
},
{
	type => "target",
	comment => "REQUEST_FILENAME (query-only target)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_FILENAME "\@streq /" "id:500961,phase:1,deny,status:403,log"
	),
	match_log => {
		error => [ qr/\[id "500961"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(
		qq(
			GET ?a=b HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Connection: close

		),
	),
},
{
	type => "target",
	comment => "REQUEST_FILENAME negated allow-list (query-only target)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_FILENAME "!\@beginsWith /allowed/" "id:500962,phase:1,deny,status:403,log"
	),
	match_log => {
		error => [ qr/\[id "500962"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(
		qq(
			GET ?a=b HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Connection: close

		),
	),
},
{
	type => "target",
	comment => "REQUEST_BASENAME is set and empty (query-only target)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_BASENAME "\@rx ^\$" "id:500963,phase:1,deny,status:403,log"
	),
	match_log => {
		error => [ qr/\[id "500963"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(
		qq(
			GET ?a=b HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Connection: close

		),
	),
},
# absolute-form target without a path
{
	type => "target",
	comment => "REQUEST_URI (absolute-form target with a query and no path)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_URI "\@streq /?a=b" "id:500964,phase:1,deny,status:403,log"
	),
	match_log => {
		error => [ qr/\[id "500964"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(
		qq(
			GET http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}?a=b HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Connection: close

		),
	),
},
{
	type => "target",
	comment => "REQUEST_URI and REQUEST_FILENAME (absolute-form target with no path and no query)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_URI "\@streq /" "id:500965,phase:1,deny,status:403,log,chain"
			SecRule REQUEST_FILENAME "\@streq /" ""
	),
	match_log => {
		error => [ qr/\[id "500965"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(
		qq(
			GET http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT} HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Connection: close

		),
	),
},
# absolute-form target with a path: unchanged
{
	type => "target",
	comment => "REQUEST_URI and REQUEST_FILENAME (absolute-form target with a path)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_URI "\@streq /test.txt?a=b" "id:500966,phase:1,deny,status:403,log,chain"
			SecRule REQUEST_FILENAME "\@streq /test.txt" "chain"
			SecRule REQUEST_BASENAME "\@streq test.txt" ""
	),
	match_log => {
		error => [ qr/\[id "500966"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(
		qq(
			GET http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?a=b HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Connection: close

		),
	),
},
# OPTIONS: httpd serves a path-less target as "*"
{
	type => "target",
	comment => "REQUEST_URI, REQUEST_FILENAME and REQUEST_BASENAME (OPTIONS with an absolute-form target with no path)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_URI "\@streq *" "id:500967,phase:1,deny,status:403,log,chain"
			SecRule REQUEST_FILENAME "\@streq *" "chain"
			SecRule REQUEST_BASENAME "\@streq *" ""
	),
	match_log => {
		error => [ qr/\[id "500967"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(
		qq(
			OPTIONS http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT} HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Connection: close

		),
	),
},
