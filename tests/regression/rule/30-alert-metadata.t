### Alert metadata (msg, logdata, tag): memory use and logdata truncation

# The metadata is built again for every alert. Here TX:0 is left holding
# the last argument (20000 bytes, each of them escaped to four in the log)
# while the chained rule raises one alert for each of the 150 short
# arguments. Building the metadata must not make the transaction keep
# memory in proportion to the number of alerts times the expanded value.
# The peak RSS of the httpd children is read from /proc (Linux only; the
# check is skipped, with a message, where it cannot be read). Builds with
# AddressSanitizer keep freed memory and can exceed the limit. The limit is 80 MB: a few tens
# of MB are normal, the cost per alert adds up to well over 100 MB.
{
	type => "rule",
	comment => "alert metadata: memory with a long macro value (log)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 3
		SecRule ARGS "\@rx ^x.*" "id:500300,phase:2,pass,log,capture,msg:'%{TX.0}',logdata:'%{TX.0}',tag:'%{TX.0}',chain"
			SecRule MATCHED_VARS "\@rx ^x\$" "t:none"
	),
	match_log => {
		error => [ qr/\[id "500300"\]/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	test => sub {
		# Largest peak RSS of the httpd children (Linux /proc only)
		open(my $pf, "<", "$ENV{LOGS_DIR}/httpd.pid") or do { msg("RSS check skipped: no httpd.pid"); return 0 };
		my ($pid) = <$pf> =~ /(\d+)/;
		close($pf);
		my $peak_kb = 0;
		for my $stat (glob("/proc/[0-9]*/stat")) {
			open(my $fh, "<", $stat) or next;
			my ($ppid) = <$fh> =~ /\)\s+\S+\s+(\d+)/;
			close($fh);
			next unless (defined $ppid and defined $pid and $ppid == $pid);
			(my $status = $stat) =~ s/stat$/status/;
			open($fh, "<", $status) or next;
			my ($kb) = join("", <$fh>) =~ /VmHWM:\s+(\d+) kB/;
			close($fh);
			$peak_kb = $kb if (defined $kb and $kb > $peak_kb);
		}
		unless ($peak_kb) {
			msg("RSS check skipped: no peak RSS found for the children of httpd");
			return 0;
		}
		return 0 if ($peak_kb < 81920);

		msg("Peak RSS of an httpd child is $peak_kb kB (limit 81920 kB)");
		return 1;
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		("a=x&" x 150) . "z=x" . ("\x80" x 20000),
	),
},
# The same with nolog,auditlog (300 alerts): the message is kept for the
# audit log only, with the tag in full.
{
	type => "rule",
	comment => "alert metadata: memory with a long macro value (nolog,auditlog)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecAuditEngine RelevantOnly
		SecAuditLog $ENV{AUDIT_LOG}
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 3
		SecRule ARGS "\@rx ^x.*" "id:500301,phase:2,pass,nolog,auditlog,capture,msg:'short',logdata:'%{TX.0}',tag:'%{TX.0}',chain"
			SecRule MATCHED_VARS "\@rx ^x\$" "t:none"
	),
	match_log => {
		audit => [ qr/\[id "500301"\]/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	test => sub {
		# Largest peak RSS of the httpd children (Linux /proc only)
		open(my $pf, "<", "$ENV{LOGS_DIR}/httpd.pid") or do { msg("RSS check skipped: no httpd.pid"); return 0 };
		my ($pid) = <$pf> =~ /(\d+)/;
		close($pf);
		my $peak_kb = 0;
		for my $stat (glob("/proc/[0-9]*/stat")) {
			open(my $fh, "<", $stat) or next;
			my ($ppid) = <$fh> =~ /\)\s+\S+\s+(\d+)/;
			close($fh);
			next unless (defined $ppid and defined $pid and $ppid == $pid);
			(my $status = $stat) =~ s/stat$/status/;
			open($fh, "<", $status) or next;
			my ($kb) = join("", <$fh>) =~ /VmHWM:\s+(\d+) kB/;
			close($fh);
			$peak_kb = $kb if (defined $kb and $kb > $peak_kb);
		}
		unless ($peak_kb) {
			msg("RSS check skipped: no peak RSS found for the children of httpd");
			return 0;
		}
		return 0 if ($peak_kb < 81920);

		msg("Peak RSS of an httpd child is $peak_kb kB (limit 81920 kB)");
		return 1;
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		("a=x&" x 300) . "z=x" . ("\x80" x 20000),
	),
},

# Many alerts whose logdata expands to 100 KB of bytes that need no
# escaping: only the expanded value itself is at stake.
{
	type => "rule",
	comment => "alert metadata: memory with a long macro value (logdata only)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyNoFilesLimit 1048576
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 3
		SecRule ARGS "\@rx ^x.*" "id:500303,phase:2,pass,log,capture,msg:'short',logdata:'%{TX.0}',chain"
			SecRule MATCHED_VARS "\@rx ^x\$" "t:none"
	),
	match_log => {
		error => [ qr/\[id "500303"\]/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	test => sub {
		# Largest peak RSS of the httpd children (Linux /proc only)
		open(my $pf, "<", "$ENV{LOGS_DIR}/httpd.pid") or do { msg("RSS check skipped: no httpd.pid"); return 0 };
		my ($pid) = <$pf> =~ /(\d+)/;
		close($pf);
		my $peak_kb = 0;
		for my $stat (glob("/proc/[0-9]*/stat")) {
			open(my $fh, "<", $stat) or next;
			my ($ppid) = <$fh> =~ /\)\s+\S+\s+(\d+)/;
			close($fh);
			next unless (defined $ppid and defined $pid and $ppid == $pid);
			(my $status = $stat) =~ s/stat$/status/;
			open($fh, "<", $status) or next;
			my ($kb) = join("", <$fh>) =~ /VmHWM:\s+(\d+) kB/;
			close($fh);
			$peak_kb = $kb if (defined $kb and $kb > $peak_kb);
		}
		unless ($peak_kb) {
			msg("RSS check skipped: no peak RSS found for the children of httpd");
			return 0;
		}
		return 0 if ($peak_kb < 81920);

		msg("Peak RSS of an httpd child is $peak_kb kB (limit 81920 kB)");
		return 1;
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		("a=x&" x 950) . "z=x" . ("y" x 100000),
	),
},

# One alert whose logdata expands to 8 MB: only the part that is logged
# needs to be escaped.
{
	type => "rule",
	comment => "alert metadata: memory with one long logdata value",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyLimit 2097152
		SecRequestBodyNoFilesLimit 2097152
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 3
		SecRule ARGS:z "\@rx ^x" "id:500302,phase:2,pass,log,logdata:'%{MATCHED_VAR}%{MATCHED_VAR}%{MATCHED_VAR}%{MATCHED_VAR}%{MATCHED_VAR}%{MATCHED_VAR}%{MATCHED_VAR}%{MATCHED_VAR}%{MATCHED_VAR}%{MATCHED_VAR}%{MATCHED_VAR}%{MATCHED_VAR}%{MATCHED_VAR}%{MATCHED_VAR}%{MATCHED_VAR}%{MATCHED_VAR}'"
	),
	match_log => {
		debug => [ qr/\[id "500302"\] \[data "x(?:\\x80){127}\.\.\."\]/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	test => sub {
		# Largest peak RSS of the httpd children (Linux /proc only)
		open(my $pf, "<", "$ENV{LOGS_DIR}/httpd.pid") or do { msg("RSS check skipped: no httpd.pid"); return 0 };
		my ($pid) = <$pf> =~ /(\d+)/;
		close($pf);
		my $peak_kb = 0;
		for my $stat (glob("/proc/[0-9]*/stat")) {
			open(my $fh, "<", $stat) or next;
			my ($ppid) = <$fh> =~ /\)\s+\S+\s+(\d+)/;
			close($fh);
			next unless (defined $ppid and defined $pid and $ppid == $pid);
			(my $status = $stat) =~ s/stat$/status/;
			open($fh, "<", $status) or next;
			my ($kb) = join("", <$fh>) =~ /VmHWM:\s+(\d+) kB/;
			close($fh);
			$peak_kb = $kb if (defined $kb and $kb > $peak_kb);
		}
		unless ($peak_kb) {
			msg("RSS check skipped: no peak RSS found for the children of httpd");
			return 0;
		}
		return 0 if ($peak_kb < 81920);

		msg("Peak RSS of an httpd child is $peak_kb kB (limit 81920 kB)");
		return 1;
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"z=x" . ("\x80" x 500000),
	),
},

# logdata is escaped and cut to 512 bytes: 509 bytes of escaped data and
# "..." when the escaped data is longer than 511 bytes. The cut can fall
# inside an escape sequence.
{
	type => "rule",
	comment => "alert metadata: logdata of 511 escaped bytes is not cut",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 3
		SecRule ARGS:a "\@rx ^a" "id:500310,phase:2,pass,log,logdata:'%{MATCHED_VAR}'"
	),
	match_log => {
		debug => [ qr/\[id "500310"\] \[data "a{507}\\x80"\]/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"a=" . ("a" x 507) . "\x80",
	),
},
{
	type => "rule",
	comment => "alert metadata: logdata of 512 escaped bytes is cut inside an escape",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 3
		SecRule ARGS:a "\@rx ^a" "id:500311,phase:2,pass,log,logdata:'%{MATCHED_VAR}'"
	),
	match_log => {
		debug => [ qr/\[id "500311"\] \[data "a{508}\\\.\.\."\]/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"a=" . ("a" x 508) . "\x80",
	),
},
{
	type => "rule",
	comment => "alert metadata: logdata of 511 plain bytes is not cut",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 3
		SecRule ARGS:a "\@rx ^a" "id:500312,phase:2,pass,log,logdata:'%{MATCHED_VAR}'"
	),
	match_log => {
		debug => [ qr/\[id "500312"\] \[data "a{511}"\]/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"a=" . ("a" x 511),
	),
},
{
	type => "rule",
	comment => "alert metadata: logdata of 512 plain bytes is cut",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 3
		SecRule ARGS:a "\@rx ^a" "id:500313,phase:2,pass,log,logdata:'%{MATCHED_VAR}'"
	),
	match_log => {
		debug => [ qr/\[id "500313"\] \[data "a{509}\.\.\."\]/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"a=" . ("a" x 512),
	),
},
{
	type => "rule",
	comment => "alert metadata: logdata of 513 plain bytes is cut",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 3
		SecRule ARGS:a "\@rx ^a" "id:500314,phase:2,pass,log,logdata:'%{MATCHED_VAR}'"
	),
	match_log => {
		debug => [ qr/\[id "500314"\] \[data "a{509}\.\.\."\]/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"a=" . ("a" x 513),
	),
},
{
	type => "rule",
	comment => "alert metadata: long logdata with escaped bytes is cut",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 3
		SecRule ARGS:a "\@rx ^a" "id:500315,phase:2,pass,log,logdata:'%{MATCHED_VAR}'"
	),
	match_log => {
		debug => [ qr/\[id "500315"\] \[data "a{505}\\x80\.\.\."\]/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"a=" . ("a" x 505) . ("\x80" x 2000),
	),
},
# Text around the macro counts towards the 512 bytes; the cut is unchanged.
{
	type => "rule",
	comment => "alert metadata: logdata with text and a long macro value",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 3
		SecRule ARGS:a "\@rx ^a" "id:500316,phase:2,pass,log,logdata:'Matched: %{MATCHED_VAR}'"
	),
	match_log => {
		debug => [ qr/\[id "500316"\] \[data "Matched: a{500}\.\.\."\]/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"a=" . ("a" x 3000),
	),
},
{
	type => "rule",
	comment => "alert metadata: logdata with a NUL byte at the cut",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 3
		SecRule ARGS:a "\@rx ^a" "id:500317,phase:2,pass,log,logdata:'%{MATCHED_VAR}'"
	),
	match_log => {
		debug => [ qr/\[id "500317"\] \[data "a{505}\\x00\.\.\."\]/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"a=" . ("a" x 505) . "%00" . ("b" x 10),
	),
},
# logdata without a macro, longer than 512 bytes
{
	type => "rule",
	comment => "alert metadata: long logdata without a macro is cut",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 3
		SecRule ARGS:a "\@rx ^a" "id:500318,phase:2,pass,log,logdata:'@{[ "c" x 600 ]}'"
	),
	match_log => {
		debug => [ qr/\[id "500318"\] \[data "c{509}\.\.\."\]/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"a=a",
	),
},
