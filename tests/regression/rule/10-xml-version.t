### XML request bodies must be XML 1.0
{
	type => "rule",
	comment => "XML 1.1 body is refused",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500380, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"

	),
	match_log => {
		error => [ qr/XML parser error: XML: Unsupported XML version \(only 1\.0 is accepted\)\./, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<?xml version=\"1.1\"?><job><id>'\xc2\x85UNION\xc2\x85SELECT</id></job>",
	),
},
{
	type => "rule",
	comment => "XML 1.1 body is refused with SecParseXmlIntoArgs OnlyArgs",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500380, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"

	),
	match_log => {
		error => [ qr/XML parser error: XML: Unsupported XML version \(only 1\.0 is accepted\)\./, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<?xml version=\"1.1\"?><job><id>'\xc2\x85UNION\xc2\x85SELECT</id></job>",
	),
},
{
	type => "rule",
	comment => "XML 1.1 body is refused with SecParseXmlIntoArgs On",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500380, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"

	),
	match_log => {
		error => [ qr/XML parser error: XML: Unsupported XML version \(only 1\.0 is accepted\)\./, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<?xml version=\"1.1\" encoding=\"UTF-8\"?><job><id>x</id></job>",
	),
},
{
	type => "rule",
	comment => "Other XML 1.x versions are refused",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500380, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"

	),
	match_log => {
		error => [ qr/XML parser error: XML: Unsupported XML version \(only 1\.0 is accepted\)\./, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<?xml version=\"1.5\"?><job><id>x</id></job>",
	),
},
{
	type => "rule",
	comment => "XML 1.0 body is parsed",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500380, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule XML:/* "\@streq attack" "id:500381,phase:2,t:none,deny,status:403,chain"
		        SecRule ARGS:xml.job.id "\@streq attack" "t:none"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<?xml version=\"1.0\"?><job><id>attack</id></job>",
	),
},
{
	type => "rule",
	comment => "XML body without a declaration is parsed",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500380, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule ARGS:xml.job.id "\@streq attack" "id:500381,phase:2,t:none,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<job><id>attack</id></job>",
	),
},
