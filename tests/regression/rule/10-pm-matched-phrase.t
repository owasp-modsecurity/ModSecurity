### @pm reports the listed phrase that matched (message and TX:0)

{
	type => "rule",
	comment => "pm matched phrase: control: phrase found directly",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS:x "\@pm abc" "id:500601,phase:2,deny,status:403,capture,logdata:'tx0=%{TX.0}'"
	),
	match_log => {
		error => [ qr/Matched phrase "abc" at ARGS:x\..*\[data "tx0=abc"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?x=xabcx",
	),
},

{
	type => "rule",
	comment => "pm matched phrase: phrase reached through o_match",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS:x "\@pm aabx b" "id:500602,phase:2,deny,status:403,capture,logdata:'tx0=%{TX.0}'"
	),
	match_log => {
		error => [ qr/Matched phrase "b" at ARGS:x\..*\[data "tx0=b"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?x=aab",
	),
},

{
	type => "rule",
	comment => "pm matched phrase: o_match after a multi-step fail chain",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS:x "\@pm abcdex bcdy cdz de" "id:500603,phase:2,deny,status:403,capture,logdata:'tx0=%{TX.0}'"
	),
	match_log => {
		error => [ qr/Matched phrase "de" at ARGS:x\..*\[data "tx0=de"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?x=abcde",
	),
},

{
	type => "rule",
	comment => "pm matched phrase: one-letter phrase reached through o_match",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS:x "\@pm bbac a" "id:500604,phase:2,deny,status:403,capture,logdata:'tx0=%{TX.0}'"
	),
	match_log => {
		error => [ qr/Matched phrase "a" at ARGS:x\..*\[data "tx0=a"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?x=cbba",
	),
},

{
	type => "rule",
	comment => "pm matched phrase: phrase inside the prefix of a longer phrase",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS:x "\@pm bin/rm sbin/rmt" "id:500605,phase:2,deny,status:403,capture,logdata:'tx0=%{TX.0}'"
	),
	match_log => {
		error => [ qr/Matched phrase "bin\/rm" at ARGS:x\..*\[data "tx0=bin\/rm"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?x=/sbin/rm",
	),
},

{
	type => "rule",
	comment => "pm matched phrase: phrase spelled as listed, not as the shared prefix",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS:x "\@pm BIN/RMT bin/rm" "id:500606,phase:2,deny,status:403,capture,logdata:'tx0=%{TX.0}'"
	),
	match_log => {
		error => [ qr/Matched phrase "bin\/rm" at ARGS:x\..*\[data "tx0=bin\/rm"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?x=bin/rm",
	),
},

{
	type => "rule",
	comment => "pm matched phrase: no listed phrase in the input",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS:x "\@pm abcde bcx cdy" "id:500607,phase:2,deny,status:403,capture,logdata:'tx0=%{TX.0}'"
	),
	match_log => {
		-error => [ qr/Matched phrase/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?x=abcdz",
	),
},

{
	type => "rule",
	comment => "pm matched phrase: phrase found through the o_match of the fail node",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS:x "\@pm abcd bcx c" "id:500608,phase:2,deny,status:403,capture,logdata:'tx0=%{TX.0}'"
	),
	match_log => {
		error => [ qr/Matched phrase "c" at ARGS:x\..*\[data "tx0=c"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?x=abcy",
	),
},

{
	type => "rule",
	comment => "pm matched phrase: phrase found at the end of a longer fail chain",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS:x "\@pm abcde bcdx cdy d" "id:500609,phase:2,deny,status:403,capture,logdata:'tx0=%{TX.0}'"
	),
	match_log => {
		error => [ qr/Matched phrase "d" at ARGS:x\..*\[data "tx0=d"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?x=abcdz",
	),
},

{
	type => "rule",
	comment => "pm matched phrase: TX:0 holds the listed spelling, not the input's",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:x "\@pm aabx b" "id:500610,phase:2,deny,status:403,capture,logdata:'tx0=%{TX.0}'"
	),
	match_log => {
		error => [ qr/Matched phrase "b" at ARGS:x\..*\[data "tx0=b"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?x=AAB",
	),
},

{
	type => "rule",
	comment => "pmFromFile matched phrase: phrase after the prefix of a longer listed phrase",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:User-Agent "\@pmFromFile $ENV{SCRIPT_DIR}/op/pmFromFile-02.dat" "id:500611,phase:1,deny,status:403,capture,logdata:'tx0=%{TX.0}'"
	),
	match_log => {
		error => [ qr/Matched phrase "ant-html" at REQUEST_HEADERS:User-Agent\..*\[data "tx0=ant-html"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[ "User-Agent" => "Mozilla/5.0 (compatible; ant-html)" ],
	),
},

{
	type => "rule",
	comment => "pmFromFile matched phrase: control: no listed phrase in the input",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:User-Agent "\@pmFromFile $ENV{SCRIPT_DIR}/op/pmFromFile-02.dat" "id:500612,phase:1,deny,status:403,capture,logdata:'tx0=%{TX.0}'"
	),
	match_log => {
		-error => [ qr/Matched phrase/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[ "User-Agent" => "Mozilla/5.0 (compatible; other)" ],
	),
},
