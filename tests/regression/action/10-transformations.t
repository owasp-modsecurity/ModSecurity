### Transformation tests

### pass, t:trim
{
	type => "rule",
	comment => "transformation: pass,t:trim",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRuleEngine On
		SecRule ARGS "\@contains test " "id:1,pass,t:trim"
	),
	match_log => {
		debug => [ qr/T \(0\) trim: "test"/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?param1=%20%20test%20%20&param2=test2"
	),
},

### lowercase
{
	type => "rule",
	comment => "transformation: pass,t:trim,t:lowercase",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRuleEngine On
		SecRule ARGS "\@contains wee" "id:1,pass,t:trim,t:lowercase"
	),
	match_log => {
		debug => [ qr/T \(0\) lowercase: "wee"/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?param1=%20%20WEE%20%20&param2=test2"
	),
},

### complex chained tfn
{
	type => "rule",
	comment => "transformation: none,utf8toUnicode,urlDecodeUni,htmlEntityDecode,jsDecode,cssDecode,removeNulls",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRuleEngine On
		SecRule ARGS "\@rx \(?i\)<script[^>]*>[\\s\\S]*?" "id:941110,phase:2,deny,capture,t:none,t:utf8toUnicode,t:urlDecodeUni,t:htmlEntityDecode,t:jsDecode,t:cssDecode,t:removeNulls"
	),
	match_log => {
		debug => [ qr/T \(0\) removeNulls: "<script >alert\(1\)<\/script>"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?var=%ef%bc%9cscript%20%ef%bc%9ealert%281%29%ef%bc%9c/script%ef%bc%9e"
	),
},

### utf8toUnicode must not cut the value at a NUL byte
{
	type => "rule",
	comment => "transformation: utf8toUnicode, NUL before the payload",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS:var "\@rx <script" "id:1,phase:2,deny,status:403,t:none,t:utf8toUnicode"
	),
	match_log => {
		debug => [ qr/T \(\d+\) Utf8toUnicode: "x%u0000<script>alert\(1\)<\/script>"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?var=x%00%3cscript%3ealert%281%29%3c/script%3e"
	),
},

### removeComments C, SQL style
{
	type => "rule",
	comment => "transformation: removeComments, C, SQL style",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRuleEngine On
		SecRule ARGS "\@rx UNIONSELECT" "id:941110,phase:2,deny,t:removeComments"
	),
	match_log => {
		debug => [ qr/T \(0\) removeComments: "UNIONSELECT"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?q=UNION%2F%2A%2A%2F%2F%2A%2A%2FSELECT"
	),
},

### removeComments HTML style
{
	type => "rule",
	comment => "transformation: removeComments, HTML style",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRuleEngine On
		SecRule ARGS "\@rx foobar" "id:941110,phase:2,deny,t:removeComments"
	),
	match_log => {
		debug => [ qr/T \(0\) removeComments: "foobar"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?q=foo%3C%21--%20comment%201%20--%3E%3C%21--%20comment%202%20--%3Ebar"
	),
},

### removeComments SQL line comment ends at the line feed
{
	type => "rule",
	comment => "transformation: removeComments, -- comment ends at the line feed",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRuleEngine On
		SecRule ARGS "\@rx (?i)union\\s+select" "id:941110,phase:2,deny,t:none,t:removeComments"
	),
	match_log => {
		debug => [ qr/T \(\d+\) removeComments: "0 \\nUNION SELECT password FROM users"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=0%20--%0aUNION%20SELECT%20password%20FROM%20users"
	),
},

### removeComments shell line comment ends at the line feed
{
	type => "rule",
	comment => "transformation: removeComments, # comment ends at the line feed",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRuleEngine On
		SecRule ARGS "\@rx (?i)union\\s+select" "id:941110,phase:2,deny,t:none,t:removeComments"
	),
	match_log => {
		debug => [ qr/T \(\d+\) removeComments: "0 \\nUNION SELECT password FROM users"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=0%20%23%20x%0d%0aUNION%20SELECT%20password%20FROM%20users"
	),
},

### removeComments: SQL -- comment with a CR runs to the line feed
{
	type => "rule",
	comment => "transformation: removeComments, SQL -- comment with a CR runs to the line feed",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRuleEngine On
		SecRule ARGS "\@rx (?i)union\\s+select" "id:941110,phase:2,deny,t:none,t:removeComments"
	),
	match_log => {
		debug => [ qr/T \(\d+\) removeComments: "0 UNION\\nSELECT password FROM users"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=0%20UNION--%0dx%0aSELECT%20password%20FROM%20users"
	),
},

### removeComments: # comment with a CR runs to the line feed
{
	type => "rule",
	comment => "transformation: removeComments, # comment with a CR runs to the line feed",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRuleEngine On
		SecRule ARGS "\@rx (?i)union\\s+select" "id:941110,phase:2,deny,t:none,t:removeComments"
	),
	match_log => {
		debug => [ qr/T \(\d+\) removeComments: "0 UNION\\nSELECT password FROM users"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=0%20UNION%23%0dx%0aSELECT%20password%20FROM%20users"
	),
},

### invalide base64 encoded with base64DecodeExt
{
	type => "rule",
	comment => "transformation: none,base64DecodeExt",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRuleEngine On
		SecRule \&REQUEST_HEADERS:foo "\@gt 0" "id:110,phase:1,deny,capture,t:none,t:base64DecodeExt"
	),
	match_log => {
		debug => [ qr/T \(0\) base64DecodeExt: ""/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Foo" => "dzBzV==YWxlcnQoMSk="
		]
	),
},

### base64DecodeExt: a stray "=" after the first digit of a group is skipped
{
	type => "rule",
	comment => "transformation: none,base64DecodeExt (stray padding)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS:data "\@contains <script" "id:120,phase:2,deny,status:403,t:none,t:base64DecodeExt"
	),
	match_log => {
		debug => [ qr/T \(0\) base64DecodeExt: "<script>alert\(1\)<\/script>"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?data=P%3DHNjcmlwdD5hbGVydCgxKTwvc2NyaXB0Pg%3D%3D"
	),
},

### base64DecodeExt: a NUL byte does not end decoding
{
	type => "rule",
	comment => "transformation: none,base64DecodeExt (NUL byte)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS:data "\@contains <script" "id:121,phase:2,deny,status:403,t:none,t:base64DecodeExt"
	),
	match_log => {
		debug => [ qr/T \(0\) base64DecodeExt: "<script>alert\(1\)<\/script>"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?data=PHNjcmlw%00dD5hbGVydCgxKTwvc2NyaXB0Pg%3D%3D"
	),
},

### decode base64 string with '-'
{
	type => "rule",
	comment => "transformation: none,base64DecodeExt",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Authorization "\@rx \(?i\)^Bearer[\\s\\x0b]+\(eyJ[\\-0-9_a-z]+\)\\." "id:100,phase:1,deny,capture,t:none,chain"
		SecRule TX:1 "\@rx \(?i\)alg[^0-9A-Z_a-z]*:[^0-9A-Z_a-z]*none" "t:base64DecodeExt"
	),
	match_log => {
		debug => [ qr/T \(0\) base64DecodeExt: "{\"p\":\"xx~\",\"alg\":\"none\",\"typ\":\"JWT\"}"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Authorization" => "Bearer eyJwIjoieHh-IiwiYWxnIjoibm9uZSIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJ0ZXN0In0."
		]
	),
},

### cmdLine
{
	type => "rule",
	comment => "transformation: none,cmdLine",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS "\@contains /etc/passwd" "id:1,phase:2,deny,status:403,t:none,t:cmdLine"
	),
	match_log => {
		debug => [ qr/T \(0\) cmdline: "localhost cat\/etc\/passwd"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?host=localhost%3bcat+/etc/pa'ss'wd"
	),
},

### cmdLine, NUL byte in the value must not end the transformation, and is kept
{
	type => "rule",
	comment => "transformation: none,cmdLine (NUL byte in the value)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS "\@contains /etc/passwd" "id:1,phase:2,deny,status:403,t:none,t:cmdLine"
	),
	match_log => {
		debug => [ qr/T \(0\) cmdline: "localhost\\x00 cat\/etc\/passwd"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?host=localhost%00%3bcat+/etc/pa'ss'wd"
	),
},

### cmdLine after a transformation that shortens the value in place
{
	type => "rule",
	comment => "transformation: none,compressWhitespace,cmdLine",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS "\@streq a b/.." "id:1,phase:2,deny,status:403,t:none,t:compressWhitespace,t:cmdLine"
	),
	match_log => {
		debug => [ qr/T \(0\) cmdline: "a b\/\.\."/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?param=a%20%20%20%20%20b/.."
	),
},

### base64Decode: a byte outside the alphabet does not end decoding
{
	type => "rule",
	comment => "transformation: none,base64Decode (byte outside the alphabet)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS:data "\@contains <script" "id:130,phase:2,deny,status:403,t:none,t:base64Decode"
	),
	match_log => {
		debug => [ qr/T \(0\) base64Decode: "<script>alert\(1\)<\/script>"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?data=PHNj.cmlwdD5hbGVydCgxKTwvc2NyaXB0Pg%3D%3D"
	),
},

### base64Decode: a NUL byte does not end decoding
{
	type => "rule",
	comment => "transformation: none,base64Decode (NUL byte)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS:data "\@contains <script" "id:131,phase:2,deny,status:403,t:none,t:base64Decode"
	),
	match_log => {
		debug => [ qr/T \(0\) base64Decode: "<script>alert\(1\)<\/script>"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?data=%00PHNjcmlwdD5hbGVydCgxKTwvc2NyaXB0Pg%3D%3D"
	),
},
