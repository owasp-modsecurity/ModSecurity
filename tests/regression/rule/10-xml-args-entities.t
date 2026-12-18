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

	),
	match_log => {
		error => [ qr/XML parser error: XML: Unresolved entity reference in document for ARGS\./, 1 ],
	},
	match_response => {
		status => qr/^500$/,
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

	),
	match_log => {
		error => [ qr/XML parser error: XML: Unresolved entity reference in document for ARGS\./, 1 ],
	},
	match_response => {
		status => qr/^500$/,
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
	comment => "SecParseXmlIntoArgs OnlyArgs, internal entity next to an external identifier is an error",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500340, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"

	),
	match_log => {
		error => [ qr/XML parser error: XML: Unresolved entity reference in document for ARGS\./, 1 ],
	},
	match_response => {
		status => qr/^500$/,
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
	comment => "SecParseXmlIntoArgs On, unused entity declarations are not an error",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500340, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule ARGS:xml.order.comment "\@streq attack" "id:500341,phase:2,t:none,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<!DOCTYPE order [<!ENTITY a \"x\">]><order><comment>attack</comment></order>",
	),
},
