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
