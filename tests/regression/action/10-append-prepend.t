# TODO: Need more tests here

### append
{
	type => "action",
	comment => "append content",
	conf => qq(
		SecRuleEngine On
        SecContentInjection On
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 9
		SecAction "phase:1,setvar:tx.test=test,id:500002"
		SecAction "phase:2,append:'APPEND: \%{tx.test}',id:500003"
	),
	match_log => {
        debug => [ "Added content to bottom: APPEND: test", 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/APPEND: test$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},

### prepend
{
	type => "action",
	comment => "prepend content",
	conf => qq(
		SecRuleEngine On
        SecContentInjection On
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 9
		SecAction "phase:1,setvar:tx.test=test,id:500004"
		SecAction "phase:2,prepend:'PREPEND: \%{tx.test}',id:500005"
	),
	match_log => {
        debug => [ "Added content to top: PREPEND: test", 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/^PREPEND: test/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},

### macro expanding to a value with a NUL byte (non-buffering and buffering paths)
{
	type => "action",
	comment => "append content (NUL in expanded macro)",
	conf => qq(
		SecRuleEngine On
        SecContentInjection On
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 9
		SecAction "phase:2,nolog,append:'APPEND: \%{args.x}',id:500006"
	),
	match_log => {
        debug => [ qr/\(nb\): Added content to bottom: APPEND: first\\x00second/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/APPEND: first\x00second$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?x=first%00second",
	),
},
{
	type => "action",
	comment => "prepend content (NUL in expanded macro)",
	conf => qq(
		SecRuleEngine On
        SecContentInjection On
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 9
		SecAction "phase:2,nolog,prepend:'PREPEND: \%{args.x}',id:500007"
	),
	match_log => {
        debug => [ qr/\(nb\): Added content to top: PREPEND: first\\x00second/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/^PREPEND: first\x00second/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?x=first%00second",
	),
},
{
	type => "action",
	comment => "append content (NUL in expanded macro, response body buffered)",
	conf => qq(
		SecRuleEngine On
        SecContentInjection On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 9
		SecAction "phase:2,nolog,append:'APPEND: \%{args.x}',id:500008"
	),
	match_log => {
        debug => [ qr/\(b\): Added content to bottom: APPEND: first\\x00second/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/APPEND: first\x00second$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?x=first%00second",
	),
},
{
	type => "action",
	comment => "prepend content (NUL in expanded macro, response body buffered)",
	conf => qq(
		SecRuleEngine On
        SecContentInjection On
		SecResponseBodyAccess On
		SecResponseBodyMimeType null
		SecDebugLog "$ENV{DEBUG_LOG}"
		SecDebugLogLevel 9
		SecAction "phase:2,nolog,prepend:'PREPEND: \%{args.x}',id:500009"
	),
	match_log => {
        debug => [ qr/\(b\): Added content to top: PREPEND: first\\x00second/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/^PREPEND: first\x00second/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?x=first%00second",
	),
},
