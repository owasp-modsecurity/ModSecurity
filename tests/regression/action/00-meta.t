### Test meta actions

# TODO: id
# TODO: rev
# TODO: severity

# RULE collection used in the metadata of the rule itself
{
	type => "action",
	comment => "RULE macros in msg, logdata and tag",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS "\@contains attack" "phase:2,deny,status:403,log,id:500080,severity:2,msg:'msg of %{RULE.id}',logdata:'logdata of %{RULE.id}',tag:'tag-of-%{RULE.id}'"
	),
	match_log => {
		error => [ qr/\[msg "msg of 500080"\] \[data "logdata of 500080"\].*\[tag "tag-of-500080"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?a=attack",
	),
},
{
	type => "action",
	comment => "RULE macro in tag (ctl:ruleRemoveByTag)",
	# Only checks that the ctl:ruleRemoveByTag check of a tag with a macro
	# does not crash. The pattern matches the tag both with and without
	# macro expansion, so the test does not depend on which one is compared.
	conf => qq(
		SecRuleEngine On
		SecAction "phase:1,pass,nolog,id:500081,ctl:ruleRemoveByTag=^tag-of-"
		SecRule ARGS "\@contains attack" "phase:2,deny,status:403,log,id:500082,tag:'tag-of-%{RULE.id}'"
	),
	match_log => {
		-error => [ qr/exit signal|Access denied/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?a=attack",
	),
},
# The tag is expanded once and compared with every ctl:ruleRemoveByTag
# exception (it used to be expanded again for each of them).
{
	type => "action",
	comment => "RULE macro in tag (two ctl:ruleRemoveByTag exceptions)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecAction "phase:1,pass,nolog,id:500406,ctl:ruleRemoveByTag=^no-such-tag\$,ctl:ruleRemoveByTag=^tag-of-500407\$"
		SecRule ARGS "\@contains attack" "phase:2,deny,status:403,log,id:500407,tag:'tag-of-%{RULE.id}'"
	),
	match_log => {
		debug => [ qr/Resolved macro %\{RULE\.id\} to: 500407\n.*Checking removal of rule tag="tag-of-500407" against: \^no-such-tag\$\n.*Checking removal of rule tag="tag-of-500407" against: \^tag-of-500407\$\n.*Not processing rule id="500407": removed by ctl action/s, 1 ],
		-debug => [ qr/Resolved macro %\{RULE\.id\}.*Resolved macro %\{RULE\.id\}/s, 1 ],
		-error => [ qr/exit signal|Access denied/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?a=attack",
	),
},
# Once the rule is removed, its remaining tags are not expanded: neither after
# an earlier tag matched an exception, nor when ctl:ruleRemoveById removed it.
{
	type => "action",
	comment => "RULE macro in a second tag not expanded after the first tag removed the rule",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecAction "phase:1,pass,nolog,id:500420,ctl:ruleRemoveByTag=^first-tag\$"
		SecRule ARGS "\@contains attack" "phase:2,deny,status:403,log,id:500421,tag:'first-tag',tag:'second-%{RULE.id}'"
	),
	match_log => {
		debug => [ qr/Checking removal of rule tag="first-tag" against: \^first-tag\$\n.*Not processing rule id="500421": removed by ctl action/s, 1 ],
		-debug => [ qr/Resolved macro %\{RULE\.id\}|tag="second-/, 1 ],
		-error => [ qr/exit signal|Access denied/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?a=attack",
	),
},
{
	type => "action",
	comment => "RULE macro in tag not expanded for a rule removed by ctl:ruleRemoveById",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecAction "phase:1,pass,nolog,id:500422,ctl:ruleRemoveById=500423,ctl:ruleRemoveByTag=^no-such-tag\$"
		SecRule ARGS "\@contains attack" "phase:2,deny,status:403,log,id:500423,tag:'tag-of-%{RULE.id}'"
	),
	match_log => {
		debug => [ qr/Not processing rule id="500423": removed by ctl action/, 1 ],
		-debug => [ qr/Resolved macro %\{RULE\.id\}|Checking removal of rule tag=/, 1 ],
		-error => [ qr/exit signal|Access denied/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?a=attack",
	),
},
# The expanded tag is compared by its length: a NUL byte from the request no
# longer cuts it short (the tag "a\0b" used to be compared as "a"). The alert
# logs the same tag, also by its length (it used to show [tag "a"]); httpd
# doubles the backslash of the escape in the error log.
{
	type => "action",
	comment => "macro in tag with a NUL byte (ctl:ruleRemoveByTag)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecAction "phase:1,pass,nolog,id:500417,ctl:ruleRemoveByTag=^a\$"
		SecRule ARGS:x "\@contains a" "phase:2,deny,status:403,log,id:500418,tag:'%{ARGS.x}'"
	),
	match_log => {
		debug => [ qr/Checking removal of rule tag="a\\x00b" against: \^a\$/, 1 ],
		error => [ qr/Access denied with code 403 \(phase 2\).*\[tag "a\\\\x00b"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?x=a%00b",
	),
},
{
	type => "action",
	comment => "bare ENV macro in msg",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS "\@contains attack" "phase:2,deny,status:403,log,id:500503,msg:'env:%{ENV}:end'"
	),
	match_log => {
		error => [ qr/\[msg "env::end"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?a=attack",
	),
},
{
	type => "action",
	comment => "RULE macros in msg and tag of a chain starter",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS "\@contains attack" "phase:2,deny,status:403,log,id:500089,chain,msg:'msg of %{RULE.id}',tag:'tag-of-%{RULE.id}'"
			SecRule REQUEST_METHOD "\@streq GET" ""
	),
	match_log => {
		error => [ qr/\[msg "msg of 500089"\].*\[tag "tag-of-500089"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?a=attack",
	),
},

# XML collection (needs the rule for its xmlns actions) used in the metadata
{
	type => "action",
	comment => "XML macro in msg",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecAction "phase:1,pass,nolog,id:500083,ctl:requestBodyProcessor=XML"
		SecRule XML:/n:root/n:item "\@contains attack" "phase:2,deny,status:403,log,id:500084,xmlns:n=urn:test,msg:'item is %{XML./n:root/n:item}'"
	),
	match_log => {
		error => [ qr/\[msg "item is attack"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/xml",
		],
		normalize_raw_request_data(
			q(
				<?xml version="1.0"?><root xmlns="urn:test"><item>attack</item></root>
			),
		),
	),
},
{
	type => "action",
	comment => "RULE macro in logdata (pass, DetectionOnly)",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecRule ARGS "\@contains attack" "phase:2,pass,log,id:500085,logdata:'rule %{RULE.id}: %{MATCHED_VAR_NAME}'"
	),
	match_log => {
		error => [ qr/ModSecurity: Warning\. .*\[id "500085"\] \[data "rule 500085: ARGS:a"\]/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?a=attack",
	),
},
{
	type => "action",
	comment => "RULE macro in pause",
	# id:1 on purpose: %{RULE.id} is the pause in msec, so keep it small.
	# pause is a disruptive action and, as the last one, replaces deny
	# ("Paused Access"): the request goes on after the pause, hence 200.
	conf => qq(
		SecRuleEngine On
		SecRule ARGS "\@contains attack" "phase:2,deny,status:403,log,id:1,pause:%{RULE.id}"
	),
	match_log => {
		error => [ qr/Pausing transaction for 1 msec\./, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?a=attack",
	),
},
{
	type => "action",
	comment => "RULE macro in tag (JSON audit log, part K)",
	skip => ($HAVE_YAJL ? 0 : "needs a build with yajl"),
	conf => qq(
		SecRuleEngine On
		SecAuditEngine RelevantOnly
		SecAuditLog $ENV{AUDIT_LOG}
		SecAuditLogFormat JSON
		SecAuditLogParts ABHKZ
		SecRule ARGS "\@contains attack" "phase:2,deny,status:403,log,id:500086,tag:'tag-of-%{RULE.id}'"
	),
	match_log => {
		audit => [ qr/"tags":\["tag-of-500086"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?a=attack",
	),
},
# The tag in part K is logged by its length too: a NUL byte from the request
# is escaped, not the end of the tag (it used to show "a"); YAJL doubles the
# backslash of the escape.
{
	type => "action",
	comment => "macro in tag with a NUL byte (JSON audit log, part K)",
	skip => ($HAVE_YAJL ? 0 : "needs a build with yajl"),
	conf => qq(
		SecRuleEngine On
		SecAuditEngine RelevantOnly
		SecAuditLog $ENV{AUDIT_LOG}
		SecAuditLogFormat JSON
		SecAuditLogParts ABHKZ
		SecRule ARGS:x "\@contains a" "phase:2,deny,status:403,log,id:500419,tag:'%{ARGS.x}'"
	),
	match_log => {
		audit => [ qr/"tags":\["a\\\\x00b"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?x=a%00b",
	),
},

# RULE collection outside rule processing (mod_log_config %{...}M)
{
	type => "action",
	comment => "RULE macro in a LogFormat",
	conf => sub {
		unlink("$ENV{TEMP_DIR}/00-meta-rule-logformat.log");
		return qq(
			SecRuleEngine On
			SecRule ARGS "\@contains attack" "phase:2,pass,log,id:500087"
			CustomLog "$ENV{TEMP_DIR}/00-meta-rule-logformat.log" "rule-macro-logformat:%{RULE.id}M:%{ARGS.a}M"
		);
	},
	match_file => {
		"$ENV{TEMP_DIR}/00-meta-rule-logformat.log" => qr/^rule-macro-logformat:-:attack$/m,
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?a=attack",
	),
},
{
	type => "action",
	comment => "XML macro in a LogFormat",
	conf => sub {
		unlink("$ENV{TEMP_DIR}/00-meta-xml-logformat.log");
		return qq(
			SecRuleEngine On
			SecRequestBodyAccess On
			SecAction "phase:1,pass,nolog,id:500088,ctl:requestBodyProcessor=XML"
			CustomLog "$ENV{TEMP_DIR}/00-meta-xml-logformat.log" "xml-macro-logformat:%{XML./root/item}M"
		);
	},
	match_file => {
		"$ENV{TEMP_DIR}/00-meta-xml-logformat.log" => qr/^xml-macro-logformat:attack$/m,
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/xml",
		],
		normalize_raw_request_data(
			q(
				<?xml version="1.0"?><root><item>attack</item></root>
			),
		),
	),
},
{
	type => "action",
	comment => "LogFormat macro when no rule has run",
	conf => sub {
		unlink("$ENV{TEMP_DIR}/00-meta-norule-logformat.log");
		return qq(
			SecRuleEngine On
			CustomLog "$ENV{TEMP_DIR}/00-meta-norule-logformat.log" "norule-logformat:%{ARGS.a}M:%{RULE.id}M"
		);
	},
	match_file => {
		"$ENV{TEMP_DIR}/00-meta-norule-logformat.log" => qr/^norule-logformat:attack:-$/m,
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?a=attack",
	),
},
