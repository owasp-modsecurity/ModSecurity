### modsecurity.conf-recommended rule 200016: filename parameter inside a quoted part name
###
### Each test loads modsecurity.conf-recommended from the source tree (the
### shipped file, not a copy), switches the engine on, removes the other
### request body deny rules and adds reference rules that tell how
### ModSecurity read the part: REQBODY_ERROR -> 401, upload (FILES) -> 409,
### form field (ARGS_POST_NAMES) -> 406. Rule 200016 denies with 400.


{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: C0 normal upload passes",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_response => {
		status => qr/^409$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"f\"; filename=\"a.txt\"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: C1 normal field passes",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_response => {
		status => qr/^406$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"f\"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: C2 field name a;b passes",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_response => {
		status => qr/^406$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"a;b\"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: C3 field name a; b passes",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_response => {
		status => qr/^406$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"a; b\"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: C4 field name containing xfilename= passes",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_response => {
		status => qr/^406$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"xfilename=shell.php; \"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: C5 upload with a 255-byte filename passes",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_response => {
		status => qr/^409$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"f\"; filename=\"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.txt\"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: C6 field with a 200-byte name passes",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_response => {
		status => qr/^406$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"nnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnn\"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: C7 upload with filename and filename* passes",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_response => {
		status => qr/^409$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"f\"; filename=\"a.txt\"; filename*=UTF-8''a.txt\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: C8 upload with an escaped backslash at the end of the name passes",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_response => {
		status => qr/^409$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"a\\\\\"; filename=\"x.txt\"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: R0 filename= inside the quoted name is rejected",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_log => {
		error => [ qr/\[id "200016"\]/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"a; filename=shell.php; \"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: R1 filename= after a blank inside the quoted name is rejected",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_log => {
		error => [ qr/\[id "200016"\]/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"a filename=shell.php; \"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: R2 filename= without blanks inside the quoted name is rejected",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_log => {
		error => [ qr/\[id "200016"\]/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"a;filename=shell.php;\"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: R3 filename= at the end of the quoted name is rejected",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_log => {
		error => [ qr/\[id "200016"\]/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"a; filename=shell.php\"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: R4 filename*= inside the quoted name is rejected",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_log => {
		error => [ qr/\[id "200016"\]/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"a; filename*=UTF-8''shell.php; \"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: R5 upper-case FILENAME= inside the quoted name is rejected",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_log => {
		error => [ qr/\[id "200016"\]/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"a; FILENAME=shell.php; \"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: R7 filename= inside the quoted name before a real filename is rejected",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_log => {
		error => [ qr/\[id "200016"\]/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"a; filename=shell.php; \"; filename=\"x.txt\"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: R8 filename= after an escaped quote inside the quoted name is rejected",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_log => {
		error => [ qr/\[id "200016"\]/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"a\\\"; filename=shell.php; \"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: R10 filename= after a tab inside the quoted name is rejected",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_log => {
		error => [ qr/\[id "200016"\]/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"a;\tfilename=shell.php; \"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: R11 filename= inside a long quoted name is rejected",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_log => {
		error => [ qr/\[id "200016"\]/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"nnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnn; filename=shell.php; \"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: R12 filename= after a lone backslash and a blank inside the quoted name is rejected",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_log => {
		error => [ qr/\[id "200016"\]/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"a \\filename=shell.php; \"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: R13 filename= right after a lone backslash inside the quoted name is rejected",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_log => {
		error => [ qr/\[id "200016"\]/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"a\\filename=shell.php; \"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: C9 .NET upload of an 85-character Japanese file name (1204-byte header) passes",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			# 2c7f: .NET sends an RFC 2047 filename next to filename*, which sets
			# TX:MSC_MULTIPART_FILENAME_MISMATCH; the exclusion documented in
			# modsecurity.conf-recommended, placed after rule 200005.
			SecRuleUpdateTargetById 200005 "!TX:MSC_MULTIPART_FILENAME_MISMATCH"
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_response => {
		status => qr/^409$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"file\"; filename=\"=?utf-8?B?44GC44GE44GG44GI44GK44GL44GN44GP44GR44GT44GC44GE44GG44GI44GK44GL44GN44GP44GR44GT44GC44GE44GG44GI44GK44GL44GN44GP44GR44GT44GC44GE44GG44GI44GK44GL44GN44GP44GR44GT44GC44GE44GG44GI44GK44GL44GN44GP44GR44GT44GC44GE44GG44GI44GK44GL44GN44GP44GR44GT44GC44GE44GG44GI44GK44GL44GN44GP44GR44GT44GC44GE44GG44GI44GK44GL44GN44GP44GR44GT44GV44GX44GZ44Gb44GdLnR4dA==?=\"; filename*=utf-8''%E3%81%82%E3%81%84%E3%81%86%E3%81%88%E3%81%8A%E3%81%8B%E3%81%8D%E3%81%8F%E3%81%91%E3%81%93%E3%81%82%E3%81%84%E3%81%86%E3%81%88%E3%81%8A%E3%81%8B%E3%81%8D%E3%81%8F%E3%81%91%E3%81%93%E3%81%82%E3%81%84%E3%81%86%E3%81%88%E3%81%8A%E3%81%8B%E3%81%8D%E3%81%8F%E3%81%91%E3%81%93%E3%81%82%E3%81%84%E3%81%86%E3%81%88%E3%81%8A%E3%81%8B%E3%81%8D%E3%81%8F%E3%81%91%E3%81%93%E3%81%82%E3%81%84%E3%81%86%E3%81%88%E3%81%8A%E3%81%8B%E3%81%8D%E3%81%8F%E3%81%91%E3%81%93%E3%81%82%E3%81%84%E3%81%86%E3%81%88%E3%81%8A%E3%81%8B%E3%81%8D%E3%81%8F%E3%81%91%E3%81%93%E3%81%82%E3%81%84%E3%81%86%E3%81%88%E3%81%8A%E3%81%8B%E3%81%8D%E3%81%8F%E3%81%91%E3%81%93%E3%81%82%E3%81%84%E3%81%86%E3%81%88%E3%81%8A%E3%81%8B%E3%81%8D%E3%81%8F%E3%81%91%E3%81%93%E3%81%95%E3%81%97%E3%81%99%E3%81%9B%E3%81%9D.txt\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: C10 field with a 400-byte quoted name passes",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_response => {
		status => qr/^406$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"nnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnn\"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: R14 filename= inside a quoted name in a Content-Type part header is rejected",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_log => {
		error => [ qr/\[id "200016"\]/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"f\"; filename=\"a.txt\"\r\nContent-Type: text/plain; name=\"a; filename=shell.php; \"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},

{
	type => "misc",
	comment => "modsecurity.conf-recommended rule 200016: C11 field with a 600-byte quoted name passes",
	conf => sub {
		open(C, "<$ENV{DIST_ROOT}/modsecurity.conf-recommended") or die "$!\n";
		my $conf = join('', <C>);
		close C;
		$conf =~ s#^SecAuditLog .*$#SecAuditLog $ENV{AUDIT_LOG}#m;
		$conf =~ s#^SecTmpDir .*$#SecTmpDir $ENV{TEMP_DIR}#m;
		$conf =~ s#^SecDataDir .*$#SecDataDir $ENV{DATA_DIR}#m;
		$conf =~ s#^SecUnicodeMapFile unicode\.mapping#SecUnicodeMapFile $ENV{DIST_ROOT}/unicode.mapping#m;
		return $conf . qq(
			SecRuleEngine On
			SecAuditEngine Off
			SecRuleRemoveById 200002 200003 200004
			SecRule REQBODY_ERROR "!\@eq 0" "id:9500011,phase:2,deny,status:401"
			SecRule FILES "\@rx ." "id:9500012,phase:2,deny,status:409"
			SecRule ARGS_POST_NAMES "\@rx ." "id:9500013,phase:2,deny,status:406"
		);
	},
	match_response => {
		status => qr/^406$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XyZb),
		],
		"--XyZb\r\nContent-Disposition: form-data; name=\"nnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnnn\"\r\n\r\npayload-123\r\n--XyZb--\r\n",
	),
},
