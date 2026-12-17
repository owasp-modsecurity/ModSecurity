### @inspectFile: the approver judges the whole value

{
	type => "rule",
	comment => "inspectFile Lua approver rejects a value",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRule ARGS:res "\@inspectFile $ENV{CONF_DIR}/inspectfile-value-attack.lua" "phase:2,id:500411,deny,status:403"
	),
	match_log => {
		error => [ qr/value contains ATTACK.*id "500411"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?res=xATTACK",
	),
},
{
	type => "rule",
	comment => "inspectFile Lua approver gets the value after a NUL byte",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRule ARGS:res "\@inspectFile $ENV{CONF_DIR}/inspectfile-value-attack.lua" "phase:2,id:500412,deny,status:403"
	),
	match_log => {
		error => [ qr/value contains ATTACK.*id "500412"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?res=x%00ATTACK",
	),
},
{
	type => "rule",
	comment => "inspectFile Lua approver approves a value with a NUL byte",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRule ARGS:res "\@inspectFile $ENV{CONF_DIR}/inspectfile-value-attack.lua" "phase:2,id:500413,deny,status:403"
	),
	match_log => {
		-error => [ qr/id "500413"/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?res=x%00y",
	),
},
{
	type => "rule",
	comment => "inspectFile external approver approves a value",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRule ARGS:res "\@inspectFile $ENV{CONF_DIR}/inspectfile-value.sh" "phase:2,id:500414,deny,status:403"
	),
	match_log => {
		-error => [ qr/id "500414"/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?res=xy",
	),
},
{
	type => "rule",
	comment => "inspectFile external approver: value with a NUL byte is a match",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRule ARGS:res "\@inspectFile $ENV{CONF_DIR}/inspectfile-value.sh" "phase:2,id:500415,deny,status:403"
	),
	match_log => {
		error => [ qr/NUL byte.*treated as rejected.*id "500415"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?res=x%00y",
	),
},
