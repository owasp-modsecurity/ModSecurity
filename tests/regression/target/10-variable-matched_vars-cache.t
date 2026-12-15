### MATCHED_VARS and MATCHED_VARS_NAMES with the transformation cache enabled

{
	type => "target",
	comment => "MATCHED_VARS (SecCacheTransformations On)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecCacheTransformations On "minlen:1"
		SecRule ARGS "\@contains first" "id:1,phase:2,deny,status:403,t:none,chain"
		SecRule MATCHED_VARS "\@contains second" "t:none,t:lowercase"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\)\. String match "second" at ARGS:x\./, 1 ],
		debug => [ qr/CACHE: MATCHED_VARS \(ARGS:x\) transformations are not cacheable/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?x=first+SECOND",
	),
},
{
	type => "target",
	comment => "MATCHED_VARS_NAMES (SecCacheTransformations On)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecCacheTransformations On "minlen:1"
		SecRule ARGS "\@contains first" "id:1,phase:2,deny,status:403,t:none,chain"
		SecRule MATCHED_VARS_NAMES "\@streq args:x" "t:none,t:lowercase"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\)\. String match "args:x" at ARGS:x\./, 1 ],
		debug => [ qr/CACHE: MATCHED_VARS_NAMES \(ARGS:x\) transformations are not cacheable/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?x=first+SECOND",
	),
},
