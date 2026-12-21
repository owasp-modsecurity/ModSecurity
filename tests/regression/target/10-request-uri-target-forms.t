### REQUEST_URI, REQUEST_FILENAME and REQUEST_BASENAME for request targets
### that are not in origin form. An absolute-form target without a path
### ("http://host?a=b") has "/" as its path (RFC 9110, section 4.2.3), or
### "*" for OPTIONS, as httpd does. A target that is only a query ("?a=b")
### is kept as the client sent it: the path is empty, and the variables
### that hold it exist.

# query-only target
{
	type => "target",
	comment => "REQUEST_URI, QUERY_STRING and ARGS (query-only target)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_URI "\@streq ?a=b" "id:500960,phase:1,deny,status:403,log,chain"
			SecRule QUERY_STRING "\@streq a=b" "chain"
			SecRule ARGS:a "\@streq b" ""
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
	comment => "REQUEST_FILENAME is set and empty (query-only target)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_FILENAME "\@rx ^\$" "id:500961,phase:1,deny,status:403,log"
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
	comment => "REQUEST_URI and REQUEST_FILENAME (absolute-form target with a query and no path)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_URI "\@streq /?a=b" "id:500964,phase:1,deny,status:403,log,chain"
			SecRule REQUEST_FILENAME "\@streq /" ""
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
# OPTIONS with a query-only target: kept as sent, not "*"
{
	type => "target",
	comment => "REQUEST_URI, REQUEST_FILENAME and REQUEST_BASENAME (OPTIONS with a query-only target)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_URI "\@streq ?a=b" "id:500968,phase:1,deny,status:403,log,chain"
			SecRule REQUEST_FILENAME "\@rx ^\$" "chain"
			SecRule REQUEST_BASENAME "\@rx ^\$" ""
	),
	match_log => {
		error => [ qr/\[id "500968"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(
		qq(
			OPTIONS ?a=b HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Connection: close

		),
	),
},
# scheme without an authority: no hostname, kept without a path
{
	type => "target",
	comment => "REQUEST_URI, REQUEST_FILENAME and REQUEST_BASENAME (scheme without an authority)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_URI "\@streq ?a=b" "id:500969,phase:1,deny,status:403,log,chain"
			SecRule REQUEST_FILENAME "\@rx ^\$" "chain"
			SecRule REQUEST_BASENAME "\@rx ^\$" ""
	),
	match_log => {
		error => [ qr/\[id "500969"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(
		qq(
			GET http:?a=b HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Connection: close

		),
	),
},
{
	type => "target",
	comment => "REQUEST_URI, REQUEST_FILENAME and REQUEST_BASENAME (scheme without an authority and nothing after it)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_URI "\@rx ^\$" "id:500973,phase:1,deny,status:403,log,chain"
			SecRule REQUEST_FILENAME "\@rx ^\$" "chain"
			SecRule REQUEST_BASENAME "\@rx ^\$" ""
	),
	match_log => {
		error => [ qr/\[id "500973"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(
		qq(
			GET http: HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Connection: close

		),
	),
},
# CONNECT: the authority-form target is kept as sent, not "/"
{
	type => "target",
	comment => "REQUEST_URI, REQUEST_FILENAME and REQUEST_BASENAME (CONNECT with an authority-form target)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_URI "\@streq www.example.org:443" "id:500970,phase:1,deny,status:403,log,chain"
			SecRule REQUEST_FILENAME "\@streq www.example.org:443" "chain"
			SecRule REQUEST_BASENAME "\@streq www.example.org:443" ""
	),
	match_log => {
		error => [ qr/\[id "500970"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(
		qq(
			CONNECT www.example.org:443 HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Connection: close

		),
	),
},
{
	type => "target",
	comment => "REQUEST_FILENAME of a CONNECT target does not match a home-page rule",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_FILENAME "\@streq /" "id:500971,phase:1,deny,status:403,log"
	),
	match_log => {
		-error => [ qr/\[id "500971"\]/, 1 ],
	},
	match_response => {
		status => qr/^(?!403$)\d+$/,
	},
	request => normalize_raw_request_data(
		qq(
			CONNECT www.example.org:443 HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Connection: close

		),
	),
},
# scheme without an authority, followed by a path: httpd serves the path
{
	type => "target",
	comment => "REQUEST_URI, REQUEST_FILENAME and REQUEST_BASENAME (scheme without an authority, with a path)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_URI "\@streq /test.txt" "id:500972,phase:1,deny,status:403,log,chain"
			SecRule REQUEST_FILENAME "\@streq /test.txt" "chain"
			SecRule REQUEST_BASENAME "\@streq test.txt" ""
	),
	match_log => {
		error => [ qr/\[id "500972"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(
		qq(
			GET http:/test.txt HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Connection: close

		),
	),
},
# modsecurity.conf-recommended rule 200017 (the rule as in the file)
{
	type => "target",
	comment => "modsecurity.conf-recommended rule 200017 rejects a query-only target",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_LINE "\@rx ^\\S+ (?:[A-Za-z][A-Za-z0-9+.\\-]*:)?(?:[?#\\s]|\$)" "id:200017,phase:1,t:none,log,deny,status:400,msg:'Request target without a path'"
	),
	match_log => {
		error => [ qr/\[id "200017"\]/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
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
	comment => "modsecurity.conf-recommended rule 200017 passes an origin-form target",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_LINE "\@rx ^\\S+ (?:[A-Za-z][A-Za-z0-9+.\\-]*:)?(?:[?#\\s]|\$)" "id:200017,phase:1,t:none,log,deny,status:400,msg:'Request target without a path'"
	),
	match_log => {
		-error => [ qr/\[id "200017"\]/, 1 ],
	},
	match_response => {
		status => qr/^(200|404)$/,
	},
	request => normalize_raw_request_data(
		qq(
			GET /?a=b HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Connection: close

		),
	),
},
{
	type => "target",
	comment => "modsecurity.conf-recommended rule 200017 passes an absolute-form target without a path",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_LINE "\@rx ^\\S+ (?:[A-Za-z][A-Za-z0-9+.\\-]*:)?(?:[?#\\s]|\$)" "id:200017,phase:1,t:none,log,deny,status:400,msg:'Request target without a path'"
	),
	match_log => {
		-error => [ qr/\[id "200017"\]/, 1 ],
	},
	match_response => {
		status => qr/^(200|404)$/,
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
	comment => "modsecurity.conf-recommended rule 200017 passes OPTIONS *",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_LINE "\@rx ^\\S+ (?:[A-Za-z][A-Za-z0-9+.\\-]*:)?(?:[?#\\s]|\$)" "id:200017,phase:1,t:none,log,deny,status:400,msg:'Request target without a path'"
	),
	match_log => {
		-error => [ qr/\[id "200017"\]/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => normalize_raw_request_data(
		qq(
			OPTIONS * HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Connection: close

		),
	),
},
{
	type => "target",
	comment => "modsecurity.conf-recommended rule 200017 rejects a scheme without an authority",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_LINE "\@rx ^\\S+ (?:[A-Za-z][A-Za-z0-9+.\\-]*:)?(?:[?#\\s]|\$)" "id:200017,phase:1,t:none,log,deny,status:400,msg:'Request target without a path'"
	),
	match_log => {
		error => [ qr/\[id "200017"\]/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => normalize_raw_request_data(
		qq(
			GET http:?a=b HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Connection: close

		),
	),
},
{
	type => "target",
	comment => "modsecurity.conf-recommended rule 200017 rejects a scheme without anything after it",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_LINE "\@rx ^\\S+ (?:[A-Za-z][A-Za-z0-9+.\\-]*:)?(?:[?#\\s]|\$)" "id:200017,phase:1,t:none,log,deny,status:400,msg:'Request target without a path'"
	),
	match_log => {
		error => [ qr/\[id "200017"\]/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => normalize_raw_request_data(
		qq(
			GET http: HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Connection: close

		),
	),
},
{
	type => "target",
	comment => "modsecurity.conf-recommended rule 200017 passes a scheme followed by a path",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_LINE "\@rx ^\\S+ (?:[A-Za-z][A-Za-z0-9+.\\-]*:)?(?:[?#\\s]|\$)" "id:200017,phase:1,t:none,log,deny,status:400,msg:'Request target without a path'"
	),
	match_log => {
		-error => [ qr/\[id "200017"\]/, 1 ],
	},
	match_response => {
		status => qr/^(200|404)$/,
	},
	request => normalize_raw_request_data(
		qq(
			GET http:/test.txt HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Connection: close

		),
	),
},
{
	type => "target",
	comment => "modsecurity.conf-recommended rule 200017 passes an authority-form target",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_LINE "\@rx ^\\S+ (?:[A-Za-z][A-Za-z0-9+.\\-]*:)?(?:[?#\\s]|\$)" "id:200017,phase:1,t:none,log,deny,status:400,msg:'Request target without a path'"
	),
	match_log => {
		-error => [ qr/\[id "200017"\]/, 1 ],
	},
	match_response => {
		status => qr/^(?!400$)\d+$/,
	},
	request => normalize_raw_request_data(
		qq(
			CONNECT www.example.org:443 HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Connection: close

		),
	),
},
