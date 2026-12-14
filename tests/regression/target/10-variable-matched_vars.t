### MATCHED_VARS must carry the whole matched value, including what follows a NUL byte

{
	type => "target",
	comment => "MATCHED_VARS (value without NUL)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule ARGS "\@contains first" "id:1,phase:2,deny,status:403,t:none,chain"
		SecRule MATCHED_VARS "\@endsWith second" "t:none"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"x=first%01second",
	),
},
{
	type => "target",
	comment => "MATCHED_VARS (value with NUL)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS "\@contains first" "id:1,phase:2,deny,status:403,t:none,chain"
		SecRule MATCHED_VARS "\@endsWith second" "t:none"
	),
	match_log => {
		debug => [ qr/Executing operator "endsWith" with param "second" against ARGS:x\.\n[^\n]*Target value: "first\\x00second"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"x=first%00second",
	),
},
{
	type => "target",
	comment => "MATCHED_VARS (value with NUL, transformed)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS "\@contains FIRST" "id:1,phase:2,deny,status:403,t:none,chain"
		SecRule MATCHED_VARS "\@endsWith second" "t:none,t:lowercase"
	),
	match_log => {
		debug => [ qr/T \(\d+\) lowercase: "first\\x00second"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"x=FIRST%00SECOND",
	),
},
