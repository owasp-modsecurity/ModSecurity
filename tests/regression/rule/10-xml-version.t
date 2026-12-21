### XML request bodies must be XML 1.0
#
# A body declared with another version is refused as a request body error:
# REQBODY_ERROR is set (rule 500382 denies in phase 2), the tree is dropped and
# @validateDTD / @validateSchema match it.
{
	type => "rule",
	comment => "XML 1.1 body is refused",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500380, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500382,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
	),
	match_log => {
		error => [ qr/XML parsing error: XML: Unsupported XML version \(only 1\.0 is accepted\)\./, 1 ],
	},
	match_response => {
		status => qr/^400$/,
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
		SecRule REQBODY_ERROR "!\@eq 0" "id:500382,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
	),
	match_log => {
		error => [ qr/XML parsing error: XML: Unsupported XML version \(only 1\.0 is accepted\)\./, 1 ],
	},
	match_response => {
		status => qr/^400$/,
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
		SecRule REQBODY_ERROR "!\@eq 0" "id:500382,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
	),
	match_log => {
		error => [ qr/XML parsing error: XML: Unsupported XML version \(only 1\.0 is accepted\)\./, 1 ],
	},
	match_response => {
		status => qr/^400$/,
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
		SecRule REQBODY_ERROR "!\@eq 0" "id:500382,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
	),
	match_log => {
		error => [ qr/XML parsing error: XML: Unsupported XML version \(only 1\.0 is accepted\)\./, 1 ],
	},
	match_response => {
		status => qr/^400$/,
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
{
	type => "rule",
	comment => "XML 1.1 body is refused with SecRuleEngine DetectionOnly",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500380, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500382,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
	),
	match_log => {
		error => [ qr/id "500382".*msg "XML parsing error: XML: Unsupported XML version \(only 1\.0 is accepted\)\."/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<?xml version=\"1.1\"?><job><id>attack</id></job>",
	),
},
{
	type => "rule",
	comment => "XML 1.1 body is refused: XML is empty",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500380, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule XML:/* "\@rx attack" "id:500383,phase:2,t:none,log,deny,status:403"
	),
	match_log => {
		error => [ qr/XML parsing error: XML: Unsupported XML version \(only 1\.0 is accepted\)\./s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<?xml version=\"1.1\"?><job><id>attack</id></job>",
	),
},
{
	type => "rule",
	comment => "XML 1.1 body is refused: \@validateSchema matches",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500380, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule XML "\@validateSchema $ENV{CONF_DIR}/SoapEnvelope.xsd" "id:500384,phase:2,t:none,log,deny,status:403"
	),
	match_log => {
		error => [ qr/XML parsing error: XML: Unsupported XML version \(only 1\.0 is accepted\)\..*Schema validation failed because content is not well formed.*id "500384"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<?xml version=\"1.1\"?><job><id>attack</id></job>",
	),
},
