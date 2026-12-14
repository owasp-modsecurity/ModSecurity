### rsub operator

# The configured PCRE limits apply to @rsub as to @rx
{
	type => "misc",
	comment => "rsub (PCRE limits)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecStreamInBodyInspection On

		# Set Limits low
		SecPcreMatchLimit 1000
		SecPcreMatchLimitRecursion 1000

		# Poor REGEX, the same limits must apply to it in rsub as in rx
		SecRule STREAM_INPUT_BODY "\@rsub s/<!--.*?-->/x/" "phase:2,pass,nolog,t:none,id:500320"
		# The stream is left as it was
		SecRule STREAM_INPUT_BODY "!\@rx ^<!-- A{5000} -->\$" "phase:2,deny,status:500,id:500321"
		# Detect PCRE limits exceeded
		SecRule TX:MSC_PCRE_LIMITS_EXCEEDED "!\@streq 0" "phase:2,deny,status:403,msg:'ModSecurity Internal Error Flagged: %{MATCHED_VAR_NAME}',id:500322"
	),
	match_log => {
		debug => [ qr/PCRE limits exceeded/, 1 ],
		-debug => [ qr/Operator rsub succeeded/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Content-Type" => "text/plain",
		],
		"<!-- " . ("A" x 5000) . " -->",
	),
},
# Partial rewrite: the replacements made before the limit is hit are kept,
# the data after the last successful match is copied unchanged
{
	type => "misc",
	comment => "rsub (PCRE limits after a replacement)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecPcreMatchLimit 1000
		SecPcreMatchLimitRecursion 1000
		SecRule STREAM_INPUT_BODY "\@rsub s/secret|<!--.*?-->/public/" "phase:2,pass,nolog,t:none,id:500337"
		SecRule STREAM_INPUT_BODY "!\@rx ^public tail <!-- A{5000} -->\$" "phase:2,deny,status:500,id:500338"
		SecRule TX:MSC_PCRE_LIMITS_EXCEEDED "!\@streq 0" "phase:2,deny,status:403,id:500339"
	),
	match_log => {
		debug => [ qr/PCRE limits exceeded/, 1 ],
		-debug => [ qr/Operator rsub succeeded/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Content-Type" => "text/plain",
		],
		"secret tail <!-- " . ("A" x 5000) . " -->",
	),
},
# Parity test: passes without the fix too
{
	type => "misc",
	comment => "rsub (replace every match, set and unset captures, i flag)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule STREAM_INPUT_BODY "\@rsub s/<(b)?(i)?>(.*?)<end>/[\\\\\\\\1-\\\\\\\\2-\\\\\\\\3-\\\\\\\\4]/i" "phase:2,pass,nolog,t:none,id:500323"
		SecRule STREAM_INPUT_BODY "\@streq 1 [b--one-] 2 [-I-two-] 3" "phase:2,deny,id:500324"
	),
	match_log => {
		debug => [ qr/Operator rsub succeeded/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Content-Type" => "text/plain",
		],
		"1 <b>one<end> 2 <I>two<END> 3",
	),
},
# Parity test: passes without the fix too (covers the request-time compile of
# an escaped macro pattern)
{
	type => "misc",
	comment => "rsub (pattern with a macro, d flag)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule STREAM_INPUT_BODY "\@rsub s/%{REQUEST_HEADERS.X-Secret}/public/d" "phase:2,pass,nolog,t:none,id:500325"
		SecRule STREAM_INPUT_BODY "\@streq a public b public c" "phase:2,deny,id:500326"
	),
	match_log => {
		debug => [ qr/Operator rsub succeeded/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Content-Type" => "text/plain",
			"X-Secret" => "s.c(r)et",
		],
		"a s.c(r)et b s.c(r)et c",
	),
},
# The i flag applies to patterns with a macro too
{
	type => "misc",
	comment => "rsub (pattern with a macro, i flag)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule STREAM_INPUT_BODY "\@rsub s/%{REQUEST_HEADERS.X-Secret}/public/i" "phase:2,pass,nolog,t:none,id:500345"
		SecRule STREAM_INPUT_BODY "\@streq a public b public c" "phase:2,deny,id:500346"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Content-Type" => "text/plain",
			"X-Secret" => "secret",
		],
		"a SECRET b Secret c",
	),
},
# As with @rx: the compile error is logged at level 3 (error log), MSC_PCRE_ERROR
# is set and the rule neither matches nor fails (no "Rule processing failed")
{
	type => "misc",
	comment => "rsub (pattern with a macro that does not compile)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule STREAM_INPUT_BODY "\@rsub s/%{REQUEST_HEADERS.X-Secret}/public/" "phase:2,pass,nolog,t:none,id:500327"
		SecRule TX:MSC_PCRE_ERROR "!\@streq 0" "phase:2,deny,status:403,id:500328"
	),
	match_log => {
		error => [ qr/Error compiling pattern \(offset \d+\): /, 1 ],
		-error => [ qr/Rule processing failed/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Content-Type" => "text/plain",
			"X-Secret" => "s(cret",
		],
		"a secret b",
	),
},
# Parity test: passes without the fix too. Apache only: on IIS and the
# standalone build duplicate group names do not compile, as with their own
# ap_pregcomp().
{
	type => "misc",
	comment => "rsub (duplicate group names, as with ap_pregcomp)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule STREAM_INPUT_BODY "\@rsub s/(?<a>x)|(?<a>y)/z/" "phase:2,pass,nolog,t:none,id:500329"
		SecRule STREAM_INPUT_BODY "\@streq azbzc" "phase:2,deny,id:500330"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Content-Type" => "text/plain",
		],
		"axbyc",
	),
},
# Parity test: passes without the fix too. On Apache, "." matches a newline
# and "$" only the very end (httpd's AP_REG_DEFAULT), as ap_pregcomp() did.
# IIS and the standalone build keep the options of their own ap_pregcomp()
# (none of the two), which this Apache-only suite cannot run.
{
	type => "misc",
	comment => "rsub (dot matches a newline, dollar only at the very end, as with ap_pregcomp)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule STREAM_INPUT_BODY "\@rsub s/x.y|end\$/-/" "phase:2,pass,nolog,t:none,id:500484"
		SecRule STREAM_INPUT_BODY "\@rx ^- end\\n\$" "phase:2,deny,status:403,id:500485"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Content-Type" => "text/plain",
		],
		"x\ny end\n",
	),
},
{
	type => "misc",
	comment => "rsub (data with NUL bytes)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule STREAM_INPUT_BODY "\@rsub s/secret/public/" "phase:2,pass,nolog,t:none,id:500331"
		SecRule STREAM_INPUT_BODY "\@rx ^a public\\x00b public\\x00c\$" "phase:2,deny,id:500332"
	),
	match_log => {
		debug => [ qr/Operator rsub succeeded/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Content-Type" => "text/plain",
		],
		"a secret\0b secret\0c",
	),
},
# The two cases below write a page into htdocs, request it and remove the page
# again whatever the outcome (rsub_page() runs inside the test sub, which the
# harness calls before it checks the logs). The helper is a named sub inside
# do { ...; () }, which adds no element to the list of tests.
do {
	# Writes $content to htdocs/$name, requests it, removes the file and
	# returns the response (dies, after the removal, if the request did).
	sub rsub_page {
		my ($name, $content) = @_;
		my $path = "$ENV{HTDOCS}/$name";
		open(my $page, ">", $path) or die "$path: $!";
		print $page $content;
		close $page;
		my $response = eval {
			do_request(new HTTP::Request(
				GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/$name"));
		};
		my $error = $@;
		unlink($path);
		die $error if $error;
		return $response;
	}
	();
},
{
	type => "misc",
	comment => "rsub (response with a NUL byte, pattern that matches nothing)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecStreamOutBodyInspection On
		SecContentInjection On
		<Files "rsub-nul.html">
			ForceType text/html
		</Files>
		SecRule STREAM_OUTPUT_BODY "\@rsub s/NotInThePage/x/" "phase:4,pass,nolog,t:none,id:500333"
	),
	test => sub {
		my $response = rsub_page("rsub-nul.html",
			"<p>first half</p>\0<p>second half</p>\n");
		return 0 if $response->code == 200
			&& $response->content =~ /\A<p>first half<\/p>\0<p>second half<\/p>\n\z/;
		msg("status " . $response->code . ", body: " . $response->content);
		return 1;
	},
},
# The PCRE limits on STREAM_OUTPUT_BODY in phase 4: the first match is rewritten,
# the rest of the page is sent unchanged, and the flag is set for a phase-4 rule
# placed after the @rsub rule
{
	type => "misc",
	comment => "rsub (PCRE limits on the response body, phase 4)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecStreamOutBodyInspection On
		SecContentInjection On
		SecPcreMatchLimit 1000
		SecPcreMatchLimitRecursion 1000
		<Files "rsub-limit.html">
			ForceType text/html
		</Files>
		SecRule STREAM_OUTPUT_BODY "\@rsub s/secret|<!--.*?-->/public/" "phase:4,pass,nolog,t:none,id:500350"
		SecRule TX:MSC_PCRE_LIMITS_EXCEEDED "!\@streq 0" "phase:4,pass,log,msg:'rsub limit flagged',id:500351"
	),
	match_log => {
		debug => [ qr/PCRE limits exceeded/, 1 ],
		error => [ qr/\[id "500351"\]/, 1 ],
		-debug => [ qr/Operator rsub succeeded/, 1 ],
	},
	test => sub {
		my $response = rsub_page("rsub-limit.html",
			"secret tail <!-- " . ("A" x 5000) . " -->\n");
		return 0 if $response->code == 200
			&& $response->content =~ /\Apublic tail <!-- A{5000} -->\n\z/;
		msg("status " . $response->code . ", body: " . substr($response->content, 0, 200));
		return 1;
	},
},
# More groups than the ovector holds (msc_regexec_ex() returns 0): \1..\9 are still set
# Parity test: passes without the fix too (covers the rc == 0 branch of the new code)
{
	type => "misc",
	comment => "rsub (16 groups)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule STREAM_INPUT_BODY "\@rsub s/(a)(b)(c)(d)(e)(f)(g)(h)(i)(j)(k)(l)(m)(n)(o)(p)/\\\\\\\\9\\\\\\\\8\\\\\\\\7\\\\\\\\6\\\\\\\\5\\\\\\\\4\\\\\\\\3\\\\\\\\2\\\\\\\\1/" "phase:2,pass,nolog,t:none,id:500340"
		SecRule STREAM_INPUT_BODY "\@streq xihgfedcbay" "phase:2,deny,id:500341"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Content-Type" => "text/plain",
		],
		"xabcdefghijklmnopy",
	),
},
# A pattern that matches the empty string: one byte is copied after each empty match.
# The result is the same as Perl's s/x*/-/g: an empty match right after a
# non-empty one is replaced too.
{
	type => "misc",
	comment => "rsub (empty matches)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule STREAM_INPUT_BODY "\@rsub s/x*/-/" "phase:2,pass,nolog,t:none,id:500342"
		SecRule STREAM_INPUT_BODY "\@streq -a--b--c-" "phase:2,deny,id:500344"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Content-Type" => "text/plain",
		],
		"axbxxc",
	),
},
# Patterns that can match the empty string. After an empty match the search is
# tried again at the same place, but not for an empty match there, so ^ or \b
# does not match again at every following byte. These results are Perl's s///g.
# The last case keeps the old behaviour for non-empty matches on purpose: each
# search starts with the rest of the data as the subject, so \b sees the end of
# the previous match as the start of the data (Perl would give "xxxsecret").
(map {;
	my ($id, $pattern, $data, $expected) = @$_;
	+{
		type => "misc",
		comment => "rsub (empty match or restart: s/$pattern/-/ on $data)",
		conf => qq(
			SecRuleEngine On
			SecRequestBodyAccess On
			SecStreamInBodyInspection On
			SecRule STREAM_INPUT_BODY "\@rsub s/$pattern/-/" "phase:2,pass,nolog,t:none,id:$id"
			SecRule STREAM_INPUT_BODY "\@streq $expected" "phase:2,deny,id:@{[$id + 1]}"
		),
		match_response => {
			status => qr/^403$/,
		},
		request => new HTTP::Request(
			POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
			[
				"Content-Type" => "text/plain",
			],
			$data,
		),
	}
} (
	[ 500472, '^\\s*', 'abc', '-abc' ],
	[ 500474, '\\b', 'ab cd', '-ab- -cd-' ],
	[ 500478, '(?<=a)', 'aab', 'a-a-b' ],
	[ 500480, 'a??', 'aab', '-----b-' ],
	[ 500476, '\\bsecret', 'secretsecret', '--' ],
)),
# \K in a lookahead ends the match before its start. PCRE1 (and PCRE2 before
# 10.38) accept the pattern: the rewrite must still move on (x-aby, status 409).
# Later PCRE2 releases reject it: the pattern comes from a macro so that it is
# compiled at request time, and MSC_PCRE_ERROR is set instead (status 403).
# CI's regression job builds with PCRE2 only, so the 409 path runs only on
# --with-pcre builds (or with a PCRE2 older than 10.38). The error log must
# show which path was taken: rule 500348, or the compile error for this very
# pattern (not any other failure; the error log escapes the backslash).
{
	type => "misc",
	comment => "rsub (match that ends before it starts)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule STREAM_INPUT_BODY "\@rsub s/%{REQUEST_HEADERS.X-Pattern}/-/" "phase:2,pass,nolog,t:none,id:500347"
		SecRule STREAM_INPUT_BODY "\@streq x-aby" "phase:2,deny,status:409,id:500348"
		SecRule TX:MSC_PCRE_ERROR "!\@streq 0" "phase:2,deny,status:403,id:500349"
	),
	match_log => {
		error => [ qr/\[id "500348"\]|Error compiling pattern \(offset \d+\): \\+K is not allowed in lookarounds/, 1 ],
	},
	match_response => {
		status => qr/^(403|409)$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Content-Type" => "text/plain",
			"X-Pattern" => "(?=ab\\K)",
		],
		"xaby",
	),
},
# A body that fills its buffer (not NUL-terminated in --enable-large-stream-input builds).
# This proves something only with --enable-large-stream-input: in other builds the
# stream buffer is terminated and the test passes without the fix too.
{
	type => "misc",
	comment => "rsub (body that fills its allocation is not extended)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule STREAM_INPUT_BODY "\@rsub s/foo/bar/" "phase:2,pass,nolog,id:500334"
		SecRule STREAM_INPUT_BODY "\@rx [^A]" "phase:2,deny,status:403,id:500335"
	),
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/plain",
		],
		"A" x 4088,
	),
},
# Many matches: the rest of the body is not measured again before each one.
# 8 MB: about 0.1 s with the fix; without it every match measures the rest of the body
# (about 4 MB on average, 1.4 million times): no response within 180 s in our runs
# (58 s for 4 MB). The test accepts up to 59999999 usec (60 s), to leave room for
# loaded CI runners and for sanitizer or valgrind builds.
{
	type => "misc",
	comment => "rsub (8 MB upload with 1398101 matches)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule STREAM_INPUT_BODY "\@rsub s/secret/public/" "phase:2,pass,nolog,id:500336"
	),
	match_log => {
		debug => [ qr/Operator completed in (?:\d{1,7}|[1-5]\d{7}) usec\./, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "multipart/form-data; boundary=xyz",
		],
		"--xyz\r\nContent-Disposition: form-data; name=\"f\"; filename=\"notes.txt\"\r\n\r\n"
		. ("secret" x 1398101) . "\r\n--xyz--\r\n",
	),
},
# A pattern with a macro is compiled for each request. Two requests through the
# same rule at the same time (threads of the worker MPM that the regression
# httpd loads) must each use their own pattern, also while the other request
# ends. The first client gets a large body rewritten (it stays in the
# substitution loop for a while) and, until its response arrives, small
# requests with another value of the macro pass through the same rule.
# The page must come back whole, with only its own pattern replaced.
# If no second request was answered while the first one was in progress, the
# run proves nothing: the case then fails as inconclusive.
#
# The harness evaluates this file as a list of test hashes, so a helper
# cannot be defined with "my" before the list. It is a named sub inside
# do { ...; () }, which adds no element to the list.
do {
	# Sends $first_request and, until its response arrives (at most 60 s),
	# $second_request again and again, each on a new connection and waiting
	# for its response. Returns the first response ("" if the connection was
	# closed without one) and the number of second requests answered in the
	# meantime: a second response counts only if the first response has not
	# arrived by the time it is read, so a server that answers the requests
	# one after the other gives 0 (inconclusive).
	sub rsub_race {
		my ($first_request, $second_request) = @_;
		require IO::Socket::INET;
		require IO::Select;
		my $server = "$ENV{SERVER_NAME}:$ENV{SERVER_PORT}";
		my $deadline = time() + 60;
		my $first = IO::Socket::INET->new($server) or die "connect: $!";
		print $first $first_request;
		my $replied = IO::Select->new($first);
		my $overlaps = 0;
		until ($replied->can_read(0.002) or time() > $deadline) {
			my $second = IO::Socket::INET->new($server) or die "connect: $!";
			print $second $second_request;
			my @answer = <$second>;
			$overlaps++ if @answer and not $replied->can_read(0);
		}
		my $response = "";
		while ($replied->can_read(1) and time() <= $deadline) {
			last unless sysread($first, $response, 65536, length($response));
		}
		return ($response, $overlaps);
	}
	();
},
{
	type => "misc",
	comment => "rsub (pattern with a macro, concurrent requests, response body)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		# "null": the regression httpd has no mod_mime, so static files carry no Content-Type
		SecResponseBodyMimeType text/plain null
		SecResponseBodyLimit 4194304
		SecStreamOutBodyInspection On
		SecContentInjection On
		SecRule STREAM_OUTPUT_BODY "\@rsub s/%{ARGS.w}/X/" "phase:4,pass,nolog,t:none,id:500360"
	),
	test => sub {
		# 4 MB, 400000 matches (under SecResponseBodyLimit): large enough
		# that second requests get through while it is rewritten
		my $pairs = 400000;
		open(my $page, ">", "$ENV{HTDOCS}/rsub-race.txt") or die $!;
		print $page "aaaa bbbb " x $pairs;
		close $page;
		my ($response, $overlaps) = eval {
			rsub_race(
				"GET /rsub-race.txt?w=aaaa HTTP/1.0\r\n\r\n",
				"GET /test.txt?w=bbbb HTTP/1.0\r\n\r\n");
		};
		my $error = $@;
		unlink("$ENV{HTDOCS}/rsub-race.txt");
		die $error if $error;

		my ($status) = $response =~ m/^HTTP\/1\.\d (\d+)/;
		(my $body = $response) =~ s/^.*?\r\n\r\n//s;
		my $aaaa_left = () = $body =~ /aaaa/g;
		my $bbbb_left = () = $body =~ /bbbb/g;
		msg("first client: status " . ($status // "none") . ", " . length($body)
			. " body bytes, $aaaa_left x aaaa left, $bbbb_left x bbbb left;"
			. " $overlaps second requests answered meanwhile");
		if ($overlaps == 0) {
			msg("inconclusive: no second request overlapped the first one");
			return 1;
		}
		return (defined $status && $status == 200 && $aaaa_left == 0
			&& $bbbb_left == $pairs && length($body) == 7 * $pairs) ? 0 : 1;
	},
},
# The same on the request body. Rule 500362 rewrites it; rule 500363 rejects a
# body in which aaaa is left or bbbb was replaced too ("X X").
{
	type => "misc",
	comment => "rsub (pattern with a macro, concurrent requests, request body)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyNoFilesLimit 4194304
		SecStreamInBodyInspection On
		SecRule STREAM_INPUT_BODY "\@rsub s/%{ARGS.w}/X/" "phase:2,pass,nolog,t:none,id:500362"
		SecRule STREAM_INPUT_BODY "\@rx aaaa|X X" "phase:2,deny,status:403,nolog,t:none,id:500363"
	),
	test => sub {
		my $body = "aaaa bbbb " x 200000;
		my ($response, $overlaps) = rsub_race(
			"POST /test.txt?w=aaaa HTTP/1.0\r\nContent-Type: text/plain\r\n"
				. "Content-Length: " . length($body) . "\r\n\r\n" . $body,
			"POST /test.txt?w=bbbb HTTP/1.0\r\nContent-Type: text/plain\r\n"
				. "Content-Length: 4\r\n\r\nbbbb");
		my ($status) = $response =~ m/^HTTP\/1\.\d (\d+)/;
		msg("first client: status " . ($status // "none (connection closed)")
			. "; $overlaps second requests answered meanwhile");
		if ($overlaps == 0) {
			msg("inconclusive: no second request overlapped the first one");
			return 1;
		}
		return (defined $status && $status == 200) ? 0 : 1;
	},
},
# A macro that expands to the empty string: no pattern, the rule fails and the
# body is left unchanged (rule 500365 would answer 403 otherwise).
# Parity test: passes without the fix too (covers the empty-pattern branch)
{
	type => "misc",
	comment => "rsub (pattern with a macro that expands to nothing)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule STREAM_INPUT_BODY "\@rsub s/%{REQUEST_HEADERS.X-Secret}/public/" "phase:2,pass,nolog,t:none,id:500364"
		SecRule STREAM_INPUT_BODY "!\@streq a secret b" "phase:2,deny,status:403,id:500365"
	),
	match_log => {
		debug => [ qr/Operator error: Internal Error: regex data is null\./, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/plain",
		],
		"a secret b",
	),
},
# The d flag escapes every regex metacharacter of the macro values, so request
# data quoted in the pattern is replaced literally. The data used to change the
# pattern: "*" made it fail to compile, "^", "$" and "{n}" made it never match,
# "|" split it into alternatives.
{
	type => "misc",
	comment => "rsub (d flag, macro data with * ^ \$ | { })",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule ARGS_GET:cut "\@rx ." "id:500370,phase:1,pass,nolog,setvar:tx.cut=%{MATCHED_VAR}"
		SecRule STREAM_INPUT_BODY "\@rsub s/%{tx.cut}/x/d" "id:500371,phase:2,pass,nolog,t:none"
		SecRule STREAM_INPUT_BODY "\@streq a=x&b=1" "id:500372,phase:2,deny,status:403"
	),
	match_log => {
		debug => [ qr/Escaping pattern \[\\\*\\\^\\\$\\\|\\\{1\\\}\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?cut=%2a%5e%24%7c%7b1%7d",
		[
			"Content-Type" => "text/plain",
		],
		"a=*^\$|{1}&b=1",
	),
},
# Backspace and vertical tab are written as \x08 and \x0b: in a regex, \b is a word
# boundary and \v any vertical white space, so the pattern built from this data
# did not match it.
{
	type => "misc",
	comment => "rsub (d flag, macro data with vertical tab and backspace)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule ARGS_GET:cut "\@rx ." "id:500373,phase:1,pass,nolog,setvar:tx.cut=%{MATCHED_VAR}"
		SecRule STREAM_INPUT_BODY "\@rsub s/%{tx.cut}/x/d" "id:500374,phase:2,pass,nolog,t:none"
		SecRule STREAM_INPUT_BODY "\@rx ^a=\\n-\\x08&b=x\$" "id:500375,phase:2,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?cut=%0b-%08",
		[
			"Content-Type" => "text/plain",
		],
		"a=\n-\x08&b=\x0b-\x08",
	),
},
# With "|" escaped, request data can no longer make the pattern match the empty
# string. Before, "a|" matched the empty string, which the rewrite loop never got
# past.
{
	type => "misc",
	comment => "rsub (d flag, macro data that would match the empty string)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule ARGS_GET:cut "\@rx ." "id:500376,phase:1,pass,nolog,setvar:tx.cut=%{MATCHED_VAR}"
		SecRule STREAM_INPUT_BODY "\@rsub s/%{tx.cut}/x/d" "id:500377,phase:2,pass,nolog,t:none"
		SecRule STREAM_INPUT_BODY "\@streq xb ab" "id:500378,phase:2,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?cut=a%7c",
		[
			"Content-Type" => "text/plain",
		],
		"a|b ab",
	),
},
# With d, only the values of the macros are matched literally. The text written
# in the rule keeps its old escaping: "^", "$" and "|" there are regex syntax,
# while a "|" in the macro value is a literal.
{
	type => "misc",
	comment => "rsub (d flag, anchors and alternation in the rule's own pattern)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule STREAM_INPUT_BODY "\@rsub s/^%{REQUEST_HEADERS.X-A}|%{REQUEST_HEADERS.X-B}\$/x/d" "id:500379,phase:2,pass,nolog,t:none"
		SecRule STREAM_INPUT_BODY "\@streq x s|t end x" "id:500380,phase:2,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/plain",
			"X-A" => "s|t",
			"X-B" => "end",
		],
		"s|t s|t end end",
	),
},
# With d, a missing macro value can leave only the rule's own syntax ("|"
# here). An empty match does not count, so the other value is still replaced
# and nothing is put in between the bytes.
{
	type => "misc",
	comment => "rsub (d flag, a missing macro value does not make the pattern match the empty string)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule STREAM_INPUT_BODY "\@rsub s/%{REQUEST_HEADERS.X-A}|%{REQUEST_HEADERS.X-B}/x/d" "id:500482,phase:2,pass,nolog,t:none"
		SecRule STREAM_INPUT_BODY "\@streq my x" "id:500483,phase:2,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/plain",
			"X-B" => "secret",
		],
		"my secret",
	),
},
# With d, ". ( ) [ ] + ?" written in the rule are literals, as they always were, in a
# pattern with a macro. A pattern without a macro is compiled as it is, d or not
# (as in 2.9.15; changing it is planned for the next feature release).
{
	type => "misc",
	comment => "rsub (d flag, a dot in the rule's own pattern is still a literal)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule STREAM_INPUT_BODY "\@rsub s/a.%{REQUEST_HEADERS.X-A}/x/d" "id:500470,phase:2,pass,nolog,t:none"
		SecRule STREAM_INPUT_BODY "\@streq x axb" "id:500471,phase:2,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/plain",
			"X-A" => "b",
		],
		"a.b axb",
	),
},
# The d flag escapes the expanded data by its length: a NUL byte is matched as
# \x00 instead of ending the pattern (the pattern used to be just "a", which
# replaced every "a" and left the NUL byte and "b" in the body).
{
	type => "misc",
	comment => "rsub (d flag, macro data with a NUL byte)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule ARGS_GET:cut "\@rx ." "id:500381,phase:1,pass,nolog,setvar:tx.cut=%{MATCHED_VAR}"
		SecRule STREAM_INPUT_BODY "\@rsub s/%{tx.cut}/x/d" "id:500382,phase:2,pass,nolog,t:none"
		SecRule STREAM_INPUT_BODY "\@streq a=x&b=ab" "id:500383,phase:2,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?cut=a%00b",
		[
			"Content-Type" => "text/plain",
		],
		"a=a\x00b&b=ab",
	),
},
# A leading NUL byte used to empty the pattern: the rule failed ("regex data is
# null") and the body went through unchanged.
{
	type => "misc",
	comment => "rsub (d flag, macro data that starts with a NUL byte)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule ARGS_GET:cut "\@rx ." "id:500384,phase:1,pass,nolog,setvar:tx.cut=%{MATCHED_VAR}"
		SecRule STREAM_INPUT_BODY "\@rsub s/%{tx.cut}/x/d" "id:500385,phase:2,pass,nolog,t:none"
		SecRule STREAM_INPUT_BODY "\@streq a=x&b=1" "id:500386,phase:2,deny,status:403"
	),
	match_log => {
		debug => [ qr/Escaping pattern \[\\x00secret\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?cut=%00secret",
		[
			"Content-Type" => "text/plain",
		],
		"a=\x00secret&b=1",
	),
},
# Without the d flag a pattern with a macro is compiled as a C string: a NUL
# byte in the expanded data used to cut it short ("se" here, so the body became
# "a=x\0cret"). It is refused like a pattern that does not compile:
# MSC_PCRE_ERROR is set and the body is unchanged.
{
	type => "misc",
	comment => "rsub (pattern with a macro with a NUL byte, no d flag)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule ARGS_GET:cut "\@rx ." "id:500387,phase:1,pass,nolog,setvar:tx.cut=%{MATCHED_VAR}"
		SecRule STREAM_INPUT_BODY "\@rsub s/%{tx.cut}/x/" "id:500388,phase:2,pass,nolog,t:none"
		SecRule STREAM_INPUT_BODY "!\@rx ^a=se\\x00cret\$" "id:500389,phase:2,deny,status:500"
		SecRule TX:MSC_PCRE_ERROR "!\@streq 0" "id:500390,phase:2,deny,status:403"
	),
	match_log => {
		error => [ qr/Error compiling pattern \(offset 2\): the expanded pattern contains a NUL byte/, 1 ],
		-error => [ qr/Rule processing failed/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?cut=se%00cret",
		[
			"Content-Type" => "text/plain",
		],
		"a=se\x00cret",
	),
},
# The same with the NUL byte first: the pattern used to be empty, and the rule
# failed ("regex data is null"); now it is refused like the case above.
{
	type => "misc",
	comment => "rsub (pattern with a macro that starts with a NUL byte, no d flag)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRule ARGS_GET:cut "\@rx ." "id:500402,phase:1,pass,nolog,setvar:tx.cut=%{MATCHED_VAR}"
		SecRule STREAM_INPUT_BODY "\@rsub s/%{tx.cut}/x/" "id:500403,phase:2,pass,nolog,t:none"
		SecRule STREAM_INPUT_BODY "!\@rx ^a=\\x00secret\$" "id:500404,phase:2,deny,status:500"
		SecRule TX:MSC_PCRE_ERROR "!\@streq 0" "id:500405,phase:2,deny,status:403"
	),
	match_log => {
		error => [ qr/Error compiling pattern \(offset 0\): the expanded pattern contains a NUL byte/, 1 ],
		-error => [ qr/Rule processing failed/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?cut=%00secret",
		[
			"Content-Type" => "text/plain",
		],
		"a=\x00secret",
	),
},
# Replacements longer than their match: the output buffer grows several times
# (1.2 MB from 200 KB) and the rewrite goes on where it was.
# Parity test: passes without the fix too (the fix removes the restarts from
# the beginning, not a wrong result)
{
	type => "misc",
	comment => "rsub (output much longer than the input)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyNoFilesLimit 1048576
		SecStreamInBodyInspection On
		SecRule STREAM_INPUT_BODY "\@rsub s/(a)/<\\\\\\\\1\\\\\\\\1\\\\\\\\1\\\\\\\\1>/" "phase:2,pass,nolog,t:none,id:500399"
		SecRule STREAM_INPUT_BODY "!\@eq 1200000" "phase:2,deny,status:500,t:length,id:500400"
		SecRule STREAM_INPUT_BODY "\@rx (?:^|>)(?!<aaaa>|\$)" "phase:2,deny,status:403,t:none,id:500401"
	),
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/plain",
		],
		"a" x 200000,
	),
},
