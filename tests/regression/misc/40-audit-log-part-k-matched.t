### Audit log part K of a transaction with many matches and chains

# Rules that match many variables put one element per match into the list
# of matched rules. Part K must still mark chain members as matched or not
# matched as before, in both formats.

{
	type => "misc",
	comment => "part K marks chain members (native format)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecAuditEngine On
		SecAuditLogParts ABKZ
		SecAuditLog $ENV{AUDIT_LOG}
		SecRule ARGS:a "\@streq x" "id:501711,phase:2,pass,log,chain"
			SecRule ARGS:b "\@streq nomatch" "t:none"
		SecRule ARGS:a "\@streq x" "id:501712,phase:2,pass,log,chain"
			SecRule ARGS:c "\@streq z" "t:none"
		SecRule ARGS:a "\@streq x" "id:501713,phase:2,pass,log"
	),
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		join("&", ("a=x") x 50, "b=y", "c=z"),
	),
	test => sub {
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
		unless (defined $entry and $entry =~ /\n--\w+-K--\n(.*?)\n--\w+-Z--\n/s) {
			msg("no complete part K");
			return 1;
		}
		my @k = split(/\n/, $1);
		my $c = sub { my $re = shift; scalar(grep { /$re/ } @k) };
		my %got = (
			starter_1 => $c->(qr/^SecRule "ARGS:a" "\@streq x" ".*id:501711,/),
			member_1_unmatched => $c->(qr/^#SecRule "ARGS:b" "\@streq nomatch"/),
			member_1_matched => $c->(qr/^SecRule "ARGS:b"/),
			starter_2 => $c->(qr/^SecRule "ARGS:a" "\@streq x" ".*id:501712,/),
			member_2_matched => $c->(qr/^SecRule "ARGS:c" "\@streq z"/),
			member_2_unmatched => $c->(qr/^#SecRule "ARGS:c"/),
			single => $c->(qr/^SecRule "ARGS:a" "\@streq x" ".*id:501713,/),
		);
		my %want = (
			starter_1 => 50, member_1_unmatched => 50, member_1_matched => 0,
			# a matched member also skips the next element of the list
			starter_2 => 25, member_2_matched => 25, member_2_unmatched => 0,
			single => 50,
		);
		my @bad = grep { $got{$_} != $want{$_} } sort keys %want;
		return 0 unless (@bad);
		msg(join(", ", map { "$_: $got{$_} (expected $want{$_})" } @bad));
		return 1;
	},
},
{
	type => "misc",
	skip => ($HAVE_YAJL ? 0 : "needs a build with yajl"),
	comment => "part K marks chain members (JSON format)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecAuditEngine On
		SecAuditLogParts ABKZ
		SecAuditLog $ENV{AUDIT_LOG}
		SecAuditLogFormat JSON
		SecRule ARGS:a "\@streq x" "id:501714,phase:2,pass,log,chain"
			SecRule ARGS:b "\@streq nomatch" "t:none"
		SecRule ARGS:a "\@streq x" "id:501715,phase:2,pass,log,chain"
			SecRule ARGS:c "\@streq z" "t:none"
		SecRule ARGS:a "\@streq x" "id:501716,phase:2,pass,log"
	),
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		join("&", ("a=x") x 50, "b=y", "c=z"),
	),
	test => sub {
		require JSON::PP;
		my $start = $FILE{audit}{fd}->sysseek(0, 1);
		my $entry;
		for (1 .. 20) {
			open(my $fh, "<", $ENV{AUDIT_LOG}) or return 1;
			seek($fh, $start, 0);
			my @lines = grep { /501716/ } <$fh>;
			close($fh);
			if (@lines) {
				$entry = eval { JSON::PP->new->decode($lines[-1]) };
				last if (defined $entry);
			}
			sleep 1;
		}
		unless (defined $entry and ref($entry->{matched_rules}) eq "ARRAY") {
			msg("no JSON part K for rule 501716");
			return 1;
		}
		my %got;
		for my $m (@{$entry->{matched_rules}}) {
			my $rules = $m->{rules} || [];
			next unless (@$rules);
			my $id = $rules->[0]{actionset}{id} // "none";
			my $key = join(":", $id,
				($m->{chain} ? "chain" : "single"),
				"full=" . ($m->{full_chain_match} ? 1 : 0),
				map { ($_->{is_matched} ? 1 : 0) } @$rules);
			$got{$key}++;
		}
		my %want = (
			"501714:chain:full=0:1:0" => 50,
			"501715:chain:full=1:1:1" => 25,
			"501716:single:full=0:1" => 50,
		);
		my @keys = sort(keys %want, grep { !exists $want{$_} } keys %got);
		my @bad = grep { ($got{$_} // 0) != ($want{$_} // 0) } @keys;
		return 0 unless (@bad);
		msg(join(", ", map { "$_: " . ($got{$_} // 0) . " (expected " . ($want{$_} // 0) . ")" } @bad));
		return 1;
	},
},
