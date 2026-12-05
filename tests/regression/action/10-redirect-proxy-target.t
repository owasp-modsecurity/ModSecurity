### redirect and proxy targets are expanded per transaction

# The target of a redirect or proxy action is expanded when the rule
# matches and kept in the transaction. The rule's actionset is shared by
# all the threads of a child, so two requests matching the same rule at the
# same time must not see each other's target. Only the concurrent case
# below can show that; the single-request cases before it check that the
# target still reaches the interception through the paths that now store
# it in the transaction (more cases, including a chain starter and
# SecRuleUpdateActionById, are in 00-disruptive-actions.t).

{
	type => "action",
	comment => "redirect target expanded at match time (block with a redirecting SecDefaultAction, phase 2)",
	conf => qq(
		SecRuleEngine On
		SecDefaultAction "phase:2,log,redirect:'http://%{request_headers.host}/'"
		SecRule REQUEST_URI "\@beginsWith /blocked" "phase:2,block,id:500282"
	),
	match_log => {
		error => [ qr/ModSecurity: Access denied with redirection to http:\/\/alone\.example\/ using status 302 \(phase 2\)/, 1 ],
	},
	match_response => {
		status => qr/^302$/,
		raw => qr/^Location: http:\/\/alone\.example\/\r?$/m,
	},
	request => normalize_raw_request_data(
		q(
			GET /blocked HTTP/1.0
			Host: alone.example

		),
	),
},
{
	type => "action",
	comment => "proxy target expanded from the request (Host)",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_URI "\@streq /test2.txt" "phase:1,proxy:'http://%{request_headers.host}/test.txt',id:500283"
	),
	match_log => {
		error => {
			apache => [ qr/ModSecurity: Access denied using proxy to \(phase 1\) http:\/\/$ENV{SERVER_NAME}:$ENV{SERVER_PORT}\/test\.txt/, 1 ],
		},
	},
	match_response => {
		status => {
			apache => qr/^200$/,
		},
		content => {
			apache => qr/^TEST$/,
		},
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test2.txt",
	),
},
{
	type => "action",
	comment => "redirect target per transaction (concurrent requests)",
	# Debug logging widens the window between the rule match and the
	# interception, so that a shared target shows up within the first
	# requests. The log goes to /dev/null; the window comes from formatting
	# the level 9 messages, not from disk I/O.
	# The race needs a threaded MPM (the test server loads mpm_worker,
	# see server_root/conf/httpd.conf.in); with prefork the case passes
	# without showing anything, and so does a machine with one CPU. It can
	# only fail by chance: on the code that kept the target in the shared
	# actionset it failed in each of 10 runs on a 12-core machine (roughly
	# 50 to 140 of 4000 responses carried another request's Host) and in
	# each of 5 runs with 2 CPUs, so one round of 4000 requests is enough. At
	# least half of them must get a verified answer, so that a server that
	# answers almost nothing does not pass the case. Proxy is not run
	# concurrently: it stores and reads its target through the same field
	# and code path as redirect.
	conf => qq(
		SecRuleEngine On
		SecDebugLog /dev/null
		SecDebugLogLevel 9
		SecRule REQUEST_URI "\@beginsWith /blocked" "phase:1,nolog,redirect:'http://%{request_headers.host}/',id:500284"
	),
	match_log => {
		-error => [ qr/exit signal/, 3 ],
	},
	match_response => {
		status => qr/^302$/,
		raw => qr/^Location: http:\/\/alone\.example\/\r?$/m,
	},
	request => normalize_raw_request_data(
		q(
			GET /blocked HTTP/1.0
			Host: alone.example

		),
	),
	test => sub {
		use IO::Socket::INET;
		use IO::Select;
		use POSIX ();
		my $clients = 16;
		my $requests = 250;
		# More rounds make a slow or loaded machine likelier to show the
		# race; a round stops the case as soon as it has failed.
		my $rounds = 1;
		my $timeout = 5;
		my $max_errors = 5;
		my ($total, $verified, $wrong, $failed) = (0, 0, 0, 0);

		# One request with its own Host; returns the Location, or undef
		# on a connect error, a timeout or a response without Location.
		my $get_location = sub {
			my ($host) = @_;
			my $sock = IO::Socket::INET->new(
				PeerAddr => "localhost",
				PeerPort => $ENV{SERVER_PORT},
				Proto => "tcp",
				Timeout => $timeout,
			) or return;
			syswrite($sock, "GET /blocked HTTP/1.0\r\nHost: $host\r\n\r\n") or return;
			my $sel = IO::Select->new($sock);
			my $response = "";
			while ($sel->can_read($timeout)) {
				my $n = sysread($sock, $response, 4096, length($response));
				last unless ($n);
			}
			close($sock);
			my ($location) = ($response =~ /^Location: (.*?)\r?$/m);
			return $location;
		};

		# Concurrent clients, each request with a Host of its own: every
		# Location must be built from the Host of the request it answers.
		# Each client reports "verified wrong failed" through a pipe.
		$| = 1;
		ROUND: for my $round (1..$rounds) {
			my %readers;
			my $reap = sub {
				kill("TERM", keys %readers);
				waitpid($_, 0) for (keys %readers);
			};
			for my $client (1..$clients) {
				my ($reader, $writer);
				unless (pipe($reader, $writer)) { $reap->(); die "pipe: $!\n"; }
				my $pid = fork();
				unless (defined $pid) { $reap->(); die "fork: $!\n"; }
				if ($pid == 0) {
					$SIG{INT} = $SIG{TERM} = 'DEFAULT';
					$SIG{PIPE} = 'IGNORE';
					close($reader);
					my ($ok, $bad, $err, $errors_in_row) = (0, 0, 0, 0);
					for my $n (1..$requests) {
						# Give up after a few errors in a row (server gone).
						if ($errors_in_row >= $max_errors) {
							$err += $requests - $n + 1;
							last;
						}
						my $host = "c$client-r$round-n$n.example";
						my $location = $get_location->($host);
						if (!defined $location) {
							$err++;
							$errors_in_row++;
							next;
						}
						$errors_in_row = 0;
						if ($location eq "http://$host/") {
							$ok++;
						}
						else {
							# Show the first one of each client only.
							print STDERR "Sent Host: $host, got Location: $location\n" unless ($bad);
							$bad++;
						}
					}
					print $writer "$ok $bad $err\n";
					close($writer);
					POSIX::_exit(0);
				}
				close($writer);
				$readers{$pid} = $reader;
			}
			for my $pid (keys %readers) {
				my $line = readline($readers{$pid});
				close($readers{$pid});
				waitpid($pid, 0);
				my ($ok, $bad, $err) = (defined $line ? split(" ", $line) : (0, 0, $requests));
				$total += $requests;
				$verified += $ok;
				$wrong += $bad;
				$failed += $err;
			}
			last ROUND if ($wrong or $verified < 0.5 * $total);
		}

		if ($wrong or $verified < 0.5 * $total) {
			msg("$total requests: $verified verified, $wrong with another request's Host, $failed without a valid response");
			return 1;
		}
		return 0;
	},
},
