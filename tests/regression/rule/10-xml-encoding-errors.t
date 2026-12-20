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
		# libxml2 2.9.14 keeps no message for this error, 2.15 does:
		# "error <code>." or "error <code>: <message>".
		debug => [ qr/XML: libxml2 error \d+[.:].*XML: Parsing complete \(well_formed 0\)/s, 1 ],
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
{
	type => "rule",
	comment => "XML body with an undecodable UTF-16 sequence inside the document (SecParseXmlIntoArgs On)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500364, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule ARGS:xml.order.comment "\@rx attack" "id:500365,phase:2,t:none,log,deny,status:403"
	),
	match_log => {
		error => [ qr/XML parser error: XML: Failed to parse document\./, 1 ],
		-error => [ qr/id "500365"/, 1 ],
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
	comment => "XML body with an undecodable UTF-16 sequence inside the document (SecParseXmlIntoArgs OnlyArgs)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500364, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule ARGS:xml.order.comment "\@rx attack" "id:500365,phase:2,t:none,log,deny,status:403"
	),
	match_log => {
		error => [ qr/XML parser error: XML: Failed to parse document for ARGS\./, 1 ],
		-error => [ qr/id "500365"/, 1 ],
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

# The same error after more than one input chunk of valid UTF-16.
{
	type => "rule",
	comment => "XML body with an undecodable UTF-16 sequence after several input chunks",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500366, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500367,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
	),
	# Where libxml2 reports the error depends on its version: 2.15 reports
	# it while parsing the later chunk (a request body error, 400 from the
	# REQBODY_ERROR rule); 2.9.14 reports it only in the final parse (the
	# existing 500). Either way the body is refused.
	match_log => {
		debug => [ qr/XML: Continue parsing\..*XML: libxml2 error -?\d+[.:]/s, 1 ],
		error => [ qr/XML: Failed to parse document\./, 1 ],
	},
	match_response => {
		status => qr/^(?:400|500)$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"\xff\xfe" . join("\x00", split(//, q(<?xml version="1.0" encoding="UTF-16"?><order><p>) . ("x" x 20000) . q(</p>))) . "\x00"
		. "\x00\xd8\x41\x00"
		. join("\x00", split(//, q(<comment>attack</comment></order>))) . "\x00",
	),
},
{
	type => "rule",
	comment => "XML body with an undecodable UTF-16 sequence before the last input chunk",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500368, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500369,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
	),
	# More input follows the undecodable sequence, so every libxml2
	# version reports the error while a later chunk is parsed: a request
	# body error, and the final parse never runs.
	match_log => {
		debug => [ qr/XML: Continue parsing\..*XML: libxml2 error -?\d+[.:]/s, 1 ],
		-debug => [ qr/XML: Parsing complete/, 1 ],
		error => [ qr/XML parsing error: XML: Failed to parse document\..*id "500369"/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"\xff\xfe" . join("\x00", split(//, q(<?xml version="1.0" encoding="UTF-16"?><order><p>) . ("x" x 20000) . q(</p>))) . "\x00"
		. "\x00\xd8\x41\x00"
		. join("\x00", split(//, q(<comment>attack</comment><q>) . ("y" x 20000) . q(</q></order>))) . "\x00",
	),
},
