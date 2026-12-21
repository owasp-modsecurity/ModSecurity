### A multipart body that ends inside a file part (no closing delimiter).
#
# The part never reaches a boundary, so it is not in the list of parts,
# but its temporary file already exists. The part was never in FILES or
# FILES_TMPNAMES and @inspectFile never ran on it, so its temporary file
# is always deleted, also when the files are kept (SecUploadKeepFiles):
# it must not end up in SecUploadDir next to the inspected uploads.

{
	type => "misc",
	comment => "multipart parser (unfinished file part, temporary file is deleted)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecTmpDir "$ENV{TEMP_DIR}"
		SecTmpSaveUploadedFiles On
		SecRule REQBODY_ERROR "!\@eq 0" "id:500501,phase:2,deny,status:400,log"
	),
	match_log => {
		debug => [ qr/Final boundary missing/, 5 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	test => sub {
		my $fn = match_log(debug => qr/Multipart: Created temporary file .*/, 5);
		die "Failed to determine temporary filename\n" unless (defined $fn);
		$fn =~ s/.*: //;

		die "Cleanup did not run\n" unless (defined match_log(debug => qr/Multipart: Cleanup started/, 5));
		# wait for the line logged after the unlink (missing without the fix)
		match_log(debug => qr/Multipart: Deleted file \(unfinished part\)/, 5);

		if (-e $fn) {
			msg("Temporary file still exists after the request: $fn");
			return 1;
		}
		return 0 if (defined match_log(debug => qr/Multipart: Deleted file \(unfinished part\)/, 0));

		msg("No \"Deleted file\" line in the debug log");
		return 1;
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XXX),
		],
		normalize_raw_request_data(
			q(
				--XXX
				Content-Disposition: form-data; name="upload-file"; filename="test"
				Content-Type: application/octet-stream

				TESTFILE
			),
		),
	),
},

{
	type => "misc",
	comment => "multipart parser (unfinished file part, SecUploadKeepFiles On does not keep it)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecTmpDir "$ENV{TEMP_DIR}"
		SecUploadKeepFiles On
		SecUploadDir "$ENV{UPLOAD_DIR}"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500502,phase:2,deny,status:400,log"
	),
	match_log => {
		debug => [ qr/Final boundary missing/, 5 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	test => sub {
		my $tmp = match_log(debug => qr/Multipart: Created temporary file .*/, 5);
		die "Failed to determine temporary filename\n" unless (defined $tmp);
		$tmp =~ s/.*: //;

		die "Cleanup did not run\n" unless (defined match_log(debug => qr/Multipart: Cleanup started/, 5));
		# wait for the line logged after the unlink (missing without the fix)
		match_log(debug => qr/Multipart: Deleted file \(unfinished part\)/, 5);

		my $rc = 0;
		if (-e $tmp) {
			msg("Temporary file still exists after the request: $tmp");
			$rc = 1;
		}
		my $moved = match_log(debug => qr/Moved file from .* to ".*"\./, 0);
		if (defined $moved) {
			$moved =~ s/.*Moved file from .* to "(.*)"\..*/$1/;
			msg("Unfinished file part was moved to SecUploadDir: $moved");
			unlink($moved);
			$rc = 1;
		}
		if (opendir(my $dh, $ENV{UPLOAD_DIR})) {
			for my $f (grep { -f "$ENV{UPLOAD_DIR}/$_" } readdir($dh)) {
				if (match_file("$ENV{UPLOAD_DIR}/$f", qr/^UNFINISHED-500502/m)) {
					msg("Unfinished file part found in SecUploadDir: $f");
					unlink("$ENV{UPLOAD_DIR}/$f");
					$rc = 1;
				}
			}
			closedir($dh);
		}
		return $rc;
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XXX),
		],
		normalize_raw_request_data(
			q(
				--XXX
				Content-Disposition: form-data; name="upload-file"; filename="test"
				Content-Type: application/octet-stream

				UNFINISHED-500502
			),
		),
	),
},

{
	type => "misc",
	comment => "multipart parser (file part cut by ProcessPartial, temporary file is deleted)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecTmpDir "$ENV{TEMP_DIR}"
		SecTmpSaveUploadedFiles On
		SecRequestBodyLimit 131072
		SecRequestBodyLimitAction ProcessPartial
		SecRule REQBODY_ERROR "!\@eq 0" "id:500503,phase:2,deny,status:400,log"
	),
	match_log => {
		debug => [ qr/Final boundary missing/, 5 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	test => sub {
		my $fn = match_log(debug => qr/Multipart: Created temporary file .*/, 5);
		die "Failed to determine temporary filename\n" unless (defined $fn);
		$fn =~ s/.*: //;

		die "Cleanup did not run\n" unless (defined match_log(debug => qr/Multipart: Cleanup started/, 5));
		# wait for the line logged after the unlink (missing without the fix)
		match_log(debug => qr/Multipart: Deleted file \(unfinished part\)/, 5);

		if (-e $fn) {
			msg("Temporary file still exists after the request: $fn");
			return 1;
		}
		return 0;
	},
	request => normalize_raw_request_data(
		qq(
			POST /test.txt HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			User-Agent: $ENV{USER_AGENT}
			Content-Type: multipart/form-data; boundary=XXX
			Transfer-Encoding: chunked

		),
	)
	.encode_chunked(
		normalize_raw_request_data(
			q(
				--XXX
				Content-Disposition: form-data; name="upload-file"; filename="test"
				Content-Type: application/octet-stream

				) . "a" x 262144 . q(
				--XXX--
			)
		),
		131072*3
	),
},

{
	type => "misc",
	comment => "multipart parser (parse error inside a file part, temporary file is deleted)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecTmpDir "$ENV{TEMP_DIR}"
		SecTmpSaveUploadedFiles On
		SecRule REQBODY_ERROR "!\@eq 0" "id:500504,phase:2,deny,status:400,log"
	),
	match_log => {
		debug => [ qr/Multipart: Invalid boundary/, 5 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	test => sub {
		my $fn = match_log(debug => qr/Multipart: Created temporary file .*/, 5);
		die "Failed to determine temporary filename\n" unless (defined $fn);
		$fn =~ s/.*: //;

		die "Cleanup did not run\n" unless (defined match_log(debug => qr/Multipart: Cleanup started/, 5));
		# wait for the line logged after the unlink (missing without the fix)
		match_log(debug => qr/Multipart: Deleted file \(unfinished part\)/, 5);

		if (-e $fn) {
			msg("Temporary file still exists after the request: $fn");
			return 1;
		}
		return 0;
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XXX),
		],
		normalize_raw_request_data(
			q(
				--XXX
				Content-Disposition: form-data; name="upload-file"; filename="test"
				Content-Type: application/octet-stream

				TESTFILE
				--XXXx
				Content-Disposition: form-data; name="a"

				b
				--XXX--
			),
		),
	),
},
