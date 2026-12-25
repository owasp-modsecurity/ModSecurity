### RESPONSE_HEADERS:Content-Encoding of files stored encoded (AddEncoding)

{
	type => "misc",
	comment => "Content-Encoding of a file: control, no encoding, the body is inspected",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		SecRule RESPONSE_HEADERS:Content-Encoding "\@pm gzip br" "phase:4,pass,nolog,id:501000,skipAfter:END_BODY"
		SecRule RESPONSE_BODY "\@contains TEST" "phase:4,deny,status:403,log,id:501001"
		SecMarker END_BODY
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 4\)/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
		-content => qr/TEST/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "misc",
	comment => "Content-Encoding of a file: AddEncoding, the rules see the header",
	conf => qq(
		<IfModule !mod_mime.c>
			LoadModule mime_module $ENV{MODULES_DIR}/mod_mime.so
		</IfModule>
		TypesConfig /dev/null
		<Directory "$ENV{HTDOCS}">
			AddEncoding gzip .txt
		</Directory>
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		SecRule RESPONSE_HEADERS:Content-Encoding "\@pm gzip br" "phase:4,pass,nolog,id:501002,skipAfter:END_BODY"
		SecRule RESPONSE_BODY "\@contains TEST" "phase:4,deny,status:403,log,id:501003"
		SecMarker END_BODY
	),
	match_log => {
		-error => [ qr/Access denied/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/^TEST$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "misc",
	comment => "Content-Encoding of a file: AddEncoding after a per-directory RewriteRule",
	conf => qq(
		<IfModule !mod_mime.c>
			LoadModule mime_module $ENV{MODULES_DIR}/mod_mime.so
		</IfModule>
		TypesConfig /dev/null
		<IfModule !mod_rewrite.c>
			LoadModule rewrite_module $ENV{MODULES_DIR}/mod_rewrite.so
		</IfModule>
		<Directory "$ENV{HTDOCS}">
			AddEncoding gzip .txt
			RewriteEngine On
			RewriteRule ^pretty-url\$ /test.txt [L]
		</Directory>
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		SecRule RESPONSE_HEADERS:Content-Encoding "\@pm gzip br" "phase:4,pass,nolog,id:501004,skipAfter:END_BODY"
		SecRule RESPONSE_BODY "\@contains TEST" "phase:4,deny,status:403,log,id:501005"
		SecMarker END_BODY
	),
	match_log => {
		-error => [ qr/Access denied/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/^TEST$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/pretty-url",
	),
},
{
	type => "misc",
	comment => "Content-Encoding of a file: AddEncoding, phase 3",
	conf => qq(
		<IfModule !mod_mime.c>
			LoadModule mime_module $ENV{MODULES_DIR}/mod_mime.so
		</IfModule>
		TypesConfig /dev/null
		<Directory "$ENV{HTDOCS}">
			AddEncoding gzip .txt
		</Directory>
		SecRuleEngine On
		SecRule RESPONSE_HEADERS:Content-Encoding "\@streq gzip" "phase:3,deny,status:403,log,id:501020"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 3\)/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},

# The client chooses the extension: the body is still inspected
{
	type => "misc",
	comment => "Content-Encoding of a file: name chosen by the client in PATH_INFO",
	conf => qq(
		<IfModule !mod_mime.c>
			LoadModule mime_module $ENV{MODULES_DIR}/mod_mime.so
		</IfModule>
		TypesConfig /dev/null
		<Directory "$ENV{HTDOCS}">
			AddEncoding gzip .gz
			ModMimeUsePathInfo On
			AcceptPathInfo On
		</Directory>
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		SecRule RESPONSE_HEADERS:Content-Encoding "\@pm gzip br" "phase:4,pass,nolog,id:501006,skipAfter:END_BODY"
		SecRule RESPONSE_BODY "\@contains TEST" "phase:4,deny,status:403,log,id:501007"
		SecMarker END_BODY
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 4\)/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
		-content => qr/TEST/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt/x.gz",
	),
},
{
	type => "misc",
	comment => "Content-Encoding of a file: name chosen by the client in a proxied URL",
	conf => qq(
		<IfModule !mod_mime.c>
			LoadModule mime_module $ENV{MODULES_DIR}/mod_mime.so
		</IfModule>
		TypesConfig /dev/null
		AddEncoding gzip .gz
		<IfModule !mod_alias.c>
			LoadModule alias_module $ENV{MODULES_DIR}/mod_alias.so
		</IfModule>
		AliasMatch "^/backend/" "$ENV{HTDOCS}/test.txt"
		ProxyPass "/front/" "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/backend/"
		<Location "/backend/">
			SecRuleEngine Off
		</Location>
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		SecRule RESPONSE_HEADERS:Content-Encoding "\@pm gzip br" "phase:4,pass,nolog,id:501008,skipAfter:END_BODY"
		SecRule RESPONSE_BODY "\@contains TEST" "phase:4,deny,status:403,log,id:501009"
		SecMarker END_BODY
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 4\)/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
		-content => qr/TEST/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/front/x.gz",
	),
},
{
	type => "misc",
	comment => "Content-Encoding of a file: existing file, response from a proxied backend",
	conf => qq(
		<IfModule !mod_mime.c>
			LoadModule mime_module $ENV{MODULES_DIR}/mod_mime.so
		</IfModule>
		TypesConfig /dev/null
		<IfModule !mod_rewrite.c>
			LoadModule rewrite_module $ENV{MODULES_DIR}/mod_rewrite.so
		</IfModule>
		<Directory "$ENV{HTDOCS}">
			AddEncoding gzip .pdf
			RewriteEngine On
			RewriteRule ^test\.pdf\$ http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt [P]
		</Directory>
		<Location "/test.txt">
			SecRuleEngine Off
		</Location>
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain text/xml null
		SecRule RESPONSE_HEADERS:Content-Encoding "\@pm gzip br" "phase:4,pass,nolog,id:501030,skipAfter:END_BODY"
		SecRule RESPONSE_BODY "\@contains TEST" "phase:4,deny,status:403,log,id:501031"
		SecMarker END_BODY
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 4\)/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
		-content => qr/TEST/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.pdf",
	),
},
{
	type => "misc",
	comment => "Content-Encoding of a file: existing file, WebDAV PROPFIND",
	conf => qq(
		<IfModule !mod_mime.c>
			LoadModule mime_module $ENV{MODULES_DIR}/mod_mime.so
		</IfModule>
		TypesConfig /dev/null
		<IfModule !mod_dav.c>
			LoadModule dav_module $ENV{MODULES_DIR}/mod_dav.so
		</IfModule>
		<IfModule !mod_dav_fs.c>
			LoadModule dav_fs_module $ENV{MODULES_DIR}/mod_dav_fs.so
		</IfModule>
		DavLockDB "$ENV{TEMP_DIR}/davlock"
		<Directory "$ENV{HTDOCS}">
			AddEncoding gzip .txt
			Dav On
		</Directory>
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain text/xml null
		SecRule RESPONSE_HEADERS:Content-Encoding "\@pm gzip br" "phase:4,pass,nolog,id:501032,skipAfter:END_BODY"
		SecRule RESPONSE_BODY "\@contains multistatus" "phase:4,deny,status:403,log,id:501033"
		SecMarker END_BODY
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 4\)/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
		-content => qr/multistatus/,
	},
	request => new HTTP::Request(
		PROPFIND => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt", [ "Depth" => "0" ],
	),
},
{
	type => "misc",
	comment => "Content-Encoding of a file: name chosen by the client, handler without a file",
	conf => qq(
		<IfModule !mod_mime.c>
			LoadModule mime_module $ENV{MODULES_DIR}/mod_mime.so
		</IfModule>
		TypesConfig /dev/null
		<IfModule !mod_status.c>
			LoadModule status_module $ENV{MODULES_DIR}/mod_status.so
		</IfModule>
		<LocationMatch "^/status">
			AddEncoding gzip .gz
			SetHandler server-status
		</LocationMatch>
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecRule RESPONSE_HEADERS:Content-Encoding "\@pm gzip br" "phase:4,pass,nolog,id:501038,skipAfter:END_BODY"
		SecRule RESPONSE_BODY "\@contains Apache Status" "phase:4,deny,status:403,log,id:501039"
		SecMarker END_BODY
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 4\)/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
		-content => qr/Apache Status/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/status.gz",
	),
},
{
	type => "misc",
	comment => "Content-Encoding of a file: existing file, response generated by a handler",
	conf => qq(
		<IfModule !mod_mime.c>
			LoadModule mime_module $ENV{MODULES_DIR}/mod_mime.so
		</IfModule>
		TypesConfig /dev/null
		<IfModule !mod_status.c>
			LoadModule status_module $ENV{MODULES_DIR}/mod_status.so
		</IfModule>
		<LocationMatch "^/test\.pdf\$">
			AddEncoding gzip .pdf
			SetHandler server-status
		</LocationMatch>
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecRule RESPONSE_HEADERS:Content-Encoding "\@pm gzip br" "phase:4,pass,nolog,id:501040,skipAfter:END_BODY"
		SecRule RESPONSE_BODY "\@contains Apache Status" "phase:4,deny,status:403,log,id:501041"
		SecMarker END_BODY
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 4\)/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
		-content => qr/Apache Status/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.pdf",
	),
},
{
	type => "misc",
	comment => "Content-Encoding of a file: existing file, handler sends another file",
	conf => sub {
		my $script = "$ENV{TEMP_DIR}/sendfile.lua";
		open(my $fh, ">", $script) or die "Failed to create $script: $!";
		print $fh "function handle(r)\n  r.content_type = 'text/plain'\n  r:sendfile('$ENV{HTDOCS}/test.txt')\n  return apache2.OK\nend\n";
		close($fh);
		return qq(
		<IfModule !mod_mime.c>
			LoadModule mime_module $ENV{MODULES_DIR}/mod_mime.so
		</IfModule>
		TypesConfig /dev/null
		<IfModule !mod_lua.c>
			LoadModule lua_module $ENV{MODULES_DIR}/mod_lua.so
		</IfModule>
		<Directory "$ENV{HTDOCS}">
			AddEncoding gzip .pdf
		</Directory>
		LuaMapHandler "^/test\.pdf\$" "$script"
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		SecRule RESPONSE_HEADERS:Content-Encoding "\@pm gzip br" "phase:4,pass,nolog,id:501044,skipAfter:END_BODY"
		SecRule RESPONSE_BODY "\@contains TEST" "phase:4,deny,status:403,log,id:501045"
		SecMarker END_BODY
		);
	},
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 4\)/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
		-content => qr/TEST/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.pdf",
	),
},
{
	type => "misc",
	comment => "Content-Encoding of a file: existing file, handler adds content to the file",
	conf => sub {
		my $script = "$ENV{TEMP_DIR}/sendfile-append.lua";
		open(my $fh, ">", $script) or die "Failed to create $script: $!";
		print $fh "function handle(r)\n  r.content_type = 'text/plain'\n  r:sendfile(r.filename)\n  r:puts('TEST')\n  return apache2.OK\nend\n";
		close($fh);
		return qq(
		<IfModule !mod_mime.c>
			LoadModule mime_module $ENV{MODULES_DIR}/mod_mime.so
		</IfModule>
		TypesConfig /dev/null
		<IfModule !mod_lua.c>
			LoadModule lua_module $ENV{MODULES_DIR}/mod_lua.so
		</IfModule>
		<Directory "$ENV{HTDOCS}">
			AddEncoding gzip .pdf
		</Directory>
		LuaMapHandler "^/test\.pdf\$" "$script"
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		SecRule RESPONSE_HEADERS:Content-Encoding "\@pm gzip br" "phase:4,pass,nolog,id:501046,skipAfter:END_BODY"
		SecRule RESPONSE_BODY "\@contains TEST" "phase:4,deny,status:403,log,id:501047"
		SecMarker END_BODY
		);
	},
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 4\)/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
		-content => qr/TEST/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.pdf",
	),
},

# The rules see what httpd sends
{
	type => "misc",
	comment => "Content-Encoding of a file: MultiViews",
	conf => qq(
		<IfModule !mod_mime.c>
			LoadModule mime_module $ENV{MODULES_DIR}/mod_mime.so
		</IfModule>
		TypesConfig /dev/null
		<IfModule !mod_negotiation.c>
			LoadModule negotiation_module $ENV{MODULES_DIR}/mod_negotiation.so
		</IfModule>
		<Directory "$ENV{HTDOCS}">
			AddEncoding gzip .txt
			AddType text/plain .txt
			Options +MultiViews
		</Directory>
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain text/xml null
		SecRule RESPONSE_HEADERS:Content-Encoding "\@pm gzip br" "phase:4,pass,nolog,id:501034,skipAfter:END_BODY"
		SecRule RESPONSE_BODY "\@contains TEST" "phase:4,deny,status:403,log,id:501035"
		SecMarker END_BODY
	),
	match_log => {
		-error => [ qr/Access denied/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/^TEST$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test", [ "Accept-Encoding" => "gzip" ],
	),
},
{
	type => "misc",
	comment => "Content-Encoding of a file: no header with 304",
	conf => qq(
		<IfModule !mod_mime.c>
			LoadModule mime_module $ENV{MODULES_DIR}/mod_mime.so
		</IfModule>
		TypesConfig /dev/null
		<Directory "$ENV{HTDOCS}">
			AddEncoding gzip .txt
		</Directory>
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain text/xml null
		SecRule RESPONSE_HEADERS:Content-Encoding "." "phase:3,deny,status:403,log,id:501036"
	),
	match_log => {
		-error => [ qr/Access denied/, 1 ],
	},
	match_response => {
		status => qr/^304$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt", [ "If-None-Match" => "*" ],
	),
},
{
	type => "misc",
	comment => "Content-Encoding of a file: the header is seen once",
	conf => qq(
		<IfModule !mod_mime.c>
			LoadModule mime_module $ENV{MODULES_DIR}/mod_mime.so
		</IfModule>
		TypesConfig /dev/null
		<Directory "$ENV{HTDOCS}">
			AddEncoding gzip .txt
		</Directory>
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain text/xml null
		SecRule &RESPONSE_HEADERS:Content-Encoding "!\@eq 1" "phase:3,deny,status:403,log,id:501037"
	),
	match_log => {
		-error => [ qr/Access denied/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
{
	type => "misc",
	comment => "Content-Encoding of a file: POST request for the file",
	conf => qq(
		<IfModule !mod_mime.c>
			LoadModule mime_module $ENV{MODULES_DIR}/mod_mime.so
		</IfModule>
		TypesConfig /dev/null
		<Directory "$ENV{HTDOCS}">
			AddEncoding gzip .txt
		</Directory>
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/plain null
		SecRule RESPONSE_HEADERS:Content-Encoding "\@pm gzip br" "phase:4,pass,nolog,id:501042,skipAfter:END_BODY"
		SecRule RESPONSE_BODY "\@contains TEST" "phase:4,deny,status:403,log,id:501043"
		SecMarker END_BODY
	),
	match_log => {
		-error => [ qr/Access denied/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/^TEST$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt", [ "Content-Type" => "application/x-www-form-urlencoded" ], "a=1",
	),
},
