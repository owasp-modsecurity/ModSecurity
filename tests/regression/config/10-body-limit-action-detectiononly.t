### SecRequestBodyLimitAction / SecResponseBodyLimitAction with DetectionOnly
#
# DetectionOnly never interrupts, so a configured Reject behaves as
# ProcessPartial while the engine is in DetectionOnly. The configured action
# is kept, and holds again once the engine is On: in the same context, in a
# child context, or through ctl:ruleEngine=On.

{
	type => "config",
	comment => "DetectionOnly, Reject, then SecRuleEngine On: the request is rejected",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecRequestBodyAccess On
		SecRequestBodyLimitAction Reject
		SecRequestBodyLimit 64
		SecRequestBodyNoFilesLimit 1048576
		SecRuleEngine On
	),
	match_response => {
		status => qr/^413$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[ "Content-Type" => "application/x-www-form-urlencoded" ],
		"a=" . ("x" x 300),
	),
},
{
	type => "config",
	comment => "DetectionOnly and Reject: the request is not interrupted (unchanged)",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecRequestBodyAccess On
		SecRequestBodyLimitAction Reject
		SecRequestBodyLimit 64
		SecRequestBodyNoFilesLimit 1048576
	),
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[ "Content-Type" => "application/x-www-form-urlencoded" ],
		"a=" . ("x" x 300),
	),
},
{
	type => "config",
	comment => "DetectionOnly and Reject, SecRuleEngine On in a child context: the request is rejected",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecRequestBodyAccess On
		SecRequestBodyLimitAction Reject
		SecRequestBodyLimit 64
		SecRequestBodyNoFilesLimit 1048576
		<Location /test.txt>
			SecRuleEngine On
		</Location>
	),
	match_response => {
		status => qr/^413$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[ "Content-Type" => "application/x-www-form-urlencoded" ],
		"a=" . ("x" x 300),
	),
},
{
	type => "config",
	comment => "DetectionOnly and Reject, ctl:ruleEngine=On: the request is rejected",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecRequestBodyAccess On
		SecRequestBodyLimitAction Reject
		SecRequestBodyLimit 64
		SecRequestBodyNoFilesLimit 1048576
		SecAction "phase:1,id:500001,nolog,pass,ctl:ruleEngine=On"
	),
	match_response => {
		status => qr/^413$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[ "Content-Type" => "application/x-www-form-urlencoded" ],
		"a=" . ("x" x 300),
	),
},
{
	type => "config",
	comment => "On and Reject, ctl:ruleEngine=DetectionOnly: the request is not interrupted (unchanged)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyLimitAction Reject
		SecRequestBodyLimit 64
		SecRequestBodyNoFilesLimit 1048576
		SecAction "phase:1,id:500001,nolog,pass,ctl:ruleEngine=DetectionOnly"
	),
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[ "Content-Type" => "application/x-www-form-urlencoded" ],
		"a=" . ("x" x 300),
	),
},
{
	type => "config",
	comment => "DetectionOnly, SecResponseBodyLimitAction Reject, then SecRuleEngine On: the response is rejected",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		SecResponseBodyLimit 5
		SecResponseBodyLimitAction Reject
		SecRuleEngine On
	),
	match_response => {
		status => qr/^500$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/8k.txt",
	),
},
{
	type => "config",
	comment => "DetectionOnly and Reject, ctl:ruleEngine=On, chunked request: the request is rejected",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecRequestBodyAccess On
		SecRequestBodyLimitAction Reject
		SecRequestBodyLimit 64
		SecRequestBodyNoFilesLimit 1048576
		SecAction "phase:1,id:500001,nolog,pass,ctl:ruleEngine=On"
	),
	match_response => {
		status => qr/^413$/,
	},
	request => normalize_raw_request_data(
		qq(
		POST /test.txt HTTP/1.1
		Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
		Content-Type: application/x-www-form-urlencoded
		Transfer-Encoding: chunked
		Connection: close

		),
	) . sprintf("%x\r\n", 302) . "a=" . ("x" x 300) . "\r\n0\r\n\r\n",
},
{
	type => "config",
	comment => "On and Reject, ctl:ruleEngine=DetectionOnly, chunked request: the request is not interrupted (unchanged)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyLimitAction Reject
		SecRequestBodyLimit 64
		SecRequestBodyNoFilesLimit 1048576
		SecAction "phase:1,id:500001,nolog,pass,ctl:ruleEngine=DetectionOnly"
	),
	match_response => {
		status => qr/^200$/,
	},
	request => normalize_raw_request_data(
		qq(
		POST /test.txt HTTP/1.1
		Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
		Content-Type: application/x-www-form-urlencoded
		Transfer-Encoding: chunked
		Connection: close

		),
	) . sprintf("%x\r\n", 302) . "a=" . ("x" x 300) . "\r\n0\r\n\r\n",
},
{
	type => "config",
	comment => "DetectionOnly, SecResponseBodyLimitAction Reject, ctl:ruleEngine=On: the response is rejected",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		SecResponseBodyLimit 5
		SecResponseBodyLimitAction Reject
		SecAction "phase:1,id:500001,nolog,pass,ctl:ruleEngine=On"
	),
	match_response => {
		status => qr/^500$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/8k.txt",
	),
},
{
	type => "config",
	comment => "DetectionOnly, SecResponseBodyLimitAction Reject from a child context: the response is not interrupted",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		SecResponseBodyLimit 5
		<Location />
			SecResponseBodyLimitAction Reject
		</Location>
	),
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/8k.txt",
	),
},
{
	type => "config",
	comment => "DetectionOnly, SecResponseBodyLimitAction Reject, then SecRuleEngine On (no Content-Length): the response is rejected",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		SecResponseBodyLimit 5
		SecContentInjection On
		SecResponseBodyLimitAction Reject
		SecRuleEngine On
		EnableMMAP Off
		ProxyPass /pp2/ http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/pp/
		ProxyPass /pp/ http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/
		# as in 10-response-directives.t: only /pp2/ inspects the response
		# body, /pp/ prepends content, so the front response has no Content-Length
		SecRule REQUEST_URI "!^/pp2/" "phase:1,pass,nolog,ctl:responseBodyAccess=Off,id:500002"
		SecRule REQUEST_URI "^/pp/" "phase:1,pass,nolog,prepend:'PREPEND',id:500003"
	),
	prerun => sub {
		open(my $fh, ">", "$ENV{HTDOCS}/24k.txt") or return 1;
		print $fh "A" x 24576;
		close($fh);
		return 0;
	},
	match_log => {
		error => [ qr/Output filter: Response body too large \(over limit of 5, total not specified\)\./, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/pp2/24k.txt",
	),
},
{
	type => "config",
	comment => "DetectionOnly, SecResponseBodyLimitAction Reject from a child context (no Content-Length): the response is not interrupted",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		SecResponseBodyLimit 5
		SecContentInjection On
		<Location />
			SecResponseBodyLimitAction Reject
		</Location>
		EnableMMAP Off
		ProxyPass /pp2/ http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/pp/
		ProxyPass /pp/ http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/
		SecRule REQUEST_URI "!^/pp2/" "phase:1,pass,nolog,ctl:responseBodyAccess=Off,id:500002"
		SecRule REQUEST_URI "^/pp/" "phase:1,pass,nolog,prepend:'PREPEND',id:500003"
	),
	prerun => sub {
		open(my $fh, ">", "$ENV{HTDOCS}/24k.txt") or return 1;
		print $fh "A" x 24576;
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/pp2/24k.txt",
	),
},
