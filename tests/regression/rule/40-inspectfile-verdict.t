### @inspectFile: an approver that gives no verdict does not approve

{
	type => "rule",
	comment => "inspectFile external approver approves",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRule ARGS:res "\@inspectFile $ENV{CONF_DIR}/inspectfile-verdict.sh" "phase:2,id:500401,deny,status:403"
	),
	match_log => {
		-error => [ qr/id "500401"/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?res=approve",
	),
},
{
	type => "rule",
	comment => "inspectFile external approver rejects",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRule ARGS:res "\@inspectFile $ENV{CONF_DIR}/inspectfile-verdict.sh" "phase:2,id:500402,deny,status:403"
	),
	match_log => {
		error => [ qr/rejected by the approver script.*id "500402"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?res=reject",
	),
},
{
	type => "rule",
	comment => "inspectFile external approver without output is a match",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRule ARGS:res "\@inspectFile $ENV{CONF_DIR}/inspectfile-verdict.sh" "phase:2,id:500403,deny,status:403"
	),
	match_log => {
		error => [ qr/no verdict, treated as rejected.*id "500403"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?res=no-output",
	),
},
{
	type => "rule",
	comment => "inspectFile external approver that times out is a match",
	conf => qq(
		Timeout 1
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRule ARGS:res "\@inspectFile $ENV{CONF_DIR}/inspectfile-verdict.sh" "phase:2,id:500404,deny,status:403"
	),
	match_log => {
		error => [ qr/no verdict, treated as rejected.*id "500404"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?res=slow",
	),
},
{
	type => "rule",
	comment => "inspectFile: a first value without verdict makes the rule match (decoy before a rejected value)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRule ARGS "\@inspectFile $ENV{CONF_DIR}/inspectfile-verdict.sh" "phase:2,id:500405,deny,status:403"
	),
	match_log => {
		error => [ qr/id "500405"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?a=no-output&b=reject",
	),
},
{
	type => "rule",
	comment => "inspectFile Lua approver that fails is a match",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRule ARGS:res "\@inspectFile $ENV{CONF_DIR}/inspectfile-error.lua" "phase:2,id:500406,deny,status:403"
	),
	match_log => {
		error => [ qr/approver failed.*no verdict, treated as rejected.*id "500406"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?res=approve",
	),
},
