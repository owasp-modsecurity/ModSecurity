### Response phases for responses produced through an internal redirect

# Control: the page requested directly is inspected in phase 4
{
	type => "misc",
	comment => "internal redirect: control, page requested directly",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		SecRule RESPONSE_BODY "\@contains TEST" "phase:4,deny,status:403,log,id:500960"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 4\)/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
		-content => qr/TEST/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},

# A per-directory RewriteRule ends in an internal redirect
{
	type => "misc",
	comment => "internal redirect: per-directory RewriteRule, phase 4",
	conf => qq(
		<IfModule !mod_rewrite.c>
			LoadModule rewrite_module $ENV{MODULES_DIR}/mod_rewrite.so
		</IfModule>
		<Directory "$ENV{HTDOCS}">
			RewriteEngine On
			RewriteRule ^pretty-url\$ /test.txt [L]
		</Directory>
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		SecRule RESPONSE_BODY "\@contains TEST" "phase:4,deny,status:403,log,id:500961"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 4\)/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
		-content => qr/TEST/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/pretty-url",
	),
},
{
	type => "misc",
	comment => "internal redirect: per-directory RewriteRule, phase 3",
	conf => qq(
		<IfModule !mod_rewrite.c>
			LoadModule rewrite_module $ENV{MODULES_DIR}/mod_rewrite.so
		</IfModule>
		<Directory "$ENV{HTDOCS}">
			RewriteEngine On
			RewriteRule ^pretty-url\$ /test.txt [L]
		</Directory>
		SecRuleEngine On
		SecRule RESPONSE_HEADERS:Last-Modified "." "phase:3,deny,status:403,log,id:500962"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 3\)/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
		-content => qr/TEST/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/pretty-url",
	),
},

# A local ErrorDocument is served through an internal redirect
{
	type => "misc",
	comment => "internal redirect: local ErrorDocument, phase 4",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		ErrorDocument 404 /test.txt
		SecRule RESPONSE_BODY "\@contains TEST" "phase:4,deny,status:403,log,id:500963"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 4\)/, 1 ],
	},
	# httpd answers an error raised while it serves an ErrorDocument
	# with the original status and its own error page
	match_response => {
		status => qr/^404$/,
		content => qr/Additionally, a 403 Forbidden/,
		-content => qr/TEST/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/no/such/page",
	),
},
{
	type => "misc",
	comment => "internal redirect: local ErrorDocument, no match, response unchanged",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
		ErrorDocument 404 /test.txt
		SecRule RESPONSE_BODY "\@contains attack" "phase:4,deny,status:403,log,id:500964"
	),
	match_log => {
		debug => [ qr/Starting phase RESPONSE_HEADERS\..*Starting phase RESPONSE_BODY\./s, 1 ],
		-error => [ qr/Access denied/, 1 ],
	},
	match_response => {
		status => qr/^404$/,
		content => qr/^TEST$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/no/such/page",
	),
},

# A phase 4 deny with a local ErrorDocument: the output filter, which has
# completed, is not added again to a request that serves the error
{
	type => "misc",
	comment => "internal redirect: local ErrorDocument after a phase 4 deny",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
		ErrorDocument 403 /test2.txt
		SecRule RESPONSE_BODY "\@rx ^TEST\\n" "phase:4,deny,status:403,log,id:500968"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 4\)/, 1 ],
		-error => [ qr/Output filtering complete yet filter was invoked/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
		content => qr/^TEST 2$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},

# Our own interception: the response phases do not run on the error page
{
	type => "misc",
	comment => "internal redirect: local ErrorDocument after a phase 2 deny",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
		ErrorDocument 403 /test.txt
		SecRule ARGS:a "\@streq attack" "phase:2,deny,status:403,log,id:500965"
		SecRule RESPONSE_BODY "\@contains TEST" "phase:4,deny,status:500,log,id:500966"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\)/, 1 ],
		-error => [ qr/id "500966"/, 1 ],
		-debug => [ qr/Starting phase RESPONSE_(HEADERS|BODY)\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
		content => qr/^TEST$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?a=attack",
	),
},

# The engine switched off for the transaction stays off
{
	type => "misc",
	comment => "internal redirect: local ErrorDocument, engine off",
	conf => qq(
		SecRuleEngine Off
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		ErrorDocument 404 /test.txt
		SecRule RESPONSE_BODY "\@contains TEST" "phase:4,deny,status:403,log,id:500967"
	),
	match_log => {
		-error => [ qr/id "500967"/, 1 ],
	},
	match_response => {
		status => qr/^404$/,
		content => qr/^TEST$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/no/such/page",
	),
},
