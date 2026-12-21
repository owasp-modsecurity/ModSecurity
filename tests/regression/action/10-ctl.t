### ctl

### ruleRemoveById
{
	type => "action",
	comment => "ruleRemoveById existing rule across phases",
	conf => qq(
		SecRuleEngine On
		SecAction "phase:2,id:666,deny"
		SecAction "phase:1,pass,ctl:ruleRemoveById=666,id:500030"
	),
	match_log => {
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "action",
	comment => "ruleRemoveById future rule across phases",
	conf => qq(
		SecRuleEngine On
		SecAction "phase:1,pass,ctl:ruleRemoveById=666,id:500031"
		SecAction "phase:2,id:666,deny"
	),
	match_log => {
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "action",
	comment => "ruleRemoveById future rule same phase",
	conf => qq(
		SecRuleEngine On
		SecAction "phase:1,pass,ctl:ruleRemoveById=666,id:500032"
		SecAction "phase:1,id:666,deny"
	),
	match_log => {
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},


# A rule runs its ctl actions once for every variable it matches. A removal
# that is already recorded is not recorded again, so later rules check it
# once, not once per earlier match.
{
	type => "action",
	comment => "ruleRemoveTargetById/ByTag/ByMsg recorded once for several matching variables",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS:a "\@streq 1" "phase:2,pass,nolog,id:500960,ctl:ruleRemoveTargetById=500961;ARGS:b,ctl:ruleRemoveTargetByTag=t-500962;ARGS:b,ctl:ruleRemoveTargetByMsg=m-500963;ARGS:b"
		SecRule ARGS:c|ARGS:b "\@streq x" "phase:2,deny,status:403,id:500961"
		SecRule ARGS:c|ARGS:b "\@streq x" "phase:2,deny,status:403,id:500962,tag:'t-500962'"
		SecRule ARGS:c|ARGS:b "\@streq x" "phase:2,deny,status:403,id:500963,msg:'m-500963'"
	),
	match_log => {
		debug => [ qr/Found exception target list \[ARGS:b\] for rule id 500961(?s:.*)against ARGS:b skipped\.(?s:.*)Found exception target list \[ARGS:b\] for rule id 500962(?s:.*)against ARGS:b skipped\.(?s:.*)Found exception target list \[ARGS:b\] for rule id 500963(?s:.*)against ARGS:b skipped\./, 1 ],
		-debug => [ qr/(Found exception target list \[ARGS:b\] for rule id 50096[123])\n[^\n]*\1\n/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?a=1&a=1&a=1&b=x&c=y",
	),
},
{
	type => "action",
	comment => "ruleRemoveById/ByTag/ByMsg recorded once for several matching variables",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS:a "\@streq 1" "phase:2,pass,nolog,id:500964,ctl:ruleRemoveById=500965,ctl:ruleRemoveByTag=t-500966,ctl:ruleRemoveByMsg=m-500967"
		SecAction "phase:2,deny,status:403,id:500965"
		SecAction "phase:2,deny,status:403,id:500966,tag:'t-500966'"
		SecAction "phase:2,deny,status:403,id:500967,msg:'m-500967'"
		SecAction "phase:2,pass,nolog,id:500968,tag:'t-other',msg:'m-other'"
	),
	match_log => {
		debug => [ qr/Not processing rule id="500965": removed by ctl action(?s:.*)Not processing rule id="500966": removed by ctl action(?s:.*)Not processing rule id="500967": removed by ctl action(?s:.*)Checking removal of rule msg="m-other" against: m-500967\n[^\n]*Checking removal of rule id="500968" against: 500965\n[^\n]*Checking removal of rule tag="t-other" against: t-500966\n/, 1 ],
		-debug => [ qr/(Checking removal of rule [^\n]*)\n[^\n]*\1\n/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?a=1&a=1&a=1",
	),
},
