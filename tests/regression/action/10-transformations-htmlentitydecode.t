### htmlEntityDecode: &lt, &gt and &quot without a semicolon before a letter
{
	type => "rule",
	comment => "transformation: none,htmlEntityDecode, names without a semicolon",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS "\@rx <img" "id:1,phase:2,deny,status:403,t:none,t:htmlEntityDecode"
	),
	match_log => {
		debug => [ qr/T \(0\) htmlEntityDecode: "<img src="x"onerror="alert\(1\)">"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?comment=%26ltimg%20src%3D%26quotx%26quotonerror%3D%26quotalert%281%29%26quot%26gt"
	),
},
