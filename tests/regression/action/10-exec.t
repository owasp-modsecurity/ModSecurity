### exec

# ap_add_cgi_vars() in apache2_exec() runs a sub-request for PATH_INFO.
# When that sub-request logs an error, here the denied "/.htaccess",
# msr->r must not be left pointing at it after it is destroyed.
{
	type => "action",
	comment => "exec twice in phase 2 with PATH_INFO denied by the server",
	conf => qq(
		<Files ".ht*">
			Require all denied
		</Files>
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecAction "phase:2,id:500101,pass,nolog,exec:/bin/echo"
		SecAction "phase:2,id:500102,pass,nolog,exec:/bin/echo"
	),
	match_log => {
		debug => [ qr/Exec: First line from script output.*Exec: First line from script output/s, 1 ],
		# Log lines written through a stale msr->r carry the sub-request's URI
		-debug => [ qr/\]\[\/\.htaccess\]\[\d\]/, 1 ],
	},
	match_response => {
		status => qr/^404$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/nonexistent/.htaccess",
	),
},
{
	type => "action",
	comment => "exec twice in phase 3 with PATH_INFO denied by the server",
	conf => qq(
		<Files ".ht*">
			Require all denied
		</Files>
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecAction "phase:3,id:500103,pass,nolog,exec:/bin/echo"
		SecAction "phase:3,id:500104,pass,nolog,exec:/bin/echo"
	),
	match_log => {
		debug => [ qr/Exec: First line from script output.*Exec: First line from script output/s, 1 ],
		# Log lines written through a stale msr->r carry the sub-request's URI
		-debug => [ qr/\]\[\/\.htaccess\]\[\d\]/, 1 ],
	},
	match_response => {
		status => qr/^404$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/nonexistent/.htaccess",
	),
},
