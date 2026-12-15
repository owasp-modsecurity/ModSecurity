### exec

# ap_add_cgi_vars() in apache2_exec() runs a sub-request for PATH_INFO.
# When that sub-request logs something, for example the denied "/.htaccess",
# msr->r must not be left pointing at it after it is destroyed.
# apache2_exec() is used by the exec action and by @inspectFile with a
# shell script; the cases below cover both.
{
	type => "action",
	comment => "exec twice in phase 2 with PATH_INFO denied by the server",
	conf => qq(
		<Files ".ht*">
			<IfVersion >= 2.4>
				Require all denied
			</IfVersion>
			<IfVersion < 2.4>
				<IfModule mod_authz_host.c>
					Order allow,deny
					Deny from all
				</IfModule>
			</IfVersion>
		</Files>
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecAction "phase:2,id:500901,pass,nolog,exec:/bin/echo"
		SecAction "phase:2,id:500902,pass,nolog,exec:/bin/echo"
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
			<IfVersion >= 2.4>
				Require all denied
			</IfVersion>
			<IfVersion < 2.4>
				<IfModule mod_authz_host.c>
					Order allow,deny
					Deny from all
				</IfModule>
			</IfVersion>
		</Files>
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecAction "phase:3,id:500903,pass,nolog,exec:/bin/echo"
		SecAction "phase:3,id:500904,pass,nolog,exec:/bin/echo"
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
	comment => "\@inspectFile on FILES_TMPNAMES with two uploaded files, PATH_INFO denied by the server",
	conf => qq(
		<Files ".ht*">
			<IfVersion >= 2.4>
				Require all denied
			</IfVersion>
			<IfVersion < 2.4>
				<IfModule mod_authz_host.c>
					Order allow,deny
					Deny from all
				</IfModule>
			</IfVersion>
		</Files>
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecTmpDir "$ENV{TEMP_DIR}"
		SecTmpSaveUploadedFiles On
		SecRule FILES_TMPNAMES "\@inspectFile /bin/echo" "phase:2,id:500905,pass,nolog"
	),
	match_log => {
		debug => [ qr/Executing \/bin\/echo to inspect .*Exec: First line from script output.*Executing \/bin\/echo to inspect .*Exec: First line from script output/s, 1 ],
		# Log lines written through a stale msr->r carry the sub-request's URI
		-debug => [ qr/\]\[\/\.htaccess\]\[\d\]/, 1 ],
	},
	match_response => {
		status => qr/^404$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/nonexistent/.htaccess",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
		normalize_raw_request_data(
			q(
				--0000
				Content-Disposition: form-data; name="name"

				value
				--0000
				Content-Disposition: form-data; name="file1"; filename="file1.txt"
				Content-Type: text/plain

				FILEDATA1
				--0000
				Content-Disposition: form-data; name="file2"; filename="file2.txt"
				Content-Type: text/plain

				FILEDATA2
				--0000--
			),
		),
	),
},
{
	type => "action",
	comment => "\@inspectFile on FILES_TMPNAMES in two rules, PATH_INFO denied by the server",
	conf => qq(
		<Files ".ht*">
			<IfVersion >= 2.4>
				Require all denied
			</IfVersion>
			<IfVersion < 2.4>
				<IfModule mod_authz_host.c>
					Order allow,deny
					Deny from all
				</IfModule>
			</IfVersion>
		</Files>
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecTmpDir "$ENV{TEMP_DIR}"
		SecTmpSaveUploadedFiles On
		SecRule FILES_TMPNAMES "\@inspectFile /bin/echo" "phase:2,id:500906,pass,nolog"
		SecRule FILES_TMPNAMES "\@inspectFile /bin/echo" "phase:2,id:500907,pass,nolog"
	),
	match_log => {
		debug => [ qr/Executing \/bin\/echo to inspect .*Exec: First line from script output.*Executing \/bin\/echo to inspect .*Exec: First line from script output/s, 1 ],
		# Log lines written through a stale msr->r carry the sub-request's URI
		-debug => [ qr/\]\[\/\.htaccess\]\[\d\]/, 1 ],
	},
	match_response => {
		status => qr/^404$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/nonexistent/.htaccess",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
		normalize_raw_request_data(
			q(
				--0000
				Content-Disposition: form-data; name="name"

				value
				--0000
				Content-Disposition: form-data; name="file1"; filename="file1.txt"
				Content-Type: text/plain

				FILEDATA1
				--0000--
			),
		),
	),
},
{
	type => "action",
	comment => "exec twice in phase 2, PATH_INFO file with its own <Files> section",
	conf => qq(
		<Files "foo.txt">
			<IfVersion >= 2.4>
				Require all granted
			</IfVersion>
			<IfVersion < 2.4>
				<IfModule mod_authz_host.c>
					Order allow,deny
					Allow from all
				</IfModule>
			</IfVersion>
		</Files>
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecAction "phase:2,id:500908,pass,nolog,exec:/bin/echo"
		SecAction "phase:2,id:500909,pass,nolog,exec:/bin/echo"
	),
	match_log => {
		debug => [ qr/Exec: First line from script output.*Exec: First line from script output/s, 1 ],
		# Log lines written through a stale msr->r carry the sub-request's URI
		-debug => [ qr/\]\[\/foo\.txt\]\[\d\]/, 1 ],
	},
	match_response => {
		status => qr/^404$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/nonexistent/foo.txt",
	),
},
