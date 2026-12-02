### STREAM_INPUT_BODY and request bodies sent in many small chunks

# The variable holds the whole body however the client splits it
{
	type => "misc",
	comment => "STREAM_INPUT_BODY assembled from 1-byte chunks",
	conf => q(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule STREAM_INPUT_BODY "@rx ^a=A{20000}&b=end$" "phase:2,deny,status:403,id:500300"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\)\. Pattern match .* at STREAM_INPUT_BODY\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(
		qq(
		POST /test.txt HTTP/1.1
		Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
		Content-Type: application/x-www-form-urlencoded
		Transfer-Encoding: chunked
		Connection: close

		),
	) . encode_chunked("a=" . ("A" x 20000) . "&b=end", 1),
},

# A chunk larger than twice the data received so far
{
	type => "misc",
	comment => "STREAM_INPUT_BODY assembled from chunks of 1, 5000 and 3 bytes",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule STREAM_INPUT_BODY "\@rx ^aB{4999}cdef\$" "phase:2,deny,status:403,id:500301"
	),
	match_log => {
		debug => [ qr/Input filter: Bucket type \S+ contains 1 bytes\..*Input filter: Bucket type \S+ contains 5000 bytes\./s, 1 ],
		error => [ qr/Access denied with code 403 \(phase 2\)\. Pattern match .* at STREAM_INPUT_BODY\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(
		qq(
		POST /test.txt HTTP/1.1
		Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
		Content-Type: text/plain
		Transfer-Encoding: chunked
		Connection: close

		),
	) . "1\r\na\r\n" . sprintf("%x\r\n", 5000) . ("B" x 4999) . "c\r\n" . "3\r\ndef\r\n" . "0\r\n\r\n",
},

# Reading the body takes time linear in its size: a few seconds for 1 MB in
# 1-byte chunks with the fix, tens of seconds or more when the stream buffer
# is copied on every chunk (quadratic). The request is sent from the test
# itself with a 30 s alarm, so a regression fails after 30 s instead of
# blocking the run until the server answers. A slow run is the expected
# failure mode; under valgrind or a sanitizer the limit may be too tight.
{
	type => "misc",
	comment => "SecStreamInBodyInspection: 1 MB upload in 1-byte chunks answered within 30 s",
	conf => q(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
	),
	test => sub {
		my $req = normalize_raw_request_data(
			qq(
			POST /test.txt HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			Content-Type: multipart/form-data; boundary=B
			Transfer-Encoding: chunked
			Connection: close

			),
		) . encode_chunked(
			qq(--B\r\nContent-Disposition: form-data; name="f"; filename="a.bin"\r\n\r\n) . ("A" x 1048576) . qq(\r\n--B--\r\n),
			1
		);
		my $status = "";
		my $t0 = gettimeofday;
		my $done = eval {
			local $SIG{ALRM} = sub { die "no response within 30 s\n" };
			alarm(30);
			my $sock = IO::Socket::INET->new(
				Proto => "tcp",
				PeerAddr => "localhost",
				PeerPort => $ENV{SERVER_PORT},
			) or die "connect failed: $@\n";
			print $sock $req;
			$sock->shutdown(1);
			$status = <$sock>;
			alarm(0);
			$sock->close();
			1;
		};
		alarm(0);
		my $elapsed = gettimeofday - $t0;
		if (!$done) {
			msg("request failed after " . sprintf("%.1f", $elapsed) . " s: $@");
			return 1;
		}
		msg(sprintf("request took %.1f s", $elapsed));
		return (defined $status and $status =~ m{^HTTP/1\.[01] 200 }) ? 0 : 1;
	},
},

# The stream buffer doubles, but not past SecRequestBodyLimit + 1 while the data
# is within the limit. Chunked body of 3000, 1000 and 1000 bytes, limit 4096:
# the buffer grows to 3001 bytes, then to 4097 (not to twice 3001), then, once
# the data is over the limit, to twice that. ProcessPartial stops reading after
# the bucket that goes over the limit, so the stream holds all 5000 bytes.
{
	type => "misc",
	comment => "STREAM_INPUT_BODY buffer growth stops at SecRequestBodyLimit (ProcessPartial, chunked)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRequestBodyLimitAction ProcessPartial
		SecRequestBodyLimit 4096
		SecRule STREAM_INPUT_BODY "!\@rx ^a{3000}b{1000}c{1000}\$" "phase:2,deny,status:403,id:500306"
	),
	match_log => {
		debug => [ qr/contains 3000 bytes\..*Stream buffer resized to 3001 bytes\..*contains 1000 bytes\..*Stream buffer resized to 4097 bytes\..*contains 1000 bytes\..*Stream buffer resized to 8194 bytes\./s, 1 ],
		-error => [ qr/AddressSanitizer|exit signal/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => normalize_raw_request_data(
		qq(
		POST /test.txt HTTP/1.1
		Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
		Content-Type: text/plain
		Transfer-Encoding: chunked
		Connection: close

		),
	) . sprintf("%x\r\n", 3000) . ("a" x 3000) . "\r\n"
	  . sprintf("%x\r\n", 1000) . ("b" x 1000) . "\r\n"
	  . sprintf("%x\r\n", 1000) . ("c" x 1000) . "\r\n"
	  . "0\r\n\r\n",
},
