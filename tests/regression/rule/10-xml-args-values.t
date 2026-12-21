### SecParseXmlIntoArgs: argument names and values built from many pieces

# Text that arrives in many pieces (references, line ends), a long value
# followed by short ones and a long path followed by shorter ones: every
# argument must have exactly its own name and value. The long value (100
# bytes) is more than the first allocation of the value buffer (64 bytes),
# so the buffer is grown while it holds text, and the short values after it
# reuse the grown buffer. These tests pin the output, which the linear-time
# building did not change, so they pass without it too; the time and memory
# taken are not checked here.
{
	type => "rule",
	comment => "SecParseXmlIntoArgs On, values and names built from many pieces",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500300, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule ARGS:xml.r.long "\@rx ^<{100}\$" "id:500301,phase:2,t:none,deny,status:403,chain"
		        SecRule ARGS:xml.r.s "\@streq x" "t:none,chain"
		        SecRule ARGS:xml.r.deep.deeper.deepest "\@streq v&w" "t:none,chain"
		        SecRule ARGS:xml.r.lines "\@rx ^a\\nb\\nc\$" "t:none,chain"
		        SecRule ARGS:xml.r.t "\@streq y" "t:none,chain"
		        SecRule ARGS_NAMES "\@streq xml.r.t" "t:none"
	),
	match_log => {
		debug => [ qr/Adding XML argument 'xml.r.s' with value 'x'.*Adding XML argument 'xml.r.deep.deeper.deepest' with value 'v&w'.*Adding XML argument 'xml.r.t' with value 'y'/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<r><long>" . ("&lt;" x 100) . "</long><s>x</s><deep><deeper><deepest>v&amp;w</deepest></deeper></deep><lines>a\r\nb\r\nc</lines><t>y</t></r>",
	),
},
{
	type => "rule",
	comment => "SecParseXmlIntoArgs OnlyArgs, no name keeps a longer earlier path",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500302, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule ARGS_NAMES "!\@rx ^xml\\.r\\.(?:aaaaaaaaaaaaaaaaaaaa\\.b|c)\$" "id:500303,phase:2,t:none,deny,status:403"
		SecRule ARGS:xml.r.c "\@streq 2" "id:500304,phase:2,t:none,deny,status:402"
	),
	match_response => {
		status => qr/^402$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<r><aaaaaaaaaaaaaaaaaaaa><b>1111111111</b></aaaaaaaaaaaaaaaaaaaa><c>2</c></r>",
	),
},
