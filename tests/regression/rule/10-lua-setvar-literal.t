### Lua m.setvar() stores the value the script passes, as given

# Control: a value without special bytes
{
	type => "rule",
	comment => "m.setvar stores the value (control)",
	conf => qq(
		SecRuleEngine On
		SecRuleScript "setvar-literal.lua" "phase:2,pass,nolog"
		SecRule TX:stored "\@contains <script" "phase:2,deny,status:403,log,id:500970"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\).*\[id "500970"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?v=%3cscript%3ealert(1)",
	),
},
{
	type => "rule",
	comment => "m.setvar stores a value with a NUL byte whole",
	conf => qq(
		SecRuleEngine On
		SecRuleScript "setvar-literal.lua" "phase:2,pass,nolog"
		SecRule TX:stored "\@contains <script" "phase:2,deny,status:403,log,id:500971"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\).*\[id "500971"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?v=x%00%3cscript%3ealert(1)",
	),
},
{
	type => "rule",
	comment => "m.setvar stores a value starting with - as text, not as a counter change",
	conf => qq(
		SecRuleEngine On
		SecRuleScript "setvar-literal.lua" "phase:2,pass,nolog"
		SecRule TX:stored "\@contains <script" "phase:2,deny,status:403,log,id:500972"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\).*\[id "500972"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?v=-%3cscript%3ealert(1)",
	),
},
{
	type => "rule",
	comment => "m.setvar stores a value starting with + as text, not as a counter change",
	conf => qq(
		SecRuleEngine On
		SecAction "phase:2,pass,nolog,setvar:tx.stored=5,id:500973"
		SecRuleScript "setvar-literal.lua" "phase:2,pass,nolog"
		SecRule TX:stored "\@streq +7" "phase:2,deny,status:403,log,id:500974"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\).*\[id "500974"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?v=%2b7",
	),
},
{
	type => "rule",
	comment => "m.setvar does not expand macros in the value",
	conf => qq(
		SecRuleEngine On
		SecRuleScript "setvar-literal.lua" "phase:2,pass,nolog"
		SecRule TX:stored "\@contains <script" "phase:2,deny,status:403,log,id:500975"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\).*\[id "500975"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?v=%3c!--%25%7b--%3e%3cscript%3ealert(1)%3c!--%7d--%3e",
	),
},
{
	type => "rule",
	comment => "m.setvar stores a macro reference as text",
	conf => qq(
		SecRuleEngine On
		SecRuleScript "setvar-literal.lua" "phase:2,pass,nolog"
		SecRule TX:stored "\@rx ^%\\{REQUEST_HEADERS\\.Host\\}\$" "phase:2,deny,status:403,log,id:500977"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\).*\[id "500977"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?v=%25%7bREQUEST_HEADERS.Host%7d",
	),
},
{
	type => "rule",
	comment => "m.setvar stores a value with a NUL byte whole in a persistent collection",
	# A collection key of its own for every run: the data directory is not
	# cleaned between runs, so the next case must not find an older record.
	conf => sub {
		$main::lua_setvar_key = "lua_setvar_" . $$ . "_" . time();
		return qq(
		SecRuleEngine On
		SecDataDir "$ENV{DATA_DIR}"
		SecAction "phase:1,pass,nolog,initcol:ip=$main::lua_setvar_key,id:500978"
		SecRuleScript "setvar-literal.lua" "phase:2,pass,nolog"
		SecRule IP:stored "\@contains <script" "phase:2,deny,status:403,log,id:500979"
		);
	},
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\).*\[id "500979"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?v=-x%00%3cscript%3ealert(1)",
	),
},
{
	type => "rule",
	comment => "the value stored by the previous test survives in the persistent collection",
	conf => sub {
		return qq(
		SecRuleEngine On
		SecDataDir "$ENV{DATA_DIR}"
		SecAction "phase:1,pass,nolog,initcol:ip=$main::lua_setvar_key,id:500983"
		SecRule IP:stored "\@rx ^-x\\x00<script" "phase:2,deny,status:403,log,id:500984"
		);
	},
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\).*\[id "500984"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "rule",
	comment => "m.setvar names: no ! unset, a name with a NUL byte is refused",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecAction "phase:2,pass,nolog,setvar:tx.flag=1,id:500980"
		SecRuleScript "setvar-literal-name.lua" "phase:2,pass,nolog"
		SecRule &TX:flag "\@eq 0" "phase:2,deny,status:403,log,id:500981"
		SecRule &TX:nul "\@gt 0" "phase:2,deny,status:403,log,id:500982"
	),
	match_log => {
		debug => [ qr/m\.setvar: The variable name contains a NUL byte/, 1 ],
		-error => [ qr/Access denied/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
