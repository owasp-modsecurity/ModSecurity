### XML request bodies that libxml2 cannot decode

# UTF-16LE with a byte order mark; an unpaired surrogate (00 D8) inside the
# document or after the root element must make the parse fail.
{
	type => "rule",
	comment => "XML body with an undecodable UTF-16 sequence inside the document",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500360, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
	),
	match_log => {
		debug => [ qr/XML: Parsing complete \(well_formed 0\)/, 1 ],
		error => [ qr/XML parser error: XML: Failed to parse document\./, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"\xff\xfe" . join("\x00", split(//, q(<?xml version="1.0" encoding="UTF-16"?><order>))) . "\x00"
		. "\x00\xd8\x41\x00"
		. join("\x00", split(//, q(<comment>attack</comment></order>))) . "\x00",
	),
},
{
	type => "rule",
	comment => "XML body with an undecodable UTF-16 sequence after the root element",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500361, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
	),
	match_log => {
		debug => [ qr/XML: Parsing complete \(well_formed 0\)/, 1 ],
		error => [ qr/XML parser error: XML: Failed to parse document\./, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"\xff\xfe" . join("\x00", split(//, q(<?xml version="1.0" encoding="UTF-16"?><order><comment>attack</comment></order>))) . "\x00"
		. "\x00\xd8\x20\x00",
	),
},
{
	type => "rule",
	comment => "XML body in valid UTF-16 is parsed",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500362, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule XML:/* "\@streq attack" "id:500363,phase:2,t:none,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"\xff\xfe" . join("\x00", split(//, q(<?xml version="1.0" encoding="UTF-16"?><order><comment>attack</comment></order>))) . "\x00",
	),
},
