### ARGS names created by the JSON parser

# Names of nested hashes and arrays (keys without a dot)
{
	type => "rule",
	comment => "json parser names - nested hashes and arrays",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
	),
	match_log => {
		debug => [ qr/Adding JSON argument 'a\.b\.c' with value '1'.*Adding JSON argument 'a\.d\.d' with value '1'.*Adding JSON argument 'a\.d\.d\.d' with value '2'.*Adding JSON argument 'a\.d\.d\.d\.e' with value '3'.*Adding JSON argument 'a\.d\.d' with value '4'.*Adding JSON argument 'a\.f' with value '5'.*Adding JSON argument 'g\.g\.h' with value '6'.*Adding JSON argument 'g\.g\.i\.i' with value '7'.*Adding JSON argument 'j' with value '8'.*Adding JSON argument '\.k' with value '9'/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		q({"a":{"b":{"c":1},"d":[1,[2,{"e":3}],4],"f":5},"g":[{"h":6},{"i":[7]}],"j":8,"":{"k":9}}),
	),
},
{
	type => "rule",
	comment => "json parser names - top-level array",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
	),
	match_log => {
		debug => [ qr/Adding JSON argument 'array\.array' with value '1'.*Adding JSON argument 'array\.array\.array' with value '2'.*Adding JSON argument 'array\.array\.array\.a' with value '3'.*Adding JSON argument 'array\.array' with value '4'/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		q([1,[2,{"a":3}],4]),
	),
},

# Keys containing a dot: the names follow the structure of the document
{
	type => "rule",
	comment => "json parser names - member after a hash under a key containing a dot",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule ARGS:id "!\@rx ^[0-9]+\$" "id:'200450',phase:2,log,deny,status:403"
	),
	match_log => {
		debug => [ qr/Adding JSON argument 'id' with value '1 OR 1=1'/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		q({"x.y":{},"id":"1 OR 1=1"}),
	),
},
{
	type => "rule",
	comment => "json parser names - sibling arrays under a key containing a dot",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule ARGS:k.x.k.x.k.x "\@streq 3" "id:'200451',phase:2,log,deny,status:403"
	),
	match_log => {
		debug => [ qr/Adding JSON argument 'k\.x\.k\.x\.k\.x' with value '1'.*Adding JSON argument 'k\.x\.k\.x\.k\.x' with value '2'.*Adding JSON argument 'k\.x\.k\.x\.k\.x' with value '3'/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		q({"k.x":[[1],[2],[3]]}),
	),
},
{
	type => "rule",
	comment => "json parser names - members after an array under a nested key containing a dot",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
	),
	match_log => {
		debug => [ qr/Adding JSON argument 'o\.a\.b\.a\.b' with value '1'.*Adding JSON argument 'o\.c' with value '2'.*Adding JSON argument 'd' with value '3'/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		q({"o":{"a.b":[1],"c":2},"d":3}),
	),
},
{
	type => "rule",
	comment => "json parser names - the prefix does not grow with sibling containers under a key containing a dot",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
	),
	match_log => {
		debug => [ qr/New JSON hash context \(prefix 'k\.x\.k\.x'\).*New JSON hash context \(prefix 'a\.b\.e'\)/s, 1 ],
		-debug => [ qr/New JSON hash context \(prefix '[^']{8,}'\)/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		q({"k.x":[[],[],[],[],[],[],[],[]],"a.b":{"c":{},"d":{},"e":{}}}),
	),
},
{
	type => "rule",
	comment => "json parser names - member after a hash under a key containing a dot, inside a top-level array",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
	),
	match_log => {
		debug => [ qr/Adding JSON argument 'array\.array\.x\.y\.c' with value '1'.*Adding JSON argument 'array\.array\.id' with value '2'/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		q([{"x.y":{"c":1}},{"id":2}]),
	),
},
{
	type => "rule",
	comment => "json parser names - containers under a key containing a dot split between the first two pieces",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
	),
	match_log => {
		debug => [ qr/Adding JSON argument 'o\.k\.x\.k\.x\.k\.x' with value '1'.*Adding JSON argument 'o\.k\.x\.k\.x\.k\.x' with value '2'.*Adding JSON argument 'o\.id' with value '3'.*Adding JSON argument 'd' with value '4'/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		q({"o":{"pad":").("p" x 8170).q(","k.x":[[1],[2]],"id":3},"d":4}),
	),
},
