### @validateHash

# The hashes are HMAC-SHA1, with the key below, of "index.html?id=12",
# "index.html", "index.html?q=encrypted" and "index.html?crypt=1".
# SecHashEngine writes the first two into HTML links. The last two contain
# the parameter name, so only a Location header gets them signed: it is
# signed even if it already has the name or the parameter.


# The hash has to be the parameter that the signer appends: "?crypt=" or
# "&crypt=" at the end of the link.

{
	type => "misc",
	comment => "validateHash - signed link with a query string is accepted",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500400"
	),
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=12&crypt=ef7eb63002432f63af8e4d38f126db8528c297d7",
	),
},
{
	type => "misc",
	comment => "validateHash - signed link without a query string is accepted",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500401"
	),
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?crypt=b242d28fd0b4f0d4e659ea84c3b2f22376c7b1a8",
	),
},
{
	type => "misc",
	comment => "validateHash - signed absolute link is accepted",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI_RAW "\@validateHash index" "phase:1,deny,status:403,id:500402"
	),
	match_response => {
		status => qr/^200$/,
	},
	request => normalize_raw_request_data(qq(
		GET http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=12&crypt=ef7eb63002432f63af8e4d38f126db8528c297d7 HTTP/1.1
		Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
		Connection: close

	)),
},
{
	type => "misc",
	comment => "validateHash - link signed twice is accepted",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500403"
	),
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?crypt=1&crypt=3f52d6379895197f45f2cc5c8549bfa1f5b0dd42",
	),
},
{
	type => "misc",
	comment => "validateHash - signed link with the parameter name earlier in it is accepted",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500404"
	),
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?q=encrypted&crypt=13dfa9726f06f8eaa5fbc5ce2c03e49b1cd2f8c5",
	),
},
{
	type => "misc",
	comment => "validateHash - edited value is rejected",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500405"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=125&crypt=ef7eb63002432f63af8e4d38f126db8528c297d7",
	),
},
{
	type => "misc",
	comment => "validateHash - data after the hash is rejected",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500406"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=12&crypt=ef7eb63002432f63af8e4d38f126db8528c297d7&id=125",
	),
},
{
	type => "misc",
	comment => "validateHash - hash without a parameter separator is rejected",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500407"
	),
	match_log => {
		error => [ qr/Request URI matched "index" at REQUEST_URI\. No Hash parameter .*\[id "500407"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=125crypt=ef7eb63002432f63af8e4d38f126db8528c297d7",
	),
},
{
	type => "misc",
	comment => "validateHash - hash without a query string separator is rejected",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500408"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html5crypt=b242d28fd0b4f0d4e659ea84c3b2f22376c7b1a8",
	),
},
{
	type => "misc",
	comment => "validateHash - hash after the wrong separator is rejected",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500409"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=12?crypt=ef7eb63002432f63af8e4d38f126db8528c297d7",
	),
},
{
	type => "misc",
	comment => "validateHash - hash parameter name without '=' is rejected",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500410"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=12&cryptXef7eb63002432f63af8e4d38f126db8528c297d7",
	),
},
{
	type => "misc",
	comment => "validateHash - percent-encoded separator is rejected",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500411"
	),
	match_log => {
		error => [ qr/Request URI matched "index" at REQUEST_URI\. No Hash parameter .*\[id "500411"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=12%26crypt=ef7eb63002432f63af8e4d38f126db8528c297d7",
	),
},
{
	type => "misc",
	comment => "validateHash - empty hash value is rejected",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500412"
	),
	match_log => {
		error => [ qr/Hash parameter hash value = \[\] is not valid .*\[id "500412"\]/, 1 ],
		-error => [ qr/ef7eb63002432f63af8e4d38f126db8528c297d7/m, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=12&crypt=",
	),
},
{
	type => "misc",
	comment => "validateHash - hash with only its first character changed is rejected",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500413"
	),
	match_log => {
		error => [ qr/Hash parameter hash value = \[ff7eb63002432f63af8e4d38f126db8528c297d7\] is not valid .*\[id "500413"\]/, 1 ],
		-error => [ qr/ef7eb63002432f63af8e4d38f126db8528c297d7/m, 1 ],
		debug => [ qr/Requested URI hash value \[ef7eb63002432f63af8e4d38f126db8528c297d7\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=12&crypt=ff7eb63002432f63af8e4d38f126db8528c297d7",
	),
},
{
	type => "misc",
	comment => "validateHash - hash with only its last character changed is rejected",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500414"
	),
	match_log => {
		error => [ qr/Hash parameter hash value = \[ef7eb63002432f63af8e4d38f126db8528c297d8\] is not valid .*\[id "500414"\]/, 1 ],
		-error => [ qr/ef7eb63002432f63af8e4d38f126db8528c297d7/m, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=12&crypt=ef7eb63002432f63af8e4d38f126db8528c297d8",
	),
},
{
	type => "misc",
	comment => "validateHash - hash without its last character is rejected",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500415"
	),
	match_log => {
		error => [ qr/Hash parameter hash value = \[ef7eb63002432f63af8e4d38f126db8528c297d\] is not valid .*\[id "500415"\]/, 1 ],
		-error => [ qr/ef7eb63002432f63af8e4d38f126db8528c297d7/m, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=12&crypt=ef7eb63002432f63af8e4d38f126db8528c297d",
	),
},

# A NUL byte would hide what follows it from the comparison.

{
	type => "misc",
	comment => "validateHash - NUL byte after the hash in a decoded argument is rejected",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule ARGS:next "\@validateHash index" "phase:1,deny,status:403,id:500416"
	),
	match_log => {
		error => [ qr/Request URI matched "index" at ARGS:next\. NUL byte in value .*\[id "500416"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?next=%2Findex.html%3Fid%3D12%26crypt%3Def7eb63002432f63af8e4d38f126db8528c297d7%00%26id%3D125",
	),
},
{
	type => "misc",
	comment => "validateHash - NUL byte after the hash with a decoding transformation is rejected",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500417,t:urlDecodeUni"
	),
	match_log => {
		error => [ qr/Request URI matched "index" at REQUEST_URI\. NUL byte in value .*\[id "500417"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=12&crypt=ef7eb63002432f63af8e4d38f126db8528c297d7%00&id=125",
	),
},
{
	type => "misc",
	comment => "validateHash - NUL byte after the hash, long pattern",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule ARGS:next "\@validateHash index|xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx" "phase:1,deny,status:403,id:500418"
	),
	match_log => {
		error => [ qr/Request URI matched "index\|x{246} \.\.\." at ARGS:next\. NUL byte in value .*\[id "500418"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?next=%2Findex.html%3Fid%3D12%26crypt%3Def7eb63002432f63af8e4d38f126db8528c297d7%00%26id%3D125",
	),
},
{
	type => "misc",
	comment => "validateHash - NUL byte after the hash, negated rule does not match",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule ARGS:next "!\@validateHash index" "phase:1,deny,status:418,id:500419"
	),
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?next=%2Findex.html%3Fid%3D12%26crypt%3Def7eb63002432f63af8e4d38f126db8528c297d7%00%26id%3D125",
	),
},
{
	type => "misc",
	comment => "validateHash - value shortened in place by a transformation is accepted",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500420,t:urlDecodeUni,t:removeWhitespace"
	),
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=12&crypt=ef7eb63002432f63af8e4d38f126db8528c297d7%20",
	),
},
{
	type => "misc",
	comment => "validateHash - decoded argument holding a signed link is accepted",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule ARGS:next "\@validateHash index" "phase:1,deny,status:403,id:500421"
	),
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?next=%2Findex.html%3Fid%3D12%26crypt%3Def7eb63002432f63af8e4d38f126db8528c297d7",
	),
},

# Values the client controls from the first byte on.

{
	type => "misc",
	comment => "validateHash - request target begins with the parameter name",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI_RAW "\@validateHash index" "phase:1,deny,status:403,id:500422"
	),
	match_log => {
		error => [ qr/Request URI matched "index" at REQUEST_URI_RAW\. No Hash parameter .*\[id "500422"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(qq(
		GET crypt://$ENV{SERVER_NAME}/index.html HTTP/1.1
		Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
		Connection: close

	)),
},
{
	type => "misc",
	comment => "validateHash - argument begins with the parameter name",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule ARGS:next "\@validateHash php" "phase:1,deny,status:403,id:500423"
	),
	match_log => {
		error => [ qr/Request URI matched "php" at ARGS:next\. No Hash parameter .*\[id "500423"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?next=crypt.php",
	),
},
{
	type => "misc",
	comment => "validateHash - value is only the hash parameter",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule ARGS:next "\@validateHash crypt" "phase:1,deny,status:403,id:500424"
	),
	match_log => {
		error => [ qr/Request URI matched "crypt" at ARGS:next\. Hash parameter hash value = \[x\] .*\[id "500424"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?next=%3Fcrypt%3Dx",
	),
},

# A link that cannot be signed has no valid hash (the first case is a
# control: a wrong hash on a link that can be signed).

{
	type => "misc",
	comment => "validateHash - wrong hash on an absolute URI with a path",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI_RAW "\@validateHash index" "phase:1,deny,status:403,id:500425"
	),
	match_log => {
		error => [ qr/Request URI matched "index" at REQUEST_URI_RAW\. Hash parameter hash value = \[x\] is not valid .*\[id "500425"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(qq(
		GET http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/?index&crypt=x HTTP/1.1
		Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
		Connection: close

	)),
},
{
	type => "misc",
	comment => "validateHash - absolute http URI without a path",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_URI_RAW "\@validateHash index" "phase:1,deny,status:403,id:500426"
	),
	match_log => {
		error => [ qr/Request URI matched "index" at REQUEST_URI_RAW\. Hash parameter hash value = \[x\] is not valid .*\[id "500426"\]/, 1 ],
		debug => [ qr/Requested URI hash value \[\(none\)\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(qq(
		GET http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}?index&crypt=x HTTP/1.1
		Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
		Connection: close

	)),
},
{
	type => "misc",
	comment => "validateHash - absolute http URI without a path, long pattern",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI_RAW "\@validateHash index|xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx" "phase:1,deny,status:403,id:500427"
	),
	match_log => {
		error => [ qr/Request URI matched "index\|x{246} \.\.\." at REQUEST_URI_RAW\. Hash parameter hash value = \[x\] is not valid .*\[id "500427"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(qq(
		GET http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}?index&crypt=x HTTP/1.1
		Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
		Connection: close

	)),
},

# Request data is escaped in the logs, and the hash value is cut in the alert.

{
	type => "misc",
	comment => "validateHash - line feed in the hash value is escaped in the alert",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecAuditEngine On
		SecAuditLog $ENV{AUDIT_LOG}
		SecAuditLogParts AHZ
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500428,t:urlDecodeUni"
	),
	match_log => {
		audit => [ qr/hash value = \[x\\nMessage: \[id \\"1\\"\]\] is not valid .*\[id "500428"\]/, 1 ],
		-audit => [ qr/^Message: \[id "1"\]/m, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=1&crypt=x%0aMessage:%20%5Bid%20%221%22%5D",
	),
},
{
	type => "misc",
	comment => "validateHash - long hash value does not remove the rule metadata from the alert",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecAuditEngine On
		SecAuditLog $ENV{AUDIT_LOG}
		SecAuditLogParts AHZ
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500429"
	),
	match_log => {
		audit => [ qr/hash value = \[A{252} \.\.\.\] is not valid .*\[id "500429"\]/, 1 ],
		error => [ qr/hash value = \[A{252} \.\.\.\] .*\[id "500429"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=1&crypt=" . ("A" x 1100),
	),
},
{
	type => "misc",
	comment => "validateHash - hash value of 252 bytes is not cut",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500430"
	),
	match_log => {
		error => [ qr/hash value = \[A{252}\] is not valid .*\[id "500430"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=1&crypt=" . ("A" x 252),
	),
},
{
	type => "misc",
	comment => "validateHash - hash value of 253 bytes is cut",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500431"
	),
	match_log => {
		error => [ qr/hash value = \[A{252} \.\.\.\] is not valid .*\[id "500431"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=1&crypt=" . ("A" x 253),
	),
},
{
	type => "misc",
	comment => "validateHash - line feed in the URI is escaped in the debug log",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500432,t:urlDecodeUni"
	),
	match_log => {
		debug => [ qr/Validating URI \/index\.html\?id=x\\nForged size 23\n/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=x%0aForged&crypt=x",
	),
},
{
	type => "misc",
	comment => "validateHash - line feed in a URI without a hash is escaped in the debug log",
	conf => qq(
		SecRuleEngine On
		SecHashEngine On
		SecHashKey "thisismykey" KeyOnly
		SecHashParam crypt
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_URI "\@validateHash index" "phase:1,deny,status:403,id:500433,t:urlDecodeUni"
	),
	match_log => {
		debug => [ qr/Request URI without hash parameter \[\/index\.html\?id=x\\nForged\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?id=x%0aForged",
	),
},
