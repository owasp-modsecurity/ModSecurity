### SecParseXmlIntoArgs: attribute values and the own text of elements with children
{
	type => "rule",
	comment => "SecParseXmlIntoArgs OnlyArgs, attribute value reaches ARGS",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500320, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule ARGS:xml.user.\@name "\@streq attack" "id:500321,phase:2,t:none,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<user name=\"attack\"><id>7</id></user>",
	),
},
{
	type => "rule",
	comment => "SecParseXmlIntoArgs OnlyArgs, text next to an empty child element reaches ARGS",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500320, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule ARGS:xml.user.name "\@streq attack" "id:500321,phase:2,t:none,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<user><name>attack<b/></name></user>",
	),
},
{
	type => "rule",
	comment => "SecParseXmlIntoArgs OnlyArgs, text split by a child element is joined",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500320, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule ARGS:xml.a "\@streq attack" "id:500321,phase:2,t:none,deny,status:403,chain"
		        SecRule ARGS:xml.a.c "\@streq z" "t:none"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<a>at<c>z</c>tack<b/></a>",
	),
},
{
	type => "rule",
	comment => "SecParseXmlIntoArgs On, namespaced attribute and references in attribute values",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500320, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule ARGS:xml.r.a.\@p:k "\@streq v&w <x" "id:500321,phase:2,t:none,deny,status:403,chain"
		        SecRule ARGS:xml.r.a.\@j "\@streq &#38;" "t:none"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<r xmlns:p=\"urn:x\"><a p:k=\"v&amp;w &lt;x\" j=\"&amp;#38;\"/></r>",
	),
},
{
	type => "rule",
	comment => "SecParseXmlIntoArgs OnlyArgs, white space between tags adds no argument",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500320, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule ARGS_NAMES "!\@streq xml.r.a" "id:500321,phase:2,t:none,deny,status:403"
		SecRule ARGS:xml.r.a "\@streq 1" "id:500322,phase:2,t:none,deny,status:402"
	),
	match_response => {
		status => qr/^402$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<r>\n  <a>1</a>\n\t\r\n</r>",
	),
},
{
	type => "rule",
	comment => "SecParseXmlIntoArgs OnlyArgs, attributes count against SecArgumentsLimit",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs OnlyArgs
		SecArgumentsLimit 2
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500320, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"

	),
	match_log => {
		debug => [ qr/Skipping request argument, over limit \(XML\): name "xml.r.\@c", value "3"/s, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<r a=\"1\" b=\"2\" c=\"3\"/>",
	),
},
{
	type => "rule",
	# An <!ATTLIST> default can only come from an internal subset (the ARGS
	# parser loads no external DTD), and the internal subset is refused:
	# the parse stops at the DOCTYPE, so the default never reaches ARGS.
	comment => "SecParseXmlIntoArgs OnlyArgs, ATTLIST declaration is refused, its default does not reach ARGS",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500320, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule ARGS:xml.r.\@d "\@streq attack" "id:500321,phase:2,t:none,deny,status:403"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500322,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}',chain"
		        SecRule &ARGS:xml.r.\@d "\@eq 0" "t:none"
	),
	match_log => {
		error => [ qr/id "500322".*msg "XML parsing error: XML: DTD internal subset is not allowed\."/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<!DOCTYPE r [<!ATTLIST r d CDATA \"attack\">]><r/>",
	),
},
{
	type => "rule",
	comment => "SecParseXmlIntoArgs OnlyArgs, namespace declarations reach ARGS",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500320, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule ARGS:xml.r.\@xmlns:p "\@streq attack" "id:500321,phase:2,t:none,deny,status:403,chain"
		        SecRule ARGS:xml.r.\@xmlns "\@streq urn:a&b" "t:none,chain"
		        SecRule &ARGS:xml.r.q.\@xmlns "\@eq 1" "t:none"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<r xmlns:p=\"attack\" xmlns=\"urn:a&amp;b\"><p:x/><q xmlns=\"\"/></r>",
	),
},
{
	type => "rule",
	comment => "SecParseXmlIntoArgs OnlyArgs, namespace declarations count against SecArgumentsLimit",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs OnlyArgs
		SecArgumentsLimit 1
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500320, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
	),
	match_log => {
		debug => [ qr/Skipping request argument, over limit \(XML\): name "xml.r.\@xmlns:b", value "v"/s, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<r xmlns:a=\"u\" xmlns:b=\"v\"/>",
	),
},
