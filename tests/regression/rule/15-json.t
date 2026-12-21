### Test for JSON parser

### 
# OK
{
	type => "rule",
	comment => "json parser",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule ARGS:foo "bar" "id:'200441',phase:3,log"
	),
	match_log => {
		error => [ qr/ModSecurity: Warning. Pattern match "bar" at ARGS:foo.|ModSecurity: JSON support was not enabled/s, 1 ],
		debug => [ qr/Adding JSON argument 'foo' with value 'bar'|JSON support was not enabled/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		normalize_raw_request_data(
			q(
				{
					"foo":"bar",
					"mod":"sec"
				}
			),
		),
	),
},
{
	type => "rule",
	comment => "json parser - issue #1576 - 1",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule ARGS "bar" "id:'200441',phase:3,log"
	),
	match_log => {
		error => [ qr/ModSecurity: Warning. Pattern match "bar" at ARGS:foo.|ModSecurity: JSON support was not enabled/s, 1 ],
		debug => [ qr/ARGS:foo|ARGS:mod|ARGS:ops.ops.ops|ARGS:ops.ops.ops|ARGS:ops.ops|ARGS:ops.ops|ARGS:ops.ops.eins.eins|ARGS:ops.ops.eins.eins|ARGS:whee/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		normalize_raw_request_data(
			q(
                {
                    "foo":"bar",
                    "mod":"sec",
                    "ops":[
                        [
                            "um",
                            "um e meio"
                        ],
                        "dois",
                        "tres",
                        {
                            "eins":[
                                "zwei",
                                "drei"
                            ]
                        }
                    ],
                    "whee":"lhebs"
                }
			),
		),
	),
},
{
	type => "rule",
	comment => "json parser - issue #1576 - 2",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule ARGS "um" "id:'200441',phase:3,log"
	),
	match_log => {
		error => [ qr/ModSecurity: Warning. Pattern match "um" at ARGS:array.array|ModSecurity: JSON support was not enabled/s, 1 ],
		debug => [ qr/ARGS:array.array|ARGS:array.array/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		normalize_raw_request_data(
			q(
                        [
                            "um",
                            "um e meio"
                        ]
			),
		),
	),
},
{
	type => "rule",
	comment => "json parser - issue #1576 - 3",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule ARGS "seis" "id:'200441',phase:3,log"
	),
	match_log => {
		error => [ qr/ModSecurity: Warning. Pattern match "seis" at ARGS:array.array.cinco.|ModSecurity: JSON support was not enabled/s, 1 ],
		debug => [ qr/ARGS:array.array|ARGS:array.array|ARGS:array.array.tres|ARGS:array.array.cinco/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		normalize_raw_request_data(
			q(
                        [
                            "um",
                            "um e meio",
                            {
                                "tres": "quatro",
                                "cinco": "seis"
                            }
                        ]
			),
		),
	),
},
{
	type => "rule",
	comment => "json parser - parsing depth not exceeded",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyJsonDepthLimit 5
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200442',phase:2,log,deny,status:403,msg:'Failed to parse request body'"
	),
	match_log => {
		debug => [ qr/key/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		normalize_raw_request_data(
			q(
				{
					"key1":{"key2":{"key3":{"key4":{"key5":"thevalue"}}}}
				}
			),
		),
	),
},
{
	type => "rule",
	comment => "json parser - parsing depth exceeded",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
                SecAuditEngine RelevantOnly
                SecAuditLog "$ENV{AUDIT_LOG}"
		SecDebugLogLevel 9
		SecRequestBodyJsonDepthLimit 3
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200443',phase:2,log,deny,status:403,msg:'Failed to parse request body'"
	),
	match_log => {
		audit => [ qr/JSON parsing error: JSON depth limit exceeded/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		normalize_raw_request_data(
			q(
				{
					"key1":{"key2":{"key3":{"key4":{"key5":"thevalue"}}}}
				}
			),
		),
	),
},
{
	type => "rule",
	comment => "json parser - no-key single value",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
                SecAuditEngine RelevantOnly
                SecAuditLog "$ENV{AUDIT_LOG}"
		SecDebugLogLevel 9
		SecRequestBodyJsonDepthLimit 3
		SecRule REQUEST_HEADERS:Content-Type "^application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200444',phase:2,log,deny,status:403,msg:'Failed to parse request body'"
		SecRule ARGS "\@streq 25" "id:'200445',phase:2,log,deny,status:403"
	),
	match_log => {
		audit => [ qr/200445/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		normalize_raw_request_data(
			q(
				25
			),
		),
	),
},
{
	type => "rule",
	comment => "json parser - long value in one-byte chunks",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200444',phase:2,log,deny,status:403,msg:'Failed to parse request body'"
		SecRule ARGS:pad "!\@rx ^x{10000}\$" "id:'200446',phase:2,log,deny,status:403"
		SecRule ARGS:foo "bar" "id:'200441',phase:2,log,pass"
	),
	match_log => {
		error => [ qr/ModSecurity: Warning. Pattern match "bar" at ARGS:foo\./s, 1 ],
		debug => [ qr/Adding JSON argument 'foo' with value 'bar'/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => normalize_raw_request_data(
		qq(
			POST /test.txt HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			User-Agent: $ENV{USER_AGENT}
			Content-Type: application/json
			Transfer-Encoding: chunked

		),
	)
	.encode_chunked(
		q({"pad":") . ("x" x 10000) . q(","foo":"bar"}),
		1
	),
},
{
	type => "rule",
	comment => "json parser - malformed tail in one-byte chunks",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
                SecAuditEngine RelevantOnly
                SecAuditLog "$ENV{AUDIT_LOG}"
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200444',phase:2,log,deny,status:403,msg:'Failed to parse request body'"
	),
	match_log => {
		audit => [ qr/JSON parsing error: /s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(
		qq(
			POST /test.txt HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			User-Agent: $ENV{USER_AGENT}
			Content-Type: application/json
			Transfer-Encoding: chunked

		),
	)
	.encode_chunked(
		q({"pad":") . ("x" x 10000) . q(","foo":bar}),
		1
	),
},
{
	type => "rule",
	comment => "json parser - long string in small chunks, number of parser calls not set by the chunk size",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200444',phase:2,log,deny,status:403,msg:'Failed to parse request body'"
		SecRule &ARGS:a "!\@eq 1" "id:'200447',phase:2,log,deny,status:403"
	),
	match_response => {
		status => qr/^200$/,
	},
	# yajl lexes an unfinished token again from its first byte on every
	# call, so the number of calls decides the cost. Before the fix yajl was
	# called once per chunk (12501 times here, CPU time growing with the
	# square of the string length); with the fix the body of 200008 bytes is
	# handed on in pieces of 8192, 16384, 32768 and 65536 bytes plus the
	# remaining 77128 bytes at the end, whatever the chunk size.
	request => normalize_raw_request_data(
		qq(
			POST /test.txt HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			User-Agent: $ENV{USER_AGENT}
			Content-Type: application/json
			Transfer-Encoding: chunked

		),
	)
	.encode_chunked(q({"a":") . ("A" x 200000) . q("}), 16),
	test => sub {
		match_log(debug => qr/Input filter: Completed receiving request body/, 10);
		my @sizes = ($FILE{debug}{buf} =~ m/JSON: Parsing (\d+) bytes\./g);
		my $got = join(",", @sizes);
		return 0 if ($got eq "8192,16384,32768,65536,77128");
		msg(sprintf("yajl called %d times, sizes: %.200s", scalar(@sizes), $got));
		return 1;
	},
},
{
	type => "rule",
	comment => "json parser - body larger than one piece, sent at once",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200444',phase:2,log,deny,status:403,msg:'Failed to parse request body'"
		SecRule ARGS:pad "!\@rx ^x{20000}\$" "id:'200446',phase:2,log,deny,status:403"
		SecRule ARGS:foo "bar" "id:'200441',phase:2,log,pass"
	),
	match_log => {
		error => [ qr/ModSecurity: Warning. Pattern match "bar" at ARGS:foo\./s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	# Apache hands this body on in buckets of a few KB, which are gathered
	# into a first piece of 8192 bytes; the rest (11830 bytes) is less than
	# the next piece of 16384 bytes and is parsed at the end of the body.
	# The string spans both.
	request => do {
		my $body = q({"pad":") . ("x" x 20000) . q(","foo":"bar"});
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Content-Length: ${\ length($body)}

			),
		)
		.$body;
	},
},
{
	type => "rule",
	comment => "json parser - malformed head in one-byte chunks",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200444',phase:2,log,deny,status:403,msg:'Failed to parse request body'"
	),
	match_log => {
		debug => [ qr/JSON parsing error: /s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(
		qq(
			POST /test.txt HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			User-Agent: $ENV{USER_AGENT}
			Content-Type: application/json
			Transfer-Encoding: chunked

		),
	)
	.encode_chunked(
		q({"foo":bar,"pad":") . ("x" x 10000) . q("}),
		1
	),
},
{
	type => "rule",
	comment => "json parser - body that ends exactly at the end of a piece (24576 bytes)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200444',phase:2,log,deny,status:403,msg:'Failed to parse request body'"
		SecRule ARGS:a "!\@rx ^x{24568}\$" "id:'200448',phase:2,log,deny,status:403"
	),
	match_response => {
		status => qr/^200$/,
	},
	# The first two pieces (8192 + 16384 bytes) take the whole body, so
	# nothing is left for the end of the body: exactly two parser calls, no
	# empty one, and no byte lost or parsed twice at a piece boundary.
	request => do {
		my $body = q({"a":") . ("x" x 24568) . q("});
		die "body length" unless length($body) == 24576;
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Content-Length: ${\ length($body)}

			),
		)
		.$body;
	},
	test => sub {
		match_log(debug => qr/Input filter: Completed receiving request body/, 10);
		my @sizes = ($FILE{debug}{buf} =~ m/JSON: Parsing (\d+) bytes\./g);
		my $got = join(",", @sizes);
		return 0 if ($got eq "8192,16384");
		msg("yajl call sizes: $got");
		return 1;
	},
},
{
	type => "rule",
	comment => "json parser - ProcessPartial: argument after the first piece is inspected",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyLimit 9000
		SecRequestBodyLimitAction ProcessPartial
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule ARGS:attack "\@streq payload" "id:'200449',phase:2,log,deny,status:403"
	),
	match_log => {
		error => [ qr/String match "payload" at ARGS:attack\./s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	# The body is cut at the limit; "attack" lies between bytes 8192 and
	# 9000, so it is only parsed when what is left after the first full
	# piece is handed on at the end of the body. The JSON is followed by
	# spaces, so that the part that is read is still a complete document.
	# With one-byte chunks the body ends shortly after the limit (the
	# buckets left in the brigade that crosses the limit are still stored),
	# not at the end of a piece, so a part is left for the end of the body.
	request => do {
		my $json = q({"pad":") . ("x" x 8300) . q(","attack":"payload"});
		die "layout" unless index($json, "payload") > 8192 && length($json) < 9000;
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Transfer-Encoding: chunked

			),
		)
		.encode_chunked($json . (" " x 2000), 1);
	},
},
{
	type => "rule",
	comment => "json parser - SecRequestBodyNoFilesLimit exceeded: what was accepted is parsed",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyNoFilesLimit 9000
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule ARGS:attack "\@streq payload" "id:'200450',phase:5,log,pass"
	),
	match_log => {
		error => [ qr/String match "payload" at ARGS:attack\./s, 1 ],
	},
	match_response => {
		status => qr/^413$/,
	},
	# The request is rejected (413) and phase 2 does not run, but the bytes
	# up to the limit reached the JSON processor and are parsed, so phase 5
	# rules and the audit log see "attack", which lies between bytes 8192
	# and 9000 and is still held back when the limit is exceeded.
	request => do {
		my $json = q({"pad":") . ("x" x 8300) . q(","attack":"payload"});
		die "layout" unless index($json, "payload") > 8192 && length($json) < 9000;
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Transfer-Encoding: chunked

			),
		)
		.encode_chunked($json . (" " x 2000), 1);
	},
},
{
	type => "rule",
	comment => "json parser - SecRequestBodyLimit exceeded (Reject): what was accepted is parsed for phase 5",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyLimit 9000
		SecRequestBodyLimitAction Reject
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule ARGS:attack "\@streq payload" "id:'200451',phase:5,log,pass"
	),
	match_log => {
		error => [ qr/String match "payload" at ARGS:attack\./s, 1 ],
	},
	match_response => {
		status => qr/^413$/,
	},
	# Reading the body stops at the limit before the end of the body is
	# processed; "attack" lies between bytes 8192 and 9000 and is still held
	# back then, and must be parsed before phase 5 runs.
	request => do {
		my $json = q({"pad":") . ("x" x 8300) . q(","attack":"payload"});
		die "layout" unless index($json, "payload") > 8192 && length($json) < 9000;
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Transfer-Encoding: chunked

			),
		)
		.encode_chunked($json . (" " x 2000), 1);
	},
},
{
	type => "rule",
	comment => "json parser - SecRequestBodyLimit exceeded (Reject): what was accepted is parsed for phase 3",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyLimit 9000
		SecRequestBodyLimitAction Reject
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule ARGS:attack "\@streq payload" "id:'200452',phase:3,log,pass"
	),
	match_log => {
		error => [ qr/String match "payload" at ARGS:attack\./s, 1 ],
	},
	match_response => {
		status => qr/^413$/,
	},
	# As above, but the rule runs in phase 3, on the 413 response, which
	# comes before phase 5: what was accepted must be parsed as soon as
	# reading the body stops.
	request => do {
		my $json = q({"pad":") . ("x" x 8300) . q(","attack":"payload"});
		die "layout" unless index($json, "payload") > 8192 && length($json) < 9000;
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Transfer-Encoding: chunked

			),
		)
		.encode_chunked($json . (" " x 2000), 1);
	},
},
{
	type => "rule",
	comment => "json parser - SecRequestBodyLimit exceeded (Reject): what was accepted is parsed for phase 4",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyLimit 9000
		SecRequestBodyLimitAction Reject
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule ARGS:attack "\@streq payload" "id:'200453',phase:4,log,pass"
	),
	match_log => {
		error => [ qr/String match "payload" at ARGS:attack\./s, 1 ],
	},
	match_response => {
		status => qr/^413$/,
	},
	# As above, but the rule runs in phase 4, on the 413 response, which
	# comes before phase 5: what was accepted must be parsed as soon as
	# reading the body stops.
	request => do {
		my $json = q({"pad":") . ("x" x 8300) . q(","attack":"payload"});
		die "layout" unless index($json, "payload") > 8192 && length($json) < 9000;
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Transfer-Encoding: chunked

			),
		)
		.encode_chunked($json . (" " x 2000), 1);
	},
},
{
	type => "rule",
	comment => "json parser - SecRequestBodyNoFilesLimit exceeded: syntax error in the held-back bytes is recorded",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyNoFilesLimit 9000
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR_MSG "\@contains JSON parsing error" \\
		     "id:'200454',phase:5,log,pass,msg:'E=%{REQBODY_ERROR}'"
	),
	match_log => {
		error => [ qr/id "200454".*E=1|E=1.*id "200454"/, 1 ],
	},
	match_response => {
		status => qr/^413$/,
	},
	# The syntax error ("bar") lies between bytes 8192 and 9000, so the
	# parser still holds it back when the limit is exceeded. Parsing those
	# bytes then must fail and set REQBODY_ERROR and REQBODY_ERROR_MSG.
	request => do {
		my $json = q({"pad":") . ("x" x 8300) . q(","attack":bar});
		die "layout" unless index($json, "bar") > 8192 && length($json) < 9000;
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Transfer-Encoding: chunked

			),
		)
		.encode_chunked($json . (" " x 2000), 1);
	},
},
{
	type => "rule",
	comment => "json parser - SecRequestBodyLimit exceeded (Reject): syntax error in the held-back bytes is recorded",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyLimit 9000
		SecRequestBodyLimitAction Reject
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR_MSG "\@contains JSON parsing error" \\
		     "id:'200455',phase:5,log,pass,msg:'E=%{REQBODY_ERROR}'"
	),
	match_log => {
		error => [ qr/id "200455".*E=1|E=1.*id "200455"/, 1 ],
	},
	match_response => {
		status => qr/^413$/,
	},
	# Same as the previous case, but reading the body stops at
	# SecRequestBodyLimit: the held-back bytes are parsed after reading
	# stopped, and the syntax error in them must be recorded.
	request => do {
		my $json = q({"pad":") . ("x" x 8300) . q(","attack":bar});
		die "layout" unless index($json, "bar") > 8192 && length($json) < 9000;
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Transfer-Encoding: chunked

			),
		)
		.encode_chunked($json . (" " x 2000), 1);
	},
},
{
	type => "rule",
	comment => "json parser - unterminated string after an object",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200444',phase:2,log,deny,status:400,msg:'Failed to parse request body'"
		SecRule REQBODY_ERROR_MSG "\@contains JSON parser error: parse error: trailing garbage" \\
		     "id:'200456',phase:5,log,pass,msg:'E=%{REQBODY_ERROR}'"
	),
	match_log => {
		-error => [ qr/id "200444"/, 1 ],
		error => [ qr/id "200456".*E=1|E=1.*id "200456"/, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => do {
		my $body = '{}"&q=<script>alert(1)</script>';
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Content-Length: ${\ length($body)}

			),
		)
		.$body;
	},
},
{
	type => "rule",
	comment => "json parser - unterminated string after an array, with UTF-8 and %#& in it",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200444',phase:2,log,deny,status:400,msg:'Failed to parse request body'"
	),
	match_log => {
		error => [ qr/JSON parser error: parse error: trailing garbage/, 1 ],
		-error => [ qr/id "200444"/, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => do {
		my $body = '[1]"a&b=%C3%A9#' . "\xC3\xA9" . ' c=d';
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Content-Length: ${\ length($body)}

			),
		)
		.$body;
	},
},
{
	type => "rule",
	comment => "json parser - unterminated string after a number",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200444',phase:2,log,deny,status:400,msg:'Failed to parse request body'"
	),
	match_log => {
		error => [ qr/JSON parser error: parse error: trailing garbage/, 1 ],
		-error => [ qr/id "200444"/, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => do {
		my $body = '25"bar';
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Content-Length: ${\ length($body)}

			),
		)
		.$body;
	},
},
{
	type => "rule",
	comment => "json parser - long unterminated string after an object in one-byte chunks",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200444',phase:2,log,deny,status:400,msg:'Failed to parse request body'"
	),
	match_log => {
		error => [ qr/JSON parser error: parse error: trailing garbage/, 1 ],
		-error => [ qr/id "200444"/, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	# The string spans the first piece handed to yajl (8192 bytes) and the
	# rest, which is parsed at the end of the body.
	request => normalize_raw_request_data(
		qq(
			POST /test.txt HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			User-Agent: $ENV{USER_AGENT}
			Content-Type: application/json
			Transfer-Encoding: chunked

		),
	)
	.encode_chunked('{}"&q=' . ("x" x 10000), 1),
},
{
	type => "rule",
	comment => "json parser - closed string after an object",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200444',phase:2,log,deny,status:400,msg:'Failed to parse request body'"
		SecRule ARGS "\@streq bar" "id:'200445',phase:2,log,deny,status:403"
	),
	match_log => {
		error => [ qr/JSON parsing error: parse error: trailing garbage/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => do {
		my $body = '{}"&q=bar"';
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Content-Length: ${\ length($body)}

			),
		)
		.$body;
	},
},
{
	type => "rule",
	comment => "json parser - object followed by whitespace",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200444',phase:2,log,deny,status:400,msg:'Failed to parse request body'"
		SecRule ARGS:foo "\@streq bar" "id:'200445',phase:2,log,deny,status:403"
	),
	match_log => {
		error => [ qr/String match "bar" at ARGS:foo\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => do {
		my $body = qq({"foo":"bar"} \t\r\n );
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Content-Length: ${\ length($body)}

			),
		)
		.$body;
	},
},
{
	type => "rule",
	comment => "json parser - top-level string",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200444',phase:2,log,deny,status:400,msg:'Failed to parse request body'"
		SecRule ARGS "\@streq bar" "id:'200445',phase:2,log,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => do {
		my $body = '"bar"';
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Content-Length: ${\ length($body)}

			),
		)
		.$body;
	},
},
{
	type => "rule",
	comment => "json parser - unterminated string with an escaped quote in it after an object",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200444',phase:2,log,deny,status:400,msg:'Failed to parse request body'"
	),
	match_log => {
		error => [ qr/JSON parser error: parse error: trailing garbage/, 1 ],
		-error => [ qr/id "200444"/, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => do {
		my $body = '{}"a\"&q=<script>alert(1)</script>';
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Content-Length: ${\ length($body)}

			),
		)
		.$body;
	},
},
{
	type => "rule",
	comment => "json parser - unterminated string after an object, DetectionOnly",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200444',phase:2,log,deny,status:400,msg:'Failed to parse request body'"
	),
	match_log => {
		error => [ qr/JSON parser error: parse error: trailing garbage/, 1 ],
		-error => [ qr/id "200444"/, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => do {
		my $body = '{}"&q=<script>alert(1)</script>';
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Content-Length: ${\ length($body)}

			),
		)
		.$body;
	},
},
{
	type => "rule",
	comment => "json parser - well-formed object, DetectionOnly",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200444',phase:2,log,deny,status:400,msg:'Failed to parse request body'"
		SecRule ARGS:foo "\@streq bar" "id:'200445',phase:2,log,deny,status:403"
	),
	match_log => {
		error => [ qr/String match "bar" at ARGS:foo\./, 1 ],
		-error => [ qr/id "200444"/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => do {
		my $body = '{"foo":"bar"}';
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Content-Length: ${\ length($body)}

			),
		)
		.$body;
	},
},
{
	type => "rule",
	comment => "json parser - unterminated empty string after an object (shortest body)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200444',phase:2,log,deny,status:400,msg:'Failed to parse request body'"
	),
	match_log => {
		error => [ qr/JSON parser error: parse error: trailing garbage/, 1 ],
		-error => [ qr/id "200444"/, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => do {
		my $body = '{}"';
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Content-Length: ${\ length($body)}

			),
		)
		.$body;
	},
},
{
	type => "rule",
	comment => "json parser - top-level number, nothing after it",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200444',phase:2,log,deny,status:400,msg:'Failed to parse request body'"
		SecRule ARGS "\@streq 25" "id:'200445',phase:2,log,deny,status:403"
	),
	match_log => {
		error => [ qr/String match "25" at ARGS/, 1 ],
		-error => [ qr/id "200444"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => do {
		my $body = '25';
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Content-Length: ${\ length($body)}

			),
		)
		.$body;
	},
},
{
	type => "rule",
	comment => "json parser - top-level true, nothing after it",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
		     "id:'200001',phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:'200444',phase:2,log,deny,status:400,msg:'Failed to parse request body'"
		SecRule ARGS "\@streq true" "id:'200445',phase:2,log,deny,status:403"
	),
	match_log => {
		error => [ qr/String match "true" at ARGS/, 1 ],
		-error => [ qr/id "200444"/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => do {
		my $body = 'true';
		normalize_raw_request_data(
			qq(
				POST /test.txt HTTP/1.1
				Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
				User-Agent: $ENV{USER_AGENT}
				Content-Type: application/json
				Content-Length: ${\ length($body)}

			),
		)
		.$body;
	},
},
