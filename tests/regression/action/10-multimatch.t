### multiMatch: the operator runs on every value a transformation changed

### A single tab rewritten to a space by t:compressWhitespace
{
	type => "rule",
	comment => "multiMatch: t:compressWhitespace rewrites a single tab",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS "\@contains union select" "id:1001,phase:2,deny,status:403,t:none,t:compressWhitespace,multiMatch"
	),
	match_log => {
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?q=union%09select"
	),
},

### A run of spaces collapsed by t:compressWhitespace (unchanged behaviour)
{
	type => "rule",
	comment => "multiMatch: t:compressWhitespace collapses a run",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS "\@contains union select" "id:1001,phase:2,deny,status:403,t:none,t:compressWhitespace,multiMatch"
	),
	match_log => {
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?q=union%20%20select"
	),
},

### A value that t:compressWhitespace leaves as it is
{
	type => "rule",
	comment => "multiMatch: t:compressWhitespace leaves a single space",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS "\@contains union select" "id:1001,phase:2,pass,log,t:none,t:compressWhitespace,multiMatch,setvar:tx.n=+1"
		SecRule TX:n "\@eq 1" "id:1002,phase:2,deny,status:403"
	),
	match_log => {
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?q=union%20select"
	),
},
