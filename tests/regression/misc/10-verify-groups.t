### @verifyCC, @verifyCPF and @verifySSN with more capture groups than the
### ovector holds (the regex result is 0): the whole match is verified and
### captured as TX.0.

{
	type => "misc",
	comment => "verifyCC with 16 capture groups: match and TX.0",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS:card "\@verifyCC (\\\\d{16})()()()()()()()()()()()()()()()" "id:500930,phase:2,deny,status:403,t:none,capture,log"
	),
	match_log => {
		debug => [ qr/Added regex subexpression to TX\.0: 4111111111111111$/m, 1 ],
		-error => [ qr/exit signal/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"card=x4111111111111112+4111111111111111",
	),
},
