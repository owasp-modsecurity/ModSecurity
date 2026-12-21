### Audit log part H of a transaction with many alerts and a long Host

# Every alert line carries the escaped Host header. Part H formats each
# stored line again when the entry is written; these cases check that every
# line still reaches the entry, in both formats, with the Host intact.
# A rule logs at most 100 messages per transaction plus one that says
# further matches are not logged (GHSA-wmv5-gp2j-p998), so 300 matches give
# 101 lines of each kind.

{
	type => "misc",
	comment => "part H lists every alert and error log line (native format)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecAuditEngine On
		SecAuditLogParts ABHZ
		SecAuditLog $ENV{AUDIT_LOG}
		SecRule ARGS:a "\@streq x" "id:501701,phase:2,pass,log,msg:'part H alert'"
	),
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => join(".", ("a" x 63) x 30),
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		join("&", ("a=x") x 300),
	),
	test => sub {
		my $host = join(".", ("a" x 63) x 30);
		my $start = $FILE{audit}{fd}->sysseek(0, 1);
		my $entry;
		for (1 .. 20) {
			open(my $fh, "<", $ENV{AUDIT_LOG}) or return 1;
			seek($fh, $start, 0);
			local $/;
			my $text = <$fh>;
			close($fh);
			if (defined $text and $text =~ /-Z--\n/) {
				$entry = $text;
				last;
			}
			sleep 1;
		}
		unless (defined $entry) {
			msg("audit log entry not complete");
			return 1;
		}
		my $messages = () = $entry =~ /^Message: .*\[id "501701"\]/mg;
		my $errors = () = $entry =~ /^Apache-Error: .*\[id "501701"\].*\[hostname "\Q$host\E"\]/mg;
		return 0 if ($messages == 101 and $errors == 101);
		msg("part H has $messages Message and $errors Apache-Error lines for rule 501701, expected 101 each");
		return 1;
	},
},
{
	type => "misc",
	skip => ($HAVE_YAJL ? 0 : "needs a build with yajl"),
	comment => "part H lists every alert and error log line (JSON format)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecAuditEngine On
		SecAuditLogParts ABHZ
		SecAuditLog $ENV{AUDIT_LOG}
		SecAuditLogFormat JSON
		SecRule ARGS:a "\@streq x" "id:501702,phase:2,pass,log,msg:'part H alert'"
	),
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => join(".", ("b" x 63) x 30),
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		join("&", ("a=x") x 300),
	),
	test => sub {
		require JSON::PP;
		my $host = join(".", ("b" x 63) x 30);
		my $start = $FILE{audit}{fd}->sysseek(0, 1);
		my $entry;
		for (1 .. 20) {
			open(my $fh, "<", $ENV{AUDIT_LOG}) or return 1;
			seek($fh, $start, 0);
			my @lines = grep { /501702/ } <$fh>;
			close($fh);
			if (@lines) {
				$entry = eval { JSON::PP->new->decode($lines[-1]) };
				last if (defined $entry);
			}
			sleep 1;
		}
		unless (defined $entry) {
			msg("no JSON audit log entry for rule 501702");
			return 1;
		}
		my $em = $entry->{audit_data}{error_messages} || [];
		my $msgs = $entry->{audit_data}{messages} || [];
		my $errors = grep { /\[id "501702"\]/ and /\[hostname "\Q$host\E"\]/ } @$em;
		my $messages = grep { /\[id "501702"\]/ } @$msgs;
		return 0 if ($messages == 101 and $errors == 101);
		msg("part H has $messages messages and $errors error_messages for rule 501702, expected 101 each");
		return 1;
	},
},
