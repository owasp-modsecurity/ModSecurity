### Tests all of the actions in each phase

# Pass
{
	type => "action",
	comment => "pass in phase:1",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecAction "phase:1,pass,id:500033"
		SecAction "phase:1,deny,id:500034"
	),
	match_log => {
		error => [ qr/ModSecurity: Warning. Unconditional match in SecAction/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "action",
	comment => "pass in phase:2",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecAction "phase:2,pass,id:500035"
		SecAction "phase:2,deny,id:500036"
	),
	match_log => {
		error => [ qr/ModSecurity: Warning. Unconditional match in SecAction/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "action",
	comment => "pass in phase:3",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
		SecAction "phase:3,pass,id:500037"
		SecAction "phase:3,deny,id:500038"
	),
	match_log => {
		error => [ qr/ModSecurity: Warning. Unconditional match in SecAction/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "action",
	comment => "pass in phase:4",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
		SecAction "phase:4,pass,id:500039"
		SecAction "phase:4,deny,id:500040"
	),
	match_log => {
		error => [ qr/ModSecurity: Warning. Unconditional match in SecAction/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},

# Allow
{
	type => "action",
	comment => "allow in phase:1",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecAction "phase:1,allow,id:500041"
		SecAction "phase:1,deny,id:500042"
	),
	match_log => {
		error => [ qr/ModSecurity: Access allowed \(phase 1\). Unconditional match in SecAction/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "action",
	comment => "allow in phase:2",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecAction "phase:2,allow,id:500043"
		SecAction "phase:2,deny,id:500044"
	),
	match_log => {
		error => [ qr/ModSecurity: Access allowed \(phase 2\). Unconditional match in SecAction/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "action",
	comment => "allow in phase:3",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
		SecAction "phase:3,allow,id:500045"
		SecAction "phase:3,deny,id:500046"
	),
	match_log => {
		error => [ qr/ModSecurity: Access allowed \(phase 3\). Unconditional match in SecAction/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "action",
	comment => "allow in phase:4",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
		SecAction "phase:4,allow,id:500047"
		SecAction "phase:4,deny,id:500048"
	),
	match_log => {
		error => [ qr/ModSecurity: Access allowed \(phase 4\). Unconditional match in SecAction/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},

# Deny
{
	type => "action",
	comment => "deny in phase:1",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecAction "phase:1,deny,id:500049"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\). Unconditional match in SecAction./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "action",
	comment => "deny in phase:2",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecAction "phase:2,deny,id:500050"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\). Unconditional match in SecAction./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "action",
	comment => "deny in phase:3",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
		SecAction "phase:3,deny,id:500051"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 3\). Unconditional match in SecAction./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "action",
	comment => "deny in phase:4",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
		SecAction "phase:4,deny,id:500052"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 4\). Unconditional match in SecAction./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},

# Drop
{
	type => "action",
	comment => "drop in phase:1",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecAction "phase:1,drop,id:500053"
	),
	match_log => {
		error => [ qr/Access denied with connection close \(phase 1\). Unconditional match in SecAction./, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "action",
	comment => "drop in phase:2",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecAction "phase:2,drop,id:500054"
	),
	match_log => {
		error => [ qr/Access denied with connection close \(phase 2\). Unconditional match in SecAction./, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "action",
	comment => "drop in phase:3",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
		SecAction "phase:3,drop,id:500055"
	),
	match_log => {
		error => [ qr/Access denied with connection close \(phase 3\). Unconditional match in SecAction./, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "action",
	comment => "drop in phase:4",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
		SecAction "phase:4,drop,id:500056"
	),
	match_log => {
		error => [ qr/Access denied with connection close \(phase 4\). Unconditional match in SecAction./, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},

# Redirect
{
	type => "action",
	comment => "redirect in phase:1 (get)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecRule REQUEST_URI "\@streq /test2.txt" "phase:1,redirect:'http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt',id:500001"
	),
	match_log => {
		error => [ qr/ModSecurity: Access denied with redirection to .* using status 302 \(phase 1\)/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/^TEST$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test2.txt",
	),
},
{
	type => "action",
	comment => "redirect in phase:2 (get)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecRule REQUEST_URI "\@streq /test2.txt" "phase:2,redirect:'http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt',id:500002"
	),
	match_log => {
		error => [ qr/ModSecurity: Access denied with redirection to .* using status 302 \(phase 2\)/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/^TEST$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test2.txt",
	),
},
{
	type => "action",
	comment => "redirect in phase:3 (get)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
		SecRule REQUEST_URI "\@streq /test2.txt" "phase:3,redirect:'http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt',id:500003"
	),
	match_log => {
		error => [ qr/ModSecurity: Access denied with redirection to .* using status 302 \(phase 3\)/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/^TEST$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test2.txt",
	),
},
{
	type => "action",
	comment => "redirect in phase:4 (get)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
		SecRule REQUEST_URI "\@streq /test2.txt" "phase:4,redirect:'http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt',id:500004"
	),
	match_log => {
		error => [ qr/ModSecurity: Access denied with redirection to .* using status 302 \(phase 4\)/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/^TEST$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test2.txt",
	),
},

# Redirect: the target is macro-expanded once, when the rule matches. A
# "%{...}" that the request put into it is data and must come back as sent.
# Raw requests, because HTTP::Request would escape the braces. HTDOCS is
# exported by run-regression-tests.pl, so it is in the environment of httpd.
{
	type => "action",
	comment => "redirect with request data in the target (control)",
	conf => qq(
		SecRuleEngine On
		SecAction "phase:1,pass,nolog,setvar:tx.secret=s3cr3t,id:500260"
		SecRule REQUEST_FILENAME "\@streq /test.txt" "phase:1,redirect:'http://www.example.com/login?return=%{REQUEST_URI}',id:500261"
	),
	match_response => {
		status => qr/^302$/,
		raw => qr/^Location: http:\/\/www\.example\.com\/login\?return=\/test\.txt\?x=plain\r?$/m,
	},
	request => normalize_raw_request_data(
		q(
			GET /test.txt?x=plain HTTP/1.1
			Host: localhost
			Connection: close

		),
	),
},
{
	type => "action",
	comment => "redirect with request data in the target (TX and ENV macros in REQUEST_URI are not expanded)",
	conf => qq(
		SecRuleEngine On
		SecAction "phase:1,pass,nolog,setvar:tx.secret=s3cr3t,id:500262"
		SecRule REQUEST_FILENAME "\@streq /test.txt" "phase:1,redirect:'http://www.example.com/login?return=%{REQUEST_URI}',id:500263"
	),
	match_log => {
		error => [ qr/ModSecurity: Access denied with redirection to http:\/\/www\.example\.com\/login\?return=\/test\.txt\?x=%\{TX\.secret\}&y=%\{ENV\.HTDOCS\} using status 302 \(phase 1\)/, 1 ],
		-error => [ qr/s3cr3t/, 1 ],
	},
	match_response => {
		status => qr/^302$/,
		raw => qr/^Location: http:\/\/www\.example\.com\/login\?return=\/test\.txt\?x=%\{TX\.secret\}&y=%\{ENV\.HTDOCS\}\r?$/m,
	},
	request => normalize_raw_request_data(
		q(
			GET /test.txt?x=%{TX.secret}&y=%{ENV.HTDOCS} HTTP/1.1
			Host: localhost
			Connection: close

		),
	),
},
{
	type => "action",
	comment => "redirect with request data in the target (RULE macro in REQUEST_URI is not expanded, no crash)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_FILENAME "\@streq /test.txt" "phase:1,redirect:'http://www.example.com/login?return=%{REQUEST_URI}',id:500264"
	),
	match_response => {
		status => qr/^302$/,
		raw => qr/^Location: http:\/\/www\.example\.com\/login\?return=\/test\.txt\?x=%\{RULE\.id\}\r?$/m,
	},
	request => normalize_raw_request_data(
		q(
			GET /test.txt?x=%{RULE.id} HTTP/1.1
			Host: localhost
			Connection: close

		),
	),
},
{
	type => "action",
	comment => "redirect with request data in the target (URL-encoded macro in ARGS, phase 2)",
	conf => qq(
		SecRuleEngine On
		SecAction "phase:1,pass,nolog,setvar:tx.secret=s3cr3t,id:500265"
		SecRule REQUEST_FILENAME "\@streq /test.txt" "phase:2,redirect:'http://www.example.com/login?from=%{ARGS.a}',id:500266"
	),
	match_log => {
		error => [ qr/ModSecurity: Access denied with redirection to http:\/\/www\.example\.com\/login\?from=%\{TX\.secret\} using status 302 \(phase 2\)/, 1 ],
		-error => [ qr/s3cr3t/, 1 ],
	},
	match_response => {
		status => qr/^302$/,
		raw => qr/^Location: http:\/\/www\.example\.com\/login\?from=%\{TX\.secret\}\r?$/m,
	},
	request => normalize_raw_request_data(
		q(
			GET /test.txt?a=%25%7BTX.secret%7D HTTP/1.1
			Host: localhost
			Connection: close

		),
	),
},
{
	type => "action",
	comment => "redirect with request data in the target (macro in a request header)",
	conf => qq(
		SecRuleEngine On
		SecAction "phase:1,pass,nolog,setvar:tx.secret=s3cr3t,id:500267"
		SecRule REQUEST_FILENAME "\@streq /test.txt" "phase:1,redirect:'http://www.example.com/login?back=%{REQUEST_HEADERS.Referer}',id:500268"
	),
	match_response => {
		status => qr/^302$/,
		raw => qr/^Location: http:\/\/www\.example\.com\/login\?back=%\{TX\.secret\}\r?$/m,
	},
	request => normalize_raw_request_data(
		q(
			GET /test.txt HTTP/1.1
			Host: localhost
			Referer: %{TX.secret}
			Connection: close

		),
	),
},
{
	type => "action",
	comment => "redirect with request data in the target (XML macro after an XML body was parsed, no crash)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^text/xml\$" "phase:1,pass,nolog,ctl:requestBodyProcessor=XML,id:500269"
		SecRule REQUEST_FILENAME "\@streq /test.txt" "phase:2,redirect:'http://www.example.com/login?back=%{REQUEST_HEADERS.Referer}',id:500270"
	),
	match_response => {
		status => qr/^302$/,
		raw => qr/^Location: http:\/\/www\.example\.com\/login\?back=%\{XML\.\/x\}\r?$/m,
	},
	request => normalize_raw_request_data(
		q(
			POST /test.txt HTTP/1.1
			Host: localhost
			Referer: %{XML./x}
			Content-Type: text/xml
			Content-Length: 8
			Connection: close

			<x>1</x>
		),
	),
},
{
	type => "action",
	comment => "redirect with macros written by the rule author (expanded once)",
	conf => qq(
		SecRuleEngine On
		SecAction "phase:1,pass,nolog,setvar:tx.secret=s3cr3t,id:500271"
		SecRule REQUEST_FILENAME "\@streq /test.txt" "phase:1,redirect:'http://www.example.com/login?rule=%{RULE.id}&s=%{TX.secret}&f=%{REQUEST_FILENAME}',id:500272"
	),
	match_response => {
		status => qr/^302$/,
		raw => qr/^Location: http:\/\/www\.example\.com\/login\?rule=500272&s=s3cr3t&f=\/test\.txt\r?$/m,
	},
	request => normalize_raw_request_data(
		q(
			GET /test.txt HTTP/1.1
			Host: localhost
			Connection: close

		),
	),
},
{
	type => "action",
	comment => "redirect with macros written by the rule author (chain starter, RULE.id is the starter's id)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_FILENAME "\@streq /test.txt" "phase:1,chain,redirect:'http://www.example.com/login?f=%{REQUEST_FILENAME}&a=%{ARGS.a}&r=%{RULE.id}',id:500273"
			SecRule ARGS:a "\@streq one"
	),
	match_response => {
		status => qr/^302$/,
		raw => qr/^Location: http:\/\/www\.example\.com\/login\?f=\/test\.txt&a=one&r=500273\r?$/m,
	},
	request => normalize_raw_request_data(
		q(
			GET /test.txt?a=one HTTP/1.1
			Host: localhost
			Connection: close

		),
	),
},
{
	type => "action",
	comment => "redirect with macros written by the rule author (SecDefaultAction with block)",
	conf => qq(
		SecRuleEngine On
		SecDefaultAction "phase:1,log,redirect:'http://www.example.com/login?f=%{REQUEST_FILENAME}'"
		SecRule REQUEST_FILENAME "\@streq /test.txt" "phase:1,block,id:500274"
	),
	match_response => {
		status => qr/^302$/,
		raw => qr/^Location: http:\/\/www\.example\.com\/login\?f=\/test\.txt\r?$/m,
	},
	request => normalize_raw_request_data(
		q(
			GET /test.txt HTTP/1.1
			Host: localhost
			Connection: close

		),
	),
},
{
	type => "action",
	comment => "redirect set by SecRuleUpdateActionById (request data in the target is not expanded)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_FILENAME "\@streq /test.txt" "phase:1,deny,status:403,setvar:tx.x=s3cr3t,id:500275"
		SecRuleUpdateActionById 500275 "redirect:'http://www.example.com/login?r=%{RULE.id}&from=%{ARGS.a}'"
	),
	match_log => {
		error => [ qr/ModSecurity: Access denied with redirection to http:\/\/www\.example\.com\/login\?r=500275&from=%\{TX\.x\} using status 302 \(phase 1\)/, 1 ],
		-error => [ qr/s3cr3t/, 1 ],
	},
	match_response => {
		status => qr/^302$/,
		raw => qr/^Location: http:\/\/www\.example\.com\/login\?r=500275&from=%\{TX\.x\}\r?$/m,
	},
	request => normalize_raw_request_data(
		q(
			GET /test.txt?a=%25%7BTX.x%7D HTTP/1.1
			Host: localhost
			Connection: close

		),
	),
},
{
	type => "action",
	comment => "redirect in phase:3 (macros in the target, request data in it is not expanded)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_FILENAME "\@streq /test.txt" "phase:3,redirect:'http://www.example.com/login?r=%{RULE.id}&from=%{ARGS.a}',setvar:tx.x=s3cr3t,id:500276"
	),
	match_log => {
		error => [ qr/ModSecurity: Access denied with redirection to http:\/\/www\.example\.com\/login\?r=500276&from=%\{TX\.x\} using status 302 \(phase 3\)/, 1 ],
		-error => [ qr/s3cr3t/, 1 ],
	},
	match_response => {
		status => qr/^302$/,
		raw => qr/^Location: http:\/\/www\.example\.com\/login\?r=500276&from=%\{TX\.x\}\r?$/m,
	},
	request => normalize_raw_request_data(
		q(
			GET /test.txt?a=%25%7BTX.x%7D HTTP/1.1
			Host: localhost
			Connection: close

		),
	),
},
{
	type => "action",
	comment => "redirect in phase:4 (macros in the target, request data in it is not expanded)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain
		SecRule REQUEST_FILENAME "\@streq /test.txt" "phase:4,redirect:'http://www.example.com/login?r=%{RULE.id}&from=%{ARGS.a}',setvar:tx.x=s3cr3t,id:500277"
	),
	match_log => {
		error => [ qr/ModSecurity: Access denied with redirection to http:\/\/www\.example\.com\/login\?r=500277&from=%\{TX\.x\} using status 302 \(phase 4\)/, 1 ],
		-error => [ qr/s3cr3t/, 1 ],
	},
	match_response => {
		status => qr/^302$/,
		raw => qr/^Location: http:\/\/www\.example\.com\/login\?r=500277&from=%\{TX\.x\}\r?$/m,
	},
	request => normalize_raw_request_data(
		q(
			GET /test.txt?a=%25%7BTX.x%7D HTTP/1.1
			Host: localhost
			Connection: close

		),
	),
},

# Proxy
{
	type => "action",
	comment => "proxy in phase:1 (get)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecRule REQUEST_URI "\@streq /test2.txt" "phase:1,proxy:'http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt',id:500005"
	),
	match_log => {
		error => {
			apache => [qr/ModSecurity: Access denied using proxy to \(phase 1\)/, 1],
		},
	},
	match_response => {
		status => {
			apache => qr/^200$/,
		},
		content => {
			apache => qr/^TEST$/,
		},
	},

	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test2.txt",
	),
},
{
	type => "action",
	comment => "nocanon proxy in phase:1 (get)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecRule REQUEST_URI "\@streq /test2.txt" "phase:1,proxy:'[nocanon]http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt',id:500005"
	),
	match_log => {
		error => {
			apache => [qr/ModSecurity: Access denied using proxy to \(phase 1\)/, 1],
		},
	},
	match_response => {
		status => {
			apache => qr/^200$/,
		},
		content => {
			apache => qr/^TEST$/,
		},
	},

	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test2.txt",
	),
},
{
	type => "action",
	comment => "proxy in phase:2 (get)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecRule REQUEST_URI "\@streq /test2.txt" "phase:2,proxy:'http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt',id:500006"
	),
	match_log => {
		error => {
			apache => [qr/ModSecurity: Access denied using proxy to \(phase 2\)/, 1],
		},
	},
	match_response => {
		status => {
			apache => qr/^200$/,
		},
		content => {
			apache => qr/^TEST$/,
		},
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test2.txt",
	),
},
{
	type => "action",
	comment => "proxy in phase:3 (get)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
		SecRule REQUEST_URI "\@streq /test2.txt" "phase:3,proxy:'http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt',id:500007"
	),
	match_log => {
		error => {
			apache => [qr/ModSecurity: Access denied with code 500 \(phase 3\) \(Configuration Error: Proxy action requested but it does not work in output phases\)./, 1],
		}
	},
	match_response => {
		status => {
			apache => qr/^500$/,
		},
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test2.txt",
	),
},
{
	type => "action",
	comment => "proxy in phase:4 (get)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 4
		SecRule REQUEST_URI "\@streq /test2.txt" "phase:4,proxy:'http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt',id:500008"
	),
	match_log => {
		error => {
			apache => [qr/ModSecurity: Access denied with code 500 \(phase 4\) \(Configuration Error: Proxy action requested but it does not work in output phases\)./, 1],
		}
	},
	match_response => {
		status => {
			apache => qr/^500$/,
		},
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test2.txt",
	),
},
