### @ipMatch and @ipMatchFromFile: a value that is not an IP address is a
### non-match, not an operator error. An error abandoned the rule: its later
### targets were not checked and a negated rule did not fire.

# a blocklist on a forwarding header and the peer address: the peer address
# (the test client, on the loopback) is still checked after the header
{
	type => "misc",
	comment => "ipMatch (X-Forwarded-For: unknown, REMOTE_ADDR still checked)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_HEADERS:X-Forwarded-For|REMOTE_ADDR "\@ipMatch 127.0.0.1,::1" "id:500409,phase:1,deny,status:403,log"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)\. IPmatch: "(?:127\.0\.0\.1|::1)" matched at REMOTE_ADDR\./, 1 ],
		-error => [ qr/Rule processing failed|bad IPv4 specification/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"X-Forwarded-For" => "unknown",
		],
	),
},
{
	type => "misc",
	comment => "ipMatch (X-Forwarded-For with two addresses, REMOTE_ADDR still checked)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_HEADERS:X-Forwarded-For|REMOTE_ADDR "\@ipMatch 127.0.0.1,::1" "id:500410,phase:1,deny,status:403,log"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)\. IPmatch: "(?:127\.0\.0\.1|::1)" matched at REMOTE_ADDR\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"X-Forwarded-For" => "8.8.8.8, 9.9.9.9",
		],
	),
},
# a negated allow-list fires for a value that is not an address
{
	type => "misc",
	comment => "!ipMatch (allow-list, value is not an address)",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:ip "!\@ipMatch 10.0.0.0/8" "id:500411,phase:1,deny,status:403,log"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)\. Match of "ipMatch 10\.0\.0\.0\/8" against "ARGS:ip" required\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=unknown",
	),
},
# a NUL byte: the value is not an address, but a backend that reads it as a C
# string sees the address before it; the rule fires in both directions,
# whatever the list holds
{
	type => "misc",
	comment => "!ipMatch (allow-list, listed address followed by a NUL byte)",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:ip "!\@ipMatch 10.0.0.0/8" "id:500412,phase:1,deny,status:403,log"
	),
	match_log => {
		error => [ qr/IPmatch: bad IP specification at ARGS:ip \(NUL byte\), not an address\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=10.0.0.1%00x",
	),
},
{
	type => "misc",
	comment => "ipMatch (blocklist, listed address followed by a NUL byte)",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:ip "\@ipMatch 10.0.0.0/8" "id:500413,phase:1,deny,status:403,log"
	),
	match_log => {
		error => [ qr/IPmatch: bad IP specification at ARGS:ip \(NUL byte\), not an address\..*Access denied with code 403 \(phase 1\)\. IPmatch: "10\.0\.0\.1" matched at ARGS:ip\./s, 1 ],
		-error => [ qr/Rule processing failed/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=10.0.0.1%00x",
	),
},
{
	type => "misc",
	comment => "ipMatch (blocklist, unlisted address followed by a NUL byte)",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:ip "\@ipMatch 10.0.0.0/8" "id:500418,phase:1,deny,status:403,log"
	),
	match_log => {
		error => [ qr/IPmatch: bad IP specification at ARGS:ip \(NUL byte\), not an address\./, 1 ],
		-error => [ qr/Access denied/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=192.168.0.1%00x",
	),
},
{
	type => "misc",
	comment => "ipMatchFromFile (X-Forwarded-For: unknown, REMOTE_ADDR still checked)",
	conf => sub {
		open(my $fh, ">", "$ENV{TEMP_DIR}/ipmatch-list.txt") or die $!;
		print $fh "127.0.0.1\n::1\n";
		close($fh);
		return qq(
			SecRuleEngine On
			SecDebugLog $ENV{DEBUG_LOG}
			SecDebugLogLevel 4
			SecRule REQUEST_HEADERS:X-Forwarded-For|REMOTE_ADDR "\@ipMatchFromFile $ENV{TEMP_DIR}/ipmatch-list.txt" "id:500414,phase:1,deny,status:403,log"
		);
	},
	match_log => {
		debug => [ qr/\[4\] IPmatch: bad IPv4 specification "unknown"\./, 1 ],
		error => [ qr/Access denied with code 403 \(phase 1\)\. IPmatchFromFile: "(?:127\.0\.0\.1|::1)" matched at REMOTE_ADDR\./, 1 ],
		-error => [ qr/bad IPv4 specification/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"X-Forwarded-For" => "unknown",
		],
	),
},
{
	type => "misc",
	comment => "ipMatchFromFile (blocklist, listed address followed by a NUL byte)",
	conf => sub {
		open(my $fh, ">", "$ENV{TEMP_DIR}/ipmatch-list.txt") or die $!;
		print $fh "10.0.0.0/8\n";
		close($fh);
		return qq(
			SecRuleEngine On
			SecRule ARGS:ip "\@ipMatchFromFile $ENV{TEMP_DIR}/ipmatch-list.txt" "id:500419,phase:1,deny,status:403,log"
		);
	},
	match_log => {
		error => [ qr/IPmatchFromFile: bad IP specification at ARGS:ip \(NUL byte\), not an address\..*Access denied with code 403 \(phase 1\)\. IPmatchFromFile: "10\.0\.0\.1" matched at ARGS:ip\./s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=10.0.0.1%00x",
	),
},
{
	type => "misc",
	comment => "!ipMatchFromFile (allow-list, listed address followed by a NUL byte)",
	conf => sub {
		open(my $fh, ">", "$ENV{TEMP_DIR}/ipmatch-list.txt") or die $!;
		print $fh "10.0.0.0/8\n";
		close($fh);
		return qq(
			SecRuleEngine On
			SecRule ARGS:ip "!\@ipMatchFromFile $ENV{TEMP_DIR}/ipmatch-list.txt" "id:500420,phase:1,deny,status:403,log"
		);
	},
	match_log => {
		error => [ qr/IPmatchFromFile: bad IP specification at ARGS:ip \(NUL byte\), not an address\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=10.0.0.1%00x",
	),
},
{
	type => "misc",
	comment => "ipMatchFromFile (blocklist, unlisted address followed by a NUL byte)",
	conf => sub {
		open(my $fh, ">", "$ENV{TEMP_DIR}/ipmatch-list.txt") or die $!;
		print $fh "10.0.0.0/8\n";
		close($fh);
		return qq(
			SecRuleEngine On
			SecRule ARGS:ip "\@ipMatchFromFile $ENV{TEMP_DIR}/ipmatch-list.txt" "id:500430,phase:1,deny,status:403,log"
		);
	},
	match_log => {
		error => [ qr/IPmatchFromFile: bad IP specification at ARGS:ip \(NUL byte\), not an address\./, 1 ],
		-error => [ qr/Access denied/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=192.168.0.1%00x",
	),
},
# a rule that relaxes inspection for listed addresses: a NUL byte without a
# listed address before it does not fire it
{
	type => "misc",
	comment => "ipMatch (relaxing rule, NUL byte without a listed address)",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:partner_ip "\@ipMatch 10.0.0.0/8" "id:500431,phase:1,pass,nolog,ctl:ruleRemoveById=500432"
		SecRule ARGS:q "\@streq attack" "id:500432,phase:1,deny,status:403,log"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)\. String match "attack" at ARGS:q\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?partner_ip=x%00&q=attack",
	),
},
# a value that is not an address is logged at level 4: it does not make the
# transaction relevant for SecAuditEngine RelevantOnly
{
	type => "misc",
	comment => "ipMatch (X-Forwarded-For: unknown, no audit log record with RelevantOnly)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecAuditEngine RelevantOnly
		SecAuditLogRelevantStatus "^5"
		SecAuditLogParts ABHZ
		SecAuditLog $ENV{AUDIT_LOG}
		SecRule REQUEST_HEADERS:X-Forwarded-For "\@ipMatch 10.0.0.0/8" "id:500429,phase:1,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/\[4\] IPmatch: bad IPv4 specification "unknown"\./, 1 ],
		-audit => [ qr/-A--/, 1 ],
		-error => [ qr/bad IPv4 specification/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"X-Forwarded-For" => "unknown",
		],
	),
},
# an IPv6 address with a zone id (RFC 4007), as REMOTE_ADDR of a link-local
# client: the address is compared without the zone id
{
	type => "misc",
	comment => "ipMatch (IPv6 address with a zone id, listed)",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:ip "\@ipMatch fe80::/10" "id:500421,phase:1,deny,status:403,log"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)\. IPmatch: "fe80::1%eth0" matched at ARGS:ip\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=fe80::1%25eth0",
	),
},
{
	type => "misc",
	comment => "!ipMatch (allow-list, IPv6 address with a zone id, listed)",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:ip "!\@ipMatch fe80::/10" "id:500422,phase:1,deny,status:403,log"
	),
	match_log => {
		-error => [ qr/Access denied|bad IPv6 specification/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=fe80::1%25eth0",
	),
},
# only a short interface name or number after an IPv6 address is a zone id;
# anything else leaves the value as it is (not an address, a non-match)
{
	type => "misc",
	comment => "ipMatch (zone id with a line feed and a quote is not a zone id)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecAuditEngine RelevantOnly
		SecAuditLogParts ABHZ
		SecAuditLog $ENV{AUDIT_LOG}
		SecRule ARGS:ip "\@ipMatch fe80::/10" "id:500423,phase:1,deny,status:403,log"
	),
	match_log => {
		-audit => [ qr/IPmatch: ".*" matched at ARGS:ip/, 1 ],
		-debug => [ qr/IPmatch: ".*" matched at ARGS:ip/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=fe80::1%25x%22%0aMessage:%20forged",
	),
},
{
	type => "misc",
	comment => "!ipMatch (allow-list, '%' before the first ':' is not a zone id)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecAuditEngine RelevantOnly
		SecAuditLogParts ABHZ
		SecAuditLog $ENV{AUDIT_LOG}
		SecRule ARGS:ip "!\@ipMatch 10.0.0.0/8" "id:500424,phase:1,deny,status:403,log"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=10.0.0.1%25eth0:1",
	),
},
{
	type => "misc",
	comment => "!ipMatch (allow-list, zone id after an IPv4 address is not a zone id)",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:ip "!\@ipMatch 10.0.0.0/8" "id:500428,phase:1,deny,status:403,log"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=10.0.0.1%25eth0",
	),
},
{
	type => "misc",
	comment => "ipMatch (zone id of 15 characters)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecAuditEngine RelevantOnly
		SecAuditLogParts ABHZ
		SecAuditLog $ENV{AUDIT_LOG}
		SecRule ARGS:ip "\@ipMatch fe80::/10" "id:500425,phase:1,deny,status:403,log"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=fe80::1%25aaaaaaaaaaaaaaa",
	),
},
{
	type => "misc",
	comment => "ipMatch (zone id of 16 characters is not a zone id)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecAuditEngine RelevantOnly
		SecAuditLogParts ABHZ
		SecAuditLog $ENV{AUDIT_LOG}
		SecRule ARGS:ip "\@ipMatch fe80::/10" "id:500426,phase:1,deny,status:403,log"
	),
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=fe80::1%25aaaaaaaaaaaaaaaa",
	),
},
{
	type => "misc",
	comment => "ipMatch (address part too long for an address, with a zone id)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecAuditEngine RelevantOnly
		SecAuditLogParts ABHZ
		SecAuditLog $ENV{AUDIT_LOG}
		SecRule ARGS:ip "\@ipMatch fe80::/10" "id:500427,phase:1,deny,status:403,log"
	),
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=fe80::0000000000000000000000000000000000000000000000000000000000001%25eth0",
	),
},
