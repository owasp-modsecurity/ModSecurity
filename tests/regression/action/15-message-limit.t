### At most 100 messages per rule and transaction (GHSA-wmv5-gp2j-p998)
#
# The client chooses how many values match a rule. After 100 messages a rule
# logs one more that says further matches are not logged, then nothing. Its
# actions still run for every match.

{
	type => "action",
	comment => "message limit: 150 matching args, the 100th is logged",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS "\@streq x" "id:500300,phase:2,pass,log"
	),
	match_log => {
		error => [ qr/at ARGS:a100\. .*\[id "500300"\]/, 1 ],
		-error => [ qr/at ARGS:a1(?:0[1-9]|[1-5][0-9])\. /, 1 ],
	},
	match_response => { status => qr/^200$/ },
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?" . join("&", map { "a$_=x" } (1..150)),
	),
},
{
	type => "action",
	comment => "message limit: the 101st message says further matches are not logged, without match data",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS "\@streq x" "id:500301,phase:2,pass,log,msg:'static msg',logdata:'d %{MATCHED_VAR_NAME}',tag:'t %{MATCHED_VAR_NAME}',tag:'static-tag'"
	),
	match_log => {
		error => [ qr/Warning\. Further matches of this rule are not logged \(100 messages per rule\)\. \[file [^\n]*\[id "500301"\][^\n]*\[msg "static msg"\][^\n]*\[tag "static-tag"\]/, 1 ],
		-error => [ qr/Further matches of this rule[^\n]*(?:\[data |ARGS:a)/, 1 ],
	},
	match_response => { status => qr/^200$/ },
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?" . join("&", map { "a$_=x" } (1..150)),
	),
},
{
	type => "action",
	comment => "message limit: a msg with a macro is left out of the summary",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS "\@streq x" "id:500311,phase:2,pass,log,msg:'m %{MATCHED_VAR_NAME}'"
	),
	match_log => {
		error => [ qr/Further matches of this rule[^\n]*\[id "500311"\]/, 1 ],
		-error => [ qr/Further matches of this rule[^\n]*\[msg /, 1 ],
	},
	match_response => { status => qr/^200$/ },
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?" . join("&", map { "a$_=x" } (1..150)),
	),
},
{
	type => "action",
	comment => "message limit: 100 matches, all logged, no summary",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS "\@streq x" "id:500302,phase:2,pass,log"
	),
	match_log => {
		error => [ qr/at ARGS:a100\. .*\[id "500302"\]/, 1 ],
		-error => [ qr/Further matches of this rule/, 1 ],
	},
	match_response => { status => qr/^200$/ },
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?" . join("&", map { "a$_=x" } (1..100)),
	),
},
{
	type => "action",
	comment => "message limit: setvar still runs for every match",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS "\@streq x" "id:500303,phase:2,pass,log,setvar:tx.n=+1"
		SecRule TX:n "\@eq 150" "id:500304,phase:2,deny,status:403"
	),
	match_log => {
		error => [ qr/Further matches of this rule[^\n]*\[id "500303"\]/, 1 ],
	},
	match_response => { status => qr/^403$/ },
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?" . join("&", map { "a$_=x" } (1..150)),
	),
},
{
	type => "action",
	comment => "message limit: multiMatch counts every transformation stage",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS "\@contains ../" "id:500305,phase:2,pass,log,multiMatch,t:none,t:urlDecodeUni,t:normalizePathWin"
	),
	match_log => {
		error => [ qr/Further matches of this rule[^\n]*\[id "500305"\]/, 1 ],
	},
	match_response => { status => qr/^200$/ },
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?" . join("&", map { "a$_=..%2F%2541%5Cx" } (1..50)),
	),
},
{
	type => "action",
	comment => "message limit: a chained rule is limited",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_METHOD "\@streq GET" "id:500306,phase:2,pass,log,chain"
			SecRule ARGS "\@streq x"
	),
	match_log => {
		error => [ qr/Further matches of this rule[^\n]*\[id "500306"\]/, 1 ],
		-error => [ qr/at ARGS:a150\. /, 1 ],
	},
	match_response => { status => qr/^200$/ },
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?" . join("&", map { "a$_=x" } (1..150)),
	),
},
{
	type => "action",
	comment => "message limit: each rule has its own limit",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS "\@streq x" "id:500307,phase:2,pass,log"
		SecRule ARGS "\@streq x" "id:500308,phase:2,pass,log"
	),
	match_log => {
		error => [ qr/at ARGS:a100\. [^\n]*\[id "500308"\]/, 1 ],
		-error => [ qr/at ARGS:a150\. /, 1 ],
	},
	match_response => { status => qr/^200$/ },
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?" . join("&", map { "a$_=x" } (1..150)),
	),
},
{
	type => "action",
	comment => "message limit: deny under DetectionOnly",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecRule ARGS "\@streq x" "id:500309,phase:2,deny,status:403,log"
	),
	match_log => {
		error => [ qr/Further matches of this rule[^\n]*\[id "500309"\]/, 1 ],
		-error => [ qr/at ARGS:a150\. /, 1 ],
	},
	match_response => { status => qr/^200$/ },
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?" . join("&", map { "a$_=x" } (1..150)),
	),
},
{
	type => "action",
	comment => "message limit: nolog,auditlog caps the audit log messages",
	conf => qq(
		SecRuleEngine On
		SecAuditEngine RelevantOnly
		SecAuditLogRelevantStatus xxx
		SecAuditLogParts ABHZ
		SecAuditLog "$ENV{AUDIT_LOG}"
		SecRule ARGS "\@streq x" "id:500310,phase:2,pass,nolog,auditlog"
	),
	match_log => {
		audit => [ qr/Message: Further matches of this rule[^\n]*\[id "500310"\]/, 1 ],
		-audit => [ qr/at ARGS:a150\. /, 1 ],
	},
	match_response => { status => qr/^200$/ },
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?" . join("&", map { "a$_=x" } (1..150)),
	),
},
{
	type => "action",
	comment => "message limit: an intercepting rule is logged as before",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS "\@streq x" "id:500312,phase:2,deny,status:403,log"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\)\. [^\n]*at ARGS:a1\. [^\n]*\[id "500312"\]/, 1 ],
		-error => [ qr/Further matches of this rule/, 1 ],
	},
	match_response => { status => qr/^403$/ },
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?" . join("&", map { "a$_=x" } (1..150)),
	),
},
{
	type => "action",
	comment => "message limit: noauditlog still keeps the transaction out of the audit log",
	conf => qq(
		SecRuleEngine On
		SecAuditEngine RelevantOnly
		SecAuditLogRelevantStatus xxx
		SecAuditLogParts ABHZ
		SecAuditLog "$ENV{AUDIT_LOG}"
		SecRule ARGS "\@streq x" "id:500313,phase:2,pass,log,noauditlog"
	),
	match_log => {
		error => [ qr/Further matches of this rule[^\n]*\[id "500313"\]/, 1 ],
		-audit => [ qr/500313/, 1 ],
	},
	match_response => { status => qr/^200$/ },
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?" . join("&", map { "a$_=x" } (1..150)),
	),
},
{
	type => "action",
	comment => "matched rules: the audit log's part K lists a rule once, however often it matched",
	conf => qq(
		SecRuleEngine On
		SecAuditEngine RelevantOnly
		SecAuditLogRelevantStatus xxx
		SecAuditLogParts ABHKZ
		SecAuditLog "$ENV{AUDIT_LOG}"
		SecRule ARGS "\@streq x" "id:500320,phase:2,pass,log"
	),
	match_log => {
		audit => [ qr/-K--\nSecRule [^\n]*id:500320[^\n]*\n\n--[^\n]*-Z--/, 1 ],
	},
	match_response => { status => qr/^200$/ },
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?" . join("&", map { "a$_=x" } (1..150)),
	),
},
{
	type => "action",
	comment => "matched rules: part K lists a chain once, however often its rules matched",
	conf => qq(
		SecRuleEngine On
		SecAuditEngine RelevantOnly
		SecAuditLogRelevantStatus xxx
		SecAuditLogParts ABHKZ
		SecAuditLog "$ENV{AUDIT_LOG}"
		SecRule ARGS "\@streq x" "id:500321,phase:2,pass,log,chain"
			SecRule ARGS "\@streq x" "t:none"
	),
	match_log => {
		audit => [ qr/-K--\nSecRule [^\n]*id:500321[^\n]*\nSecRule [^\n]*t:none[^\n]*\n\n\n--[^\n]*-Z--/, 1 ],
	},
	match_response => { status => qr/^200$/ },
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?" . join("&", map { "a$_=x" } (1..150)),
	),
},
{
	type => "action",
	skip => ($HAVE_YAJL ? 0 : "needs a build with yajl"),
	comment => "matched rules: JSON part K lists a rule once, however often it matched",
	conf => qq(
		SecRuleEngine On
		SecAuditEngine RelevantOnly
		SecAuditLogRelevantStatus xxx
		SecAuditLogParts ABHKZ
		SecAuditLogFormat JSON
		SecAuditLog "$ENV{AUDIT_LOG}"
		SecRule ARGS "\@streq x" "id:500322,phase:2,pass,log"
	),
	match_log => {
		audit => [ qr/"matched_rules":\[\{"chain":false,"rules":\[\{"actionset":\{[^{}]*"id":"500322"[^\[\]]*\]\}\]\}/, 1 ],
		-audit => [ qr/"actionset":\{[^{}]*"id":"500322"[^\n]*"actionset":\{[^{}]*"id":"500322"/, 1 ],
	},
	match_response => { status => qr/^200$/ },
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?" . join("&", map { "a$_=x" } (1..150)),
	),
},
{
	type => "action",
	comment => "matched rules: part K keeps the rule after a partial chain whose link has the same text as a matched link of another chain",
	conf => qq(
		SecRuleEngine On
		SecAuditEngine RelevantOnly
		SecAuditLogRelevantStatus xxx
		SecAuditLogParts ABHKZ
		SecAuditLog "$ENV{AUDIT_LOG}"
		SecRule ARGS:b "\@streq x" "id:500330,phase:2,pass,log,chain"
			SecRule MATCHED_VAR "\@streq x"
		SecRule ARGS:a "\@streq y" "id:500331,phase:2,pass,log,chain"
			SecRule MATCHED_VAR "\@streq x"
		SecRule ARGS:c "\@streq z" "id:500332,phase:2,pass,log"
	),
	match_log => {
		audit => [ qr/-K--\nSecRule [^\n]*id:500330[^\n]*\nSecRule "MATCHED_VAR"[^\n]*\n\nSecRule [^\n]*id:500331[^\n]*\n#?SecRule "MATCHED_VAR"[^\n]*\n\nSecRule [^\n]*id:500332[^\n]*\n\n--[^\n]*-Z--/, 1 ],
	},
	match_response => { status => qr/^200$/ },
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?b=x&a=y&c=z",
	),
},
{
	type => "action",
	comment => "matched rules: part K marks the unmatched link of a partial chain (guard)",
	conf => qq(
		SecRuleEngine On
		SecAuditEngine RelevantOnly
		SecAuditLogRelevantStatus xxx
		SecAuditLogParts ABHKZ
		SecAuditLog "$ENV{AUDIT_LOG}"
		SecRule ARGS:a "\@streq y" "id:500336,phase:2,pass,log,chain"
			SecRule ARGS:a "\@streq q"
		SecRule ARGS:c "\@streq z" "id:500337,phase:2,pass,log"
	),
	match_log => {
		audit => [ qr/-K--\nSecRule [^\n]*id:500336[^\n]*\n#SecRule "ARGS:a" "\@streq q"[^\n]*\n\nSecRule [^\n]*id:500337[^\n]*\n\n--[^\n]*-Z--/, 1 ],
	},
	match_response => { status => qr/^200$/ },
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?b=x&a=y&c=z",
	),
},
{
	type => "action",
	skip => ($HAVE_YAJL ? 0 : "needs a build with yajl"),
	comment => "matched rules: JSON part K lists a matched chain once",
	conf => qq(
		SecRuleEngine On
		SecAuditEngine RelevantOnly
		SecAuditLogRelevantStatus xxx
		SecAuditLogParts ABHKZ
		SecAuditLogFormat JSON
		SecAuditLog "$ENV{AUDIT_LOG}"
		SecRule ARGS "\@streq x" "id:500323,phase:2,pass,log,chain"
			SecRule ARGS "\@streq x" "t:none"
	),
	match_log => {
		audit => [ qr/"matched_rules":\[\{"chain":true,"rules":\[\{"actionset":\{[^{}]*"id":"500323"[^\[\]]*\},\{[^\[\]]*\}\],"full_chain_match":true\}\]\}/, 1 ],
	},
	match_response => { status => qr/^200$/ },
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?" . join("&", map { "a$_=x" } (1..150)) . "",
	),
},
{
	type => "action",
	skip => ($HAVE_YAJL ? 0 : "needs a build with yajl"),
	comment => "matched rules: JSON part K keeps the rule after a partial chain whose link has the same text as a matched link of another chain",
	conf => qq(
		SecRuleEngine On
		SecAuditEngine RelevantOnly
		SecAuditLogRelevantStatus xxx
		SecAuditLogParts ABHKZ
		SecAuditLogFormat JSON
		SecAuditLog "$ENV{AUDIT_LOG}"
		SecRule ARGS:b "\@streq x" "id:500333,phase:2,pass,log,chain"
			SecRule MATCHED_VAR "\@streq x"
		SecRule ARGS:a "\@streq y" "id:500334,phase:2,pass,log,chain"
			SecRule MATCHED_VAR "\@streq x"
		SecRule ARGS:c "\@streq z" "id:500335,phase:2,pass,log"
	),
	match_log => {
		audit => [ qr/"id":"500334"[^\[\]]*\},\{[^\[\]]*\}\],"full_chain_match":(?:true|false)\},\{"chain":false,"rules":\[\{"actionset":\{"id":"500335"/, 1 ],
	},
	match_response => { status => qr/^200$/ },
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?b=x&a=y&c=z",
	),
},
{
	type => "action",
	skip => ($HAVE_YAJL ? 0 : "needs a build with yajl"),
	comment => "matched rules: JSON part K marks a partial chain (guard)",
	conf => qq(
		SecRuleEngine On
		SecAuditEngine RelevantOnly
		SecAuditLogRelevantStatus xxx
		SecAuditLogParts ABHKZ
		SecAuditLogFormat JSON
		SecAuditLog "$ENV{AUDIT_LOG}"
		SecRule ARGS:a "\@streq y" "id:500338,phase:2,pass,log,chain"
			SecRule ARGS:a "\@streq q"
		SecRule ARGS:c "\@streq z" "id:500339,phase:2,pass,log"
	),
	match_log => {
		audit => [ qr/"id":"500338"[^\[\]]*\},\{[^\[\]]*"is_matched":false\}\],"full_chain_match":false\},\{"chain":false,"rules":\[\{"actionset":\{"id":"500339"/, 1 ],
	},
	match_response => { status => qr/^200$/ },
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?b=x&a=y&c=z",
	),
},
