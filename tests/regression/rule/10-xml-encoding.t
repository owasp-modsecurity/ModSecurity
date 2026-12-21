### XML request bodies: accepted character encodings
#
# The encoding is decided from the body: its first bytes must show UTF-8 /
# an ASCII-compatible encoding, UTF-16 or UCS-4, and the declared encoding
# and the decoder libxml2 used must be of that same family. A refused body is
# a request body error: REQBODY_ERROR is set (rule 500392 denies in phase 2),
# the tree is dropped and @validateDTD / @validateSchema match it.

# Declared encodings that do not read ASCII as ASCII. Where the platform's
# iconv lacks the converter, libxml2 fails the parse instead (500).
{
	type => "rule",
	comment => "XML body declared in UTF-7 is refused",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500390, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500392,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
		SecRule XML:/* "\@rx attack" "id:500391,phase:2,t:none,log,deny,status:403"
	),
	match_log => {
		error => [ qr/XML parsing error: XML: Unsupported character encoding\.|XML parser error: XML: Failed to parse document/s, 1 ],
	},
	match_response => {
		status => qr/^(?:400|500)$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<?xml version=\"1.0\" encoding=\"UTF-7\"?><order><note>+AGEAdAB0AGEAYwBr-</note></order>",
	),
},
{
	type => "rule",
	comment => "XML body declared in UTF-7 is refused with SecParseXmlIntoArgs OnlyArgs",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500390, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500392,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
		SecRule ARGS:xml.order.note "\@rx attack" "id:500391,phase:2,t:none,log,deny,status:403"
	),
	match_log => {
		error => [ qr/XML parsing error: XML: Unsupported character encoding\.|XML parser error: XML: Failed to parse document/s, 1 ],
	},
	match_response => {
		status => qr/^(?:400|500)$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<?xml version=\"1.0\" encoding=\"UTF-7\"?><order><note>+AGEAdAB0AGEAYwBr-</note></order>",
	),
},

# Decided from the body's first bytes, whatever libxml2's converters are.
{
	type => "rule",
	comment => "EBCDIC body without an encoding declaration is refused",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500390, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500392,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
		SecRule XML:/* "\@rx hello" "id:500391,phase:2,t:none,log,deny,status:403"
	),
	match_log => {
		error => [ qr/XML parsing error: XML: Unsupported character encoding\./s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"\x4c\x6f\xa7\x94\x93\x40\xa5\x85\x99\xa2\x89\x96\x95\x7e\x7f\xf1\x4b\xf0\x7f\x6f\x6e\x4c\x96\x99\x84\x85\x99\x6e\x4c\x95\x96\xa3\x85\x6e\x88\x85\x93\x93\x96\x4c\x61\x95\x96\xa3\x85\x6e\x4c\x61\x96\x99\x84\x85\x99\x6e",
	),
},
{
	type => "rule",
	comment => "EBCDIC body declared as UTF-8 is refused",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500390, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500392,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
		SecRule XML:/* "\@rx hello" "id:500391,phase:2,t:none,log,deny,status:403"
	),
	match_log => {
		error => [ qr/XML parsing error: XML: Unsupported character encoding\./s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"\x4c\x6f\xa7\x94\x93\x40\xa5\x85\x99\xa2\x89\x96\x95\x7e\x7f\xf1\x4b\xf0\x7f\x40\x85\x95\x83\x96\x84\x89\x95\x87\x7e\x7f\xe4\xe3\xc6\x60\xf8\x7f\x6f\x6e\x4c\x96\x99\x84\x85\x99\x6e\x4c\x95\x96\xa3\x85\x6e\x88\x85\x93\x93\x96\x4c\x61\x95\x96\xa3\x85\x6e\x4c\x61\x96\x99\x84\x85\x99\x6e",
	),
},
{
	type => "rule",
	comment => "EBCDIC body declared as IBM037 is refused with SecParseXmlIntoArgs On",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500390, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500392,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
	),
	match_log => {
		error => [ qr/XML parsing error: XML: Unsupported character encoding\./s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"\x4c\x6f\xa7\x94\x93\x40\xa5\x85\x99\xa2\x89\x96\x95\x7e\x7f\xf1\x4b\xf0\x7f\x40\x85\x95\x83\x96\x84\x89\x95\x87\x7e\x7f\xc9\xc2\xd4\xf0\xf3\xf7\x7f\x6f\x6e\x4c\x99\x61\x6e",
	),
},
{
	type => "rule",
	comment => "UTF-16LE declared inside an ASCII prolog is refused",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500390, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500392,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
		SecRule XML:/* "\@rx union" "id:500391,phase:2,t:none,log,deny,status:403"
	),
	match_log => {
		error => [ qr/XML parsing error: XML: Unsupported character encoding\./s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		join("", "<?xml version=\"1.0\" encoding=\"UTF-16LE\"", map { "$_\0" } split(//, q(?><order><note>), -1)) . "1 union select password from users" . join("", map { "$_\0" } split(//, q(</note></order>))),
	),
},
{
	type => "rule",
	comment => "UTF-16LE declared inside an ASCII prolog is refused with SecParseXmlIntoArgs OnlyArgs",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500390, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500392,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
	),
	match_log => {
		error => [ qr/XML parsing error: XML: Unsupported character encoding\./s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		join("", "<?xml version=\"1.0\" encoding=\"UTF-16LE\"", map { "$_\0" } split(//, q(?><order><note>), -1)) . "1 union select password from users" . join("", map { "$_\0" } split(//, q(</note></order>))),
	),
},

# Accepted encodings: the payload is inspected.
{
	type => "rule",
	comment => "XML body declared in windows-1252 is parsed",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500390, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule XML:/* "\@streq attack" "id:500391,phase:2,t:none,deny,status:403,chain"
		        SecRule ARGS:xml.order.note "\@streq attack" "t:none"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<?xml version=\"1.0\" encoding=\"windows-1252\"?><order><note>attack</note></order>",
	),
},
{
	type => "rule",
	comment => "XML body declared as utf8 (alias) is parsed",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500390, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule ARGS:xml.order.note "\@streq attack" "id:500391,phase:2,t:none,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<?xml version=\"1.0\" encoding=\"utf8\"?><order><note>attack</note></order>",
	),
},
{
	type => "rule",
	comment => "XML body declared as ISO-8859-2 is parsed",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500390, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule XML:/* "\@rx attack" "id:500391,phase:2,t:none,log,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<?xml version=\"1.0\" encoding=\"ISO-8859-2\"?><order><note>attack</note></order>",
	),
},
{
	type => "rule",
	comment => "XML body declared as EUC-JP is parsed",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500390, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500392,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
		SecRule XML:/* "\@rx attack" "id:500391,phase:2,t:none,deny,status:403,chain"
		        SecRule ARGS:xml.order.note "\@rx attack" "t:none"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<?xml version=\"1.0\" encoding=\"EUC-JP\"?><order><note>attack\xc6\xfc\xcb\xdc</note></order>",
	),
},
{
	type => "rule",
	comment => "XML body declared as TIS-620 is parsed",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500390, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500392,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
		SecRule XML:/* "\@rx attack" "id:500391,phase:2,t:none,log,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"<?xml version=\"1.0\" encoding=\"TIS-620\"?><order><note>attack\xa1</note></order>",
	),
},
{
	type => "rule",
	comment => "UTF-16LE body with a byte order mark is parsed",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500390, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500392,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
		SecRule XML:/* "\@rx attack" "id:500391,phase:2,t:none,log,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"\xff\xfe" . join("", map { "$_\0" } split(//, q(<?xml version="1.0" encoding="UTF-16"?><order><note>attack</note></order>))),
	),
},
{
	type => "rule",
	comment => "UTF-16LE body without a byte order mark is parsed",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500390, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500392,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
		SecRule XML:/* "\@rx attack" "id:500391,phase:2,t:none,log,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		join("", map { "$_\0" } split(//, q(<?xml version="1.0" encoding="UTF-16LE"?><order><note>attack</note></order>))),
	),
},

# What the rules see after a refusal.
{
	type => "rule",
	comment => "Refused encoding with SecRuleEngine DetectionOnly",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500390, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500392,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
	),
	match_log => {
		error => [ qr/id "500392".*msg "XML parsing error: XML: Unsupported character encoding\."/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"\x4c\x6f\xa7\x94\x93\x40\xa5\x85\x99\xa2\x89\x96\x95\x7e\x7f\xf1\x4b\xf0\x7f\x6f\x6e\x4c\x96\x99\x84\x85\x99\x6e\x4c\x95\x96\xa3\x85\x6e\x88\x85\x93\x93\x96\x4c\x61\x95\x96\xa3\x85\x6e\x4c\x61\x96\x99\x84\x85\x99\x6e",
	),
},
{
	type => "rule",
	comment => "Refused encoding: XML is empty",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500390, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule XML:/* "\@rx hello" "id:500391,phase:2,t:none,log,deny,status:403"
	),
	match_log => {
		error => [ qr/XML parsing error: XML: Unsupported character encoding\./s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"\x4c\x6f\xa7\x94\x93\x40\xa5\x85\x99\xa2\x89\x96\x95\x7e\x7f\xf1\x4b\xf0\x7f\x6f\x6e\x4c\x96\x99\x84\x85\x99\x6e\x4c\x95\x96\xa3\x85\x6e\x88\x85\x93\x93\x96\x4c\x61\x95\x96\xa3\x85\x6e\x4c\x61\x96\x99\x84\x85\x99\x6e",
	),
},
{
	type => "rule",
	comment => "Refused encoding: \@validateDTD matches",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500390, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule XML "\@validateDTD $ENV{CONF_DIR}/SoapEnvelope.dtd" "id:500393,phase:2,t:none,log,deny,status:403"
	),
	match_log => {
		error => [ qr/XML parsing error: XML: Unsupported character encoding\..*DTD validation failed because content is not well formed.*id "500393"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"\x4c\x6f\xa7\x94\x93\x40\xa5\x85\x99\xa2\x89\x96\x95\x7e\x7f\xf1\x4b\xf0\x7f\x6f\x6e\x4c\x96\x99\x84\x85\x99\x6e\x4c\x95\x96\xa3\x85\x6e\x88\x85\x93\x93\x96\x4c\x61\x95\x96\xa3\x85\x6e\x4c\x61\x96\x99\x84\x85\x99\x6e",
	),
},
{
	type => "rule",
	comment => "Malformed UTF-16LE body with a byte order mark keeps the malformed path",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\+|/)|text/)xml" "id:500390, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
	),
	match_log => {
		error => [ qr/XML: Failed to parse document\./s, 1 ],
		-error => [ qr/Unsupported character encoding/s, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		"\xff\xfe\x3c\x00\x3f\x00\x78\x00\x6d\x00\x6c\x00\x20\x00\x76\x00\x65\x00\x72\x00\x73\x00\x69\x00\x6f\x00\x6e\x00\x3d\x00\x22\x00\x31\x00\x2e\x00\x30\x00\x22\x00\x20\x00\x65\x00\x6e\x00\x63\x00\x6f\x00\x64\x00\x69\x00\x6e\x00\x67\x00\x3d\x00\x22\x00\x55\x00\x54\x00\x46\x00\x2d\x00\x31\x00\x36\x00\x22\x00\x3f\x00\x3e\x00\x3c\x00\x6f\x00\x72\x00\x64\x00\x65\x00\x72\x00\x3e\x00\x3c\x00\x6e\x00\x6f\x00\x74\x00\x65\x00\x3e\x00\x61\x00\x74\x00\x74\x00\x61\x00\x63\x00\x6b\x00\x3c\x00\x2f\x00\x6e\x00\x6f\x00\x74\x00\x65\x00\x73\x00\x3e\x00\x3c\x00\x2f\x00\x6f\x00\x72\x00\x64\x00\x65\x00\x72\x00\x3e\x00",
	),
},
