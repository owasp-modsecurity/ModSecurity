### sqlHexDecode: a literal that decodes to a NUL byte does not end the value
{
	type => "rule",
	comment => "transformation: none,sqlHexDecode, 0x00 in front of the payload",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS "\@rx (?i)union\\\\s+select" "id:1,phase:2,deny,status:403,t:none,t:sqlHexDecode"
	),
	match_log => {
		debug => [ qr/T \(0\) sqlHexDecode: "\\x00 UNION SELECT password FROM users"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=0x00%20UNION%20SELECT%20password%20FROM%20users"
	),
},

### sqlHexDecode: a literal with an odd number of digits has an implied leading 0
{
	type => "rule",
	comment => "transformation: none,sqlHexDecode, odd number of digits",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS "\@rx (?i)<script" "id:1,phase:2,deny,status:403,t:none,t:sqlHexDecode"
	),
	match_log => {
		debug => [ qr/T \(0\) sqlHexDecode: "\\t<script>alert\(1\)<\/script>"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?name=0x93c7363726970743e616c6572742831293c2f7363726970743e"
	),
},
