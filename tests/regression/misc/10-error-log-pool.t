### Error log hook during request pool destruction

# mod_cgid logs AH01259 on the request from a cleanup of r->pool when the
# CGI is still there 3 seconds after SIGTERM. The transaction pool is
# already destroyed at that point.
#
# Needs mod_cgid and mod_alias in MODULES_DIR. Without the fix the child
# crashes reliably only when APR's allocator returns freed memory to the
# system (Debian builds APR with --enable-allocator-uses-mmap);
# with a malloc-based APR the use-after-free may go unnoticed unless the
# server is built with AddressSanitizer or APR pool debugging.
{
	type => "misc",
	comment => "error logged from a request pool cleanup",
	conf => sub {
		# A CGI that answers at once and then ignores SIGTERM
		my $cgi = "$ENV{TEMP_DIR}/error-log-pool.cgi";
		open(my $fh, ">", $cgi) or die "$cgi: $!\n";
		print $fh "#!/bin/sh\n";
		print $fh "trap '' TERM\n";
		print $fh "printf 'Content-Type: text/plain\\r\\n\\r\\naccepted'\n";
		print $fh "exec </dev/null >/dev/null 2>&1\n";
		print $fh "exec sleep 10\n";
		close $fh or die "$cgi: $!\n";
		chmod(0755, $cgi) or die "chmod $cgi: $!\n";

		return qq(
			<IfModule !mod_alias.c>
				LoadModule alias_module $ENV{MODULES_DIR}/mod_alias.so
			</IfModule>
			<IfModule !mod_cgid.c>
				LoadModule cgid_module $ENV{MODULES_DIR}/mod_cgid.so
			</IfModule>
			ScriptSock $ENV{LOGS_DIR}/cgisock
			ScriptAlias /error-log-pool.cgi $cgi

			SecRuleEngine On
		);
	},
	match_response => {
		status => qr/^200$/,
		content => qr/^accepted$/,
	},
	test => sub {
		# Wait for the message logged from the r->pool cleanup, then
		# give the parent time to report a crashed child (it polls
		# about once a second, later if a core dump is being written).
		my $m = match_log(error => qr/CGI process \d+ didn't exit, sending SIGKILL/, 15);
		unless (defined $m) {
			msg("mod_cgid did not log that the CGI was killed");
			return 1;
		}
		$m = match_log(error => qr/exit signal /, 8);
		if (defined $m) {
			msg("Child crashed: $m");
			return 1;
		}
		return 0;
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/error-log-pool.cgi",
	),
},
