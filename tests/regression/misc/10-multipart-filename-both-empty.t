### Multipart: an empty filename next to filename* adds no empty FILES entry

{
	type => "misc",
	comment => "multipart: filename=\"\" next to filename* gives one FILES entry",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule &FILES:q "\@eq 1" "id:500350,phase:2,deny,status:403,log,t:none"
	),
	match_log => {
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=abc),
		],
		"--abc\r\n"
		. "Content-Disposition: form-data; name=\"q\"; filename=\"\"; filename*=UTF-8''shell.php\r\n"
		. "Content-Type: text/plain\r\n"
		. "\r\n"
		. "attack\r\n"
		. "--abc--\r\n",
	),
},
