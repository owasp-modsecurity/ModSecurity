### A multipart body that ends inside a file part (no closing delimiter).
#
# The part never reaches a boundary, so it is not in the list of parts,
# but its temporary file already exists. The temporary file must not
# outlive the transaction: it is deleted, or moved to SecUploadDir when
# the files are kept, like the files of the complete parts.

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
		match_log(debug => qr/Multipart: Deleted file \(part\)/, 5);

		if (-e $fn) {
			msg("Temporary file still exists after the request: $fn");
			return 1;
		}
		return 0 if (defined match_log(debug => qr/Multipart: Deleted file \(part\)/, 0));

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
	comment => "multipart parser (unfinished file part, SecUploadKeepFiles On moves it)",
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
		# wait for the line logged after the rename (missing without the fix)
		match_log(debug => qr/Moved file from .* to ".*"\./, 5);

		if (-e $tmp) {
			msg("Temporary file still exists after the request: $tmp");
			return 1;
		}

		my $fn = match_log(debug => qr/Moved file from .* to ".*"\./, 0);
		die "Unfinished file part was not moved\n" unless (defined $fn);
		$fn =~ s/.*Moved file from .* to "(.*)"\..*/$1/;
		die "File does not exist: $fn\n" unless (-e $fn);

		my $rc = match_file($fn, qr/^TESTFILE/m) ? 0 : 1;
		msg("Failed to match contents of the kept file: $fn") if ($rc);
		unlink($fn);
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

				TESTFILE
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
		match_log(debug => qr/Multipart: Deleted file \(part\)/, 5);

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
		match_log(debug => qr/Multipart: Deleted file \(part\)/, 5);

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
