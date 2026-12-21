### SecParseXmlIntoArgs: entity references the ARGS parser cannot resolve
{
	type => "rule",
	comment => "SecParseXmlIntoArgs OnlyArgs, undeclared entity with an external identifier is an error",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500340, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500342,phase:2,t:none,deny,status:400"
	),
	match_log => {
		error => [ qr/XML parsing error: XML: Unresolved entity reference 'e' in document for ARGS\./, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<!DOCTYPE r SYSTEM \"x.dtd\"><r><a>attack&e;</a></r>",
	),
},
{
	type => "rule",
	comment => "SecParseXmlIntoArgs On, undeclared entity in an attribute value is an error",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500340, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500342,phase:2,t:none,deny,status:400"
	),
	match_log => {
		error => [ qr/XML parsing error: XML: Unresolved entity reference 'e' in document for ARGS\./, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<!DOCTYPE r SYSTEM \"x.dtd\"><r><a v=\"1&e;2\">x</a></r>",
	),
},
{
	type => "rule",
	comment => "SecParseXmlIntoArgs OnlyArgs, internal entity next to an external identifier is refused (internal subset)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500340, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500342,phase:2,t:none,deny,status:400"
	),
	match_log => {
		error => [ qr/XML parsing error: XML: DTD internal subset is not allowed\./, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<!DOCTYPE user SYSTEM \"x\" [<!ENTITY e \"attack\">]><user><name>&e;</name></user>",
	),
},
{
	type => "rule",
	comment => "SecParseXmlIntoArgs OnlyArgs, elements after an unresolved entity still reach ARGS",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500340, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule ARGS:xml.r.b "\@streq attack" "id:500343,phase:2,t:none,deny,status:403,chain"
		        SecRule REQBODY_ERROR "\@eq 1" "t:none"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<!DOCTYPE r SYSTEM \"x\"><r><a>&e;</a><b>attack</b></r>",
	),
},
{
	type => "rule",
	comment => "SecParseXmlIntoArgs OnlyArgs, unresolved entity in an earlier input chunk",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500340, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule ARGS:xml.r.b "\@streq attack" "id:500343,phase:2,t:none,deny,status:403,chain"
		        SecRule REQBODY_ERROR "\@eq 1" "t:none"
	),
	match_log => {
		debug => [ qr/XML: Continue parsing\..*XML: Continue parsing\./s, 1 ],
		error => [ qr/XML parsing error: XML: Unresolved entity reference 'e' in document for ARGS\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	# More than two input chunks of 8 KB: the reference is parsed while
	# reading the body (xml_process_chunk()), the element after it in a
	# later chunk.
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<!DOCTYPE r SYSTEM \"x\"><r><a>&e;</a><p>" . ("x" x 20000) . "</p><b>attack</b></r>",
	),
},
{
	type => "rule",
	comment => "SecParseXmlIntoArgs OnlyArgs, undeclared entity after a parameter entity reference is refused (internal subset)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500340, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500342,phase:2,t:none,deny,status:400"
	),
	# The parameter entity is declared in an internal subset, which is
	# refused before the parser reaches it, with every libxml2 version.
	match_log => {
		error => [ qr/XML parsing error: XML: DTD internal subset is not allowed\./, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<!DOCTYPE r [<!ENTITY \% p \"\"> \%p;]><r><a>attack&e;</a></r>",
	),
},
{
	type => "rule",
	comment => "SecParseXmlIntoArgs OnlyArgs, unresolved entity with SecRuleEngine DetectionOnly",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecRequestBodyAccess On
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500340, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule ARGS:xml.r.b "\@streq attack" "id:500344,phase:2,t:none,log,deny,status:403,msg:'%{REQBODY_ERROR_MSG}'"
	),
	# The request is not ended with 500 before phase 2: the rule sees the
	# element after the reference and the request body error message, and
	# DetectionOnly does not block.
	match_log => {
		error => [ qr/id "500344".*msg "XML parsing error: XML: Unresolved entity reference 'e' in document for ARGS\."/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<!DOCTYPE r SYSTEM \"x.dtd\"><r><a>x&e;</a><b>attack</b></r>",
	),
},
{
	type => "rule",
	comment => "SecParseXmlIntoArgs OnlyArgs, predefined entities and character references are kept",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500340, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule ARGS:xml.r.a "\@streq <&AB" "id:500341,phase:2,t:none,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<r><a>&lt;&amp;&#65;&#x42;</a></r>",
	),
},
{
	type => "rule",
	comment => "SecParseXmlIntoArgs OnlyArgs, unused entity declarations are refused with the internal subset",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500340, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500342,phase:2,t:none,deny,status:400"
		SecRule ARGS:xml.order.comment "\@streq attack" "id:500341,phase:2,t:none,deny,status:403"
	),
	match_log => {
		error => [ qr/XML parsing error: XML: DTD internal subset is not allowed\./, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<!DOCTYPE order [<!ENTITY a \"x\">]><order><comment>attack</comment></order>",
	),
},
