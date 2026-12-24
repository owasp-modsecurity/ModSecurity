### FULL_REQUEST_LENGTH is the length of FULL_REQUEST

# FULL_REQUEST is the request line, the request headers and the request body;
# FULL_REQUEST_LENGTH is its length, so a long request line counts.
{
	type => "target",
	comment => "FULL_REQUEST_LENGTH counts the request line",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule FULL_REQUEST_LENGTH "\@gt 2000" "id:500320,phase:1,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?q=" . ("a" x 3000),
	),
},
# The length of the FULL_REQUEST value (t:length) equals FULL_REQUEST_LENGTH.
{
	type => "target",
	comment => "FULL_REQUEST_LENGTH equals the length of FULL_REQUEST (get)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule FULL_REQUEST "\@eq %{FULL_REQUEST_LENGTH}" "id:500321,phase:2,deny,status:403,t:none,t:length"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?arg1=val1&arg2=val2",
	),
},
{
	type => "target",
	comment => "FULL_REQUEST_LENGTH equals the length of FULL_REQUEST (post)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule FULL_REQUEST "\@eq %{FULL_REQUEST_LENGTH}" "id:500322,phase:2,deny,status:403,t:none,t:length"
	),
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
# FULL_REQUEST ends with the last byte of the body, without a NUL.
{
	type => "target",
	comment => "FULL_REQUEST ends with the body",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule FULL_REQUEST "\@rx arg2=val2\$" "id:500323,phase:2,deny,status:403,t:none"
	),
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
