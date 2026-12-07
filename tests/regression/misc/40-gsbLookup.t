### gsbLookup.

# The database is written by the test: entries are "+<md5 of the URL>"
# (or "-<md5>" to remove an entry), tab-separated, as gsb_db_create()
# expects.

# The negative tests also check the debug log, so that they fail if
# \@gsbLookup did not extract and look up the URL at all.
{
	type => "misc",
	comment => "gsbLookup (listed URL in ARGS)",
	conf => sub {
		# imported at compile time, so md5_hex() is also available to
		# the later tests of this file
		use Digest::MD5 qw(md5_hex);
		open(my $db, ">", "$ENV{TEMP_DIR}/gsb.db") or die $!;
		print $db "+" . md5_hex("malware.example/files/") . "\t+" . md5_hex("phishing.example/");
		close($db);
		return qq(
			SecRuleEngine On
			SecDebugLog $ENV{DEBUG_LOG}
			SecDebugLogLevel 4
			SecGsbLookupDB $ENV{TEMP_DIR}/gsb.db
			SecRule ARGS "\@gsbLookup [a-z0-9\\.\\-/]+" "id:100002,phase:2,deny,status:403,msg:'listed url'"
		);
	},
	match_log => {
		debug => [ qr/GSB: Successfully extracted url: malware\.example\/files\/[^\n]*\n.*?Rule returned 1\./s, 1 ],
		error => [ qr/Access denied with code 403 \(phase 2\)\. Gsb lookup for "malware\.example\/files\/" succeeded\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?u=malware.example/files/",
	),
},
# the last entry of the file is not followed by a separator
{
	type => "misc",
	comment => "gsbLookup (listed URL, last entry of the file)",
	conf => sub {
		open(my $db, ">", "$ENV{TEMP_DIR}/gsb.db") or die $!;
		print $db "+" . md5_hex("malware.example/files/") . "\t+" . md5_hex("phishing.example/");
		close($db);
		return qq(
			SecRuleEngine On
			SecGsbLookupDB $ENV{TEMP_DIR}/gsb.db
			SecRule ARGS "\@gsbLookup [a-z0-9\\.\\-/]+" "id:100002,phase:2,deny,status:403,msg:'listed url'"
		);
	},
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\)\. Gsb lookup for "phishing\.example\/" succeeded\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?u=phishing.example/",
	),
},
{
	type => "misc",
	comment => "gsbLookup (unlisted URL in ARGS)",
	conf => sub {
		open(my $db, ">", "$ENV{TEMP_DIR}/gsb.db") or die $!;
		print $db "+" . md5_hex("malware.example/files/") . "\t+" . md5_hex("phishing.example/");
		close($db);
		return qq(
			SecRuleEngine On
			SecDebugLog $ENV{DEBUG_LOG}
			SecDebugLogLevel 4
			SecGsbLookupDB $ENV{TEMP_DIR}/gsb.db
			SecRule ARGS "\@gsbLookup [a-z0-9\\.\\-/]+" "id:100002,phase:2,deny,status:403,msg:'listed url'"
		);
	},
	match_log => {
		debug => [ qr/GSB: Successfully extracted url: harmless\.example\/[^\n]*\n.*?Rule returned 0\./s, 1 ],
		-error => [ qr/Access denied/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?u=harmless.example/",
	),
},
# a "-" entry removes an earlier "+" entry
{
	type => "misc",
	comment => "gsbLookup (URL removed by a later entry)",
	conf => sub {
		open(my $db, ">", "$ENV{TEMP_DIR}/gsb.db") or die $!;
		print $db "+" . md5_hex("malware.example/files/") . "\t+" . md5_hex("phishing.example/") . "\t-" . md5_hex("malware.example/files/");
		close($db);
		return qq(
			SecRuleEngine On
			SecDebugLog $ENV{DEBUG_LOG}
			SecDebugLogLevel 4
			SecGsbLookupDB $ENV{TEMP_DIR}/gsb.db
			SecRule ARGS "\@gsbLookup [a-z0-9\\.\\-/]+" "id:100002,phase:2,deny,status:403,msg:'listed url'"
		);
	},
	match_log => {
		debug => [ qr/GSB: Successfully extracted url: malware\.example\/files\/[^\n]*\n.*?Rule returned 0\./s, 1 ],
		-error => [ qr/Access denied/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?u=malware.example/files/",
	),
},
# an empty database file loads and matches nothing
{
	type => "misc",
	comment => "gsbLookup (empty database)",
	conf => sub {
		open(my $db, ">", "$ENV{TEMP_DIR}/gsb.db") or die $!;
		close($db);
		return qq(
			SecRuleEngine On
			SecDebugLog $ENV{DEBUG_LOG}
			SecDebugLogLevel 4
			SecGsbLookupDB $ENV{TEMP_DIR}/gsb.db
			SecRule ARGS "\@gsbLookup [a-z0-9\\.\\-/]+" "id:100002,phase:2,deny,status:403,msg:'listed url'"
		);
	},
	match_log => {
		debug => [ qr/GSB: Successfully extracted url: malware\.example\/files\/[^\n]*\n.*?Rule returned 0\./s, 1 ],
		-error => [ qr/Access denied/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?u=malware.example/files/",
	),
},
# a larger list, with more configuration loaded after it (if the file
# buffer were freed after loading, this configuration could reuse its memory)
{
	type => "misc",
	comment => "gsbLookup (listed URL in a 5000-entry database)",
	conf => sub {
		open(my $db, ">", "$ENV{TEMP_DIR}/gsb.db") or die $!;
		print $db join("\t", map { "+" . md5_hex("host$_.example/") } (0 .. 4999));
		close($db);
		my $rules = join("\n", map { "SecRule ARGS:x$_ \"\@rx ^never-matches-$_\$\" \"id:" . (200000 + $_) . ",phase:2,pass,nolog\"" } (0 .. 999));
		return qq(
			SecRuleEngine On
			SecGsbLookupDB $ENV{TEMP_DIR}/gsb.db
			$rules
			SecRule ARGS "\@gsbLookup [a-z0-9\\.\\-/]+" "id:100002,phase:2,deny,status:403,msg:'listed url'"
		);
	},
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\)\. Gsb lookup for "host4321\.example\/" succeeded\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?u=host4321.example/",
	),
},
# a "+" entry removed by a later "-" entry leaves an empty table, which is
# valid: no startup warning (the harness fails a case on any startup output)
{
	type => "misc",
	comment => "gsbLookup (all entries removed, no startup warning)",
	conf => sub {
		open(my $db, ">", "$ENV{TEMP_DIR}/gsb.db") or die $!;
		print $db "+" . md5_hex("malware.example/files/") . "\t-" . md5_hex("malware.example/files/");
		close($db);
		return qq(
			SecRuleEngine On
			SecDebugLog $ENV{DEBUG_LOG}
			SecDebugLogLevel 4
			SecGsbLookupDB $ENV{TEMP_DIR}/gsb.db
			SecRule ARGS "\@gsbLookup [a-z0-9\\.\\-/]+" "id:100002,phase:2,deny,status:403,msg:'listed url'"
		);
	},
	match_log => {
		debug => [ qr/GSB: Successfully extracted url: malware\.example\/files\/[^\n]*\n.*?Rule returned 0\./s, 1 ],
		-error => [ qr/Access denied|gsb database/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html?u=malware.example/files/",
	),
},
