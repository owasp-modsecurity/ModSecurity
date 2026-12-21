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
	# with the original status and its own error page; the status in
	# its "Additionally, a ... error" sentence depends on the httpd
	# version (2.4.72: 403, 2.4.52 and 2.4.67: 404)
	match_response => {
		status => qr/^404$/,
		content => qr/error was encountered while trying to use an ErrorDocument/,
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
		debug => [ qr/Not adding output filter to internal redirect, output filter already started or transaction intercepted/, 1 ],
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

# Phases 3 and 4 see the request the client sent, as phases 1 and 2 do
{
	type => "misc",
	comment => "internal redirect: RewriteRule, phase 4 sees the client's REQUEST_FILENAME",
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
		SecRule REQUEST_FILENAME "\@streq /pretty-url" "phase:2,pass,log,id:500970,msg:'phase 2 filename'"
		SecRule REQUEST_FILENAME "\@streq /pretty-url" "phase:4,chain,deny,status:403,log,id:500971"
			SecRule RESPONSE_BODY "\@contains TEST"
	),
	match_log => {
		error => [ qr/id "500970".*Access denied with code 403 \(phase 4\).*id "500971"/s, 1 ],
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
	comment => "internal redirect: RewriteRule, phase 3 sees the client's REQUEST_URI",
	conf => qq(
		<IfModule !mod_rewrite.c>
			LoadModule rewrite_module $ENV{MODULES_DIR}/mod_rewrite.so
		</IfModule>
		<Directory "$ENV{HTDOCS}">
			RewriteEngine On
			RewriteRule ^pretty-url\$ /test.txt [L]
		</Directory>
		SecRuleEngine On
		SecRule REQUEST_URI "\@streq /pretty-url?a=1" "phase:3,deny,status:403,log,id:500972"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 3\).*id "500972"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
		-content => qr/TEST/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/pretty-url?a=1",
	),
},
{
	type => "misc",
	comment => "internal redirect: local ErrorDocument, phase 4 sees the client's REQUEST_URI",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		ErrorDocument 404 /test.txt
		SecRule REQUEST_URI "\@streq /no/such/page" "phase:4,chain,deny,status:403,log,id:500973"
			SecRule RESPONSE_BODY "\@contains TEST"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 4\).*id "500973"/, 1 ],
	},
	match_response => {
		status => qr/^404$/,
		content => qr/error was encountered while trying to use an ErrorDocument/,
		-content => qr/TEST/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/no/such/page",
	),
},

# A request refused by ModSecurity without an interception (request body
# over the limit): the error page goes through phases 3 and 4, with or
# without a local ErrorDocument
{
	type => "misc",
	comment => "internal redirect: SecRequestBodyLimit refusal, local ErrorDocument 413",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyLimit 1000
		SecRequestBodyLimitAction Reject
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		ErrorDocument 413 /test.txt
		SecRule REQUEST_URI "\@streq /test2.txt" "phase:4,chain,deny,status:403,log,id:500974"
			SecRule RESPONSE_BODY "\@contains TEST"
	),
	match_log => {
		error => [ qr/Request body \(Content-Length\) is larger than the configured limit.*Access denied with code 403 \(phase 4\).*id "500974"/s, 1 ],
	},
	match_response => {
		status => qr/^413$/,
		content => qr/error was encountered while trying to use an ErrorDocument/,
		-content => qr/TEST/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test2.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"a=" . ("x" x 2000),
	),
},
{
	type => "misc",
	comment => "SecRequestBodyLimit refusal, httpd's own 413 page (no ErrorDocument)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyLimit 1000
		SecRequestBodyLimitAction Reject
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecRule RESPONSE_BODY "\@contains Request Entity Too Large" "phase:4,pass,log,id:500975"
	),
	match_log => {
		error => [ qr/Request body \(Content-Length\) is larger than the configured limit.*id "500975"/s, 1 ],
	},
	match_response => {
		status => qr/^413$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test2.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"a=" . ("x" x 2000),
	),
},

# Two internal redirects: a RewriteRule to a missing file, then the local
# ErrorDocument 404. The response phases run once, on the last request,
# and see the client's request.
{
	type => "misc",
	comment => "internal redirect: RewriteRule then local ErrorDocument 404",
	conf => qq(
		<IfModule !mod_rewrite.c>
			LoadModule rewrite_module $ENV{MODULES_DIR}/mod_rewrite.so
		</IfModule>
		<Directory "$ENV{HTDOCS}">
			RewriteEngine On
			RewriteRule ^chained\$ /no/such/file [L]
		</Directory>
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
		ErrorDocument 404 /test.txt
		SecRule REQUEST_URI "\@streq /chained" "phase:4,chain,pass,log,id:500976,msg:'phase 4 on the client request'"
			SecRule RESPONSE_BODY "\@contains TEST"
	),
	match_log => {
		error => [ qr/id "500976"/, 1 ],
		-error => [ qr/Output filtering complete yet filter was invoked/, 1 ],
		debug => [ qr/Starting phase RESPONSE_HEADERS\..*Starting phase RESPONSE_BODY\./s, 1 ],
		-debug => [ qr/Starting phase RESPONSE_BODY\..*Starting phase RESPONSE_BODY\./s, 1 ],
	},
	match_response => {
		status => qr/^404$/,
		content => qr/^TEST$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/chained",
	),
},

# Debug log labels of the internal redirect
{
	type => "misc",
	comment => "internal redirect: input filter debug label",
	conf => qq(
		<IfModule !mod_rewrite.c>
			LoadModule rewrite_module $ENV{MODULES_DIR}/mod_rewrite.so
		</IfModule>
		<Directory "$ENV{HTDOCS}">
			RewriteEngine On
			RewriteRule ^pretty-url\$ /test.txt [L]
		</Directory>
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
	),
	match_log => {
		debug => [ qr/Adding input forwarding filter for internal redirect /, 1 ],
		-debug => [ qr/Adding input forwarding filter for subrequest /, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/pretty-url",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"a=b",
	),
},
{
	type => "misc",
	comment => "internal redirect: RewriteRule, phase 3 response variables describe the response sent",
	conf => qq(
		<IfModule !mod_rewrite.c>
			LoadModule rewrite_module $ENV{MODULES_DIR}/mod_rewrite.so
		</IfModule>
		<Directory "$ENV{HTDOCS}">
			RewriteEngine On
			RewriteRule ^pretty-url\$ /test.txt [L]
			<Files "test.txt">
				ForceType text/plain
			</Files>
		</Directory>
		SecRuleEngine On
		SecRule RESPONSE_CONTENT_TYPE "\@beginsWith text/plain" "phase:3,deny,status:403,log,id:500977,chain"
			SecRule RESPONSE_CONTENT_LENGTH "\@eq 5"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 3\).*id "500977"/, 1 ],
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
	comment => "internal redirect: RewriteRule, setenv in phase 3 reaches phase 5",
	conf => qq(
		<IfModule !mod_rewrite.c>
			LoadModule rewrite_module $ENV{MODULES_DIR}/mod_rewrite.so
		</IfModule>
		<Directory "$ENV{HTDOCS}">
			RewriteEngine On
			RewriteRule ^pretty-url\$ /test.txt [L]
		</Directory>
		SecRuleEngine On
		SecRule REQUEST_URI "\@streq /pretty-url" "phase:3,pass,nolog,id:500978,setenv:modsec_redirect_test=1"
		SecRule ENV:modsec_redirect_test "\@streq 1" "phase:5,pass,log,id:500979"
	),
	match_log => {
		error => [ qr/id "500979"/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/TEST/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/pretty-url",
	),
},
{
	type => "misc",
	comment => "internal redirect: ErrorDocument that fails itself, phase 3 sees the page sent",
	conf => qq(
		ErrorDocument 404 /no/such/errordocument.html
		SecRuleEngine On
		SecRule RESPONSE_CONTENT_TYPE "\@contains charset" "phase:3,pass,log,id:500980"
	),
	match_log => {
		error => [ qr/id "500980"/, 1 ],
	},
	match_response => {
		status => qr/^404$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/no/such/page",
	),
},
