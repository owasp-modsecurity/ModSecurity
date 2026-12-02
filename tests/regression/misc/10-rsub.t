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
# Partial rewrite: the replacements made before the limit is hit are kept, the data after the last successful match is copied unchanged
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
# Parity test: passes without the fix too (covers the request-time compile of an escaped macro pattern)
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
# Parity test: passes without the fix too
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
	prerun => sub {
		open(my $page, ">", "$ENV{HTDOCS}/rsub-nul.html") or die $!;
		print $page "<p>first half</p>\0<p>second half</p>\n";
		close $page;
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/\A<p>first half<\/p>\0<p>second half<\/p>\n\z/,
	},
	test => sub {
		# Remove the page again (runs only when the response matched)
		unlink("$ENV{HTDOCS}/rsub-nul.html");
		return 0;
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/rsub-nul.html",
	),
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
	prerun => sub {
		open(my $page, ">", "$ENV{HTDOCS}/rsub-limit.html") or die $!;
		print $page "secret tail <!-- " . ("A" x 5000) . " -->\n";
		close $page;
		return 0;
	},
	match_log => {
		debug => [ qr/PCRE limits exceeded/, 1 ],
		error => [ qr/\[id "500351"\]/, 1 ],
		-debug => [ qr/Operator rsub succeeded/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/\Apublic tail <!-- A{5000} -->\n\z/,
	},
	test => sub {
		# Remove the page again (runs only when the response matched)
		unlink("$ENV{HTDOCS}/rsub-limit.html");
		return 0;
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/rsub-limit.html",
	),
},
# More groups than the ovector holds (msc_regexec_capture() returns 0): \1..\9 are still set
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
# For this pattern the result is the same as Perl's s/x*/-/g; patterns that prefer the
# empty match (lazy ?? or *?) give a different result than Perl.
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
# \K in a lookahead ends the match before its start. PCRE1 (and PCRE2 before
# 10.38) accept the pattern: the rewrite must still move on (x-aby, status 409).
# Later PCRE2 releases reject it: the pattern comes from a macro so that it is
# compiled at request time, and MSC_PCRE_ERROR is set instead (status 403).
# CI's regression job builds with PCRE2 only, so the 409 path runs only on
# --with-pcre builds (or with a PCRE2 older than 10.38). The error log must show which path was taken: rule 500348,
# or the compile error for this very pattern (not any other failure; the error
# log escapes the backslash).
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
# 8 MB: about 0.1 s with the fix, minutes when every match measures the rest of the body.
# The test accepts up to 9999999 usec (10 s), to leave room for slow or sanitizer builds.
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
		debug => [ qr/Operator completed in \d{1,7} usec\./, 1 ],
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
