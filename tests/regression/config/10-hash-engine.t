### Tests for the hash engine (SecHashEngine and friends)

# Some cases below write pages into htdocs in prerun. They are removed when the
# harness exits, whatever the outcome: an END block inside do { ...; () },
# which adds no element to the list of tests.
do {
	END { unlink(map { "$ENV{HTDOCS}/$_" } qw(hash-links.html hash-many-links.html)); }
	();
},

# A response over the limit, with the hash engine on, that is then denied in
# phase 4: the HTML tree must not be freed twice (the hash engine used to run
# on the partial body; it no longer does, the case stays as a regression test).
{
	type => "config",
	comment => "SecHashEngine (phase 4 deny of a partial response)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecResponseBodyLimit 100
		SecResponseBodyLimitAction ProcessPartial
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		SecRule RESPONSE_BODY "LEAKED" "phase:4,deny,id:500400"
		<Files hash-links.html>
			ForceType text/html
		</Files>
	),
	prerun => sub {
		open(my $fh, ">", "$ENV{HTDOCS}/hash-links.html") or return 1;
		print $fh "<html><head><title>links</title></head><body>\n"
			. "<p>LEAKED</p>\n"
			. "<a href=\"/absolute.php?id=1\">absolute</a>\n"
			. "<a href=\"relative.php?id=2\">relative</a>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 4\)/, 1 ],
		-error => [ qr/exit signal|double free/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
		-content => qr/LEAKED/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-links.html",
	),
},

# The same response fetched through a proxy action: phase 4 is skipped after
# the interception, no rule denies; the end of the response must not free the
# HTML tree a second time.
{
	type => "config",
	comment => "SecHashEngine (proxy action, partial response)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecResponseBodyLimit 100
		SecResponseBodyLimitAction ProcessPartial
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		SecRule REQUEST_URI "\@streq /hash-proxy.html" "phase:1,proxy:'http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-links.html',id:500401"
		<Files hash-links.html>
			ForceType text/html
		</Files>
	),
	prerun => sub {
		open(my $fh, ">", "$ENV{HTDOCS}/hash-links.html") or return 1;
		print $fh "<html><head><title>links</title></head><body>\n"
			. "<p>LEAKED</p>\n"
			. "<a href=\"/absolute.php?id=1\">absolute</a>\n"
			. "<a href=\"relative.php?id=2\">relative</a>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_log => {
		error => [ qr/Access denied using proxy to \(phase 1\)/, 1 ],
		-error => [ qr/exit signal|double free/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-proxy.html",
	),
},

# A larger page fetched through a proxy action, with phase 5 rules on the
# bodies: the partial branch has already flattened the body and sent it, so the
# end of the response must not flatten the (now empty) brigade again. If it does,
# RESPONSE_BODY becomes empty and STREAM_OUTPUT_BODY keeps the hashed length of
# the inspected part over a new, uninitialised buffer of the limit's size (a
# heap over-read; AddressSanitizer reports it, a normal build sees garbage).
# The hash engine is not run on the partial body (it is sent unchanged, so the
# hashed copy and the Content-Length it would set are of no use): no html tree
# is built for the front request at all, at the partial branch or at the end.
{
	type => "config",
	comment => "SecHashEngine (proxy action, partial response, phase 5 bodies)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecResponseBodyLimit 100
		SecResponseBodyLimitAction ProcessPartial
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		SecRule REQUEST_URI "\@streq /hash-proxy.html" "phase:1,proxy:'http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-many-links.html',id:500404"
		SecRule RESPONSE_BODY "\@eq 100" "phase:5,t:none,t:length,chain,log,pass,id:500405,msg:'Phase 5 sees the inspected part'"
			SecRule STREAM_OUTPUT_BODY "\@contains <title>links</title>" "t:none"
		<Files hash-many-links.html>
			ForceType text/html
		</Files>
	),
	prerun => sub {
		open(my $fh, ">", "$ENV{HTDOCS}/hash-many-links.html") or return 1;
		print $fh "<html><head><title>links</title></head><body>\n";
		print $fh "<a href=\"/item.php?id=1\">item</a>\n" for (1 .. 2000);
		print $fh "</body></html>\n";
		close($fh);
		return 0;
	},
	match_log => {
		# the hash engine does not run on the partial body, which is sent as it is
		-debug => [ qr/\[\/hash-proxy\.html\]\[4\] (?:Hash completed in|init_response_body_html_parser)/, 1 ],
		# in the front request (the backend request runs the rule too), RESPONSE_BODY
		# is the inspected part (not empty) and STREAM_OUTPUT_BODY a plain copy of it
		error => [ qr/\[id "500405"\].*\[uri "\/hash-proxy\.html"\]/, 1 ],
		-error => [ qr/exit signal|double free/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-proxy.html",
	),
},

# A larger page fetched through a proxy action arrives in several brigades:
# the unchanged, complete body is sent with its own Content-Length, not with
# one for a hashed copy of the inspected part (the hash engine is not run on a
# partial body).
{
	type => "config",
	comment => "SecHashEngine (proxy action, partial response, Content-Length)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecResponseBodyLimit 100
		SecResponseBodyLimitAction ProcessPartial
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		SecRule REQUEST_URI "\@streq /hash-proxy.html" "phase:1,proxy:'http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-many-links.html',id:500402"
		<Files hash-many-links.html>
			ForceType text/html
		</Files>
	),
	prerun => sub {
		open(my $fh, ">", "$ENV{HTDOCS}/hash-many-links.html") or return 1;
		print $fh "<html><head><title>links</title></head><body>\n";
		print $fh "<a href=\"/item.php?id=1\">item</a>\n" for (1 .. 2000);
		print $fh "</body></html>\n";
		close($fh);
		return 0;
	},
	match_log => {
		# the hash engine does not run on the partial body
		-debug => [ qr/\[\/hash-proxy\.html\]\[4\] Hash completed in/, 1 ],
		error => [ qr/Access denied using proxy to \(phase 1\)/, 1 ],
		-error => [ qr/exit signal|double free/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/\A<html><head><title>links<\/title><\/head><body>\n(?:<a href="\/item\.php\?id=1">item<\/a>\n){2000}<\/body><\/html>\n\z/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-proxy.html",
	),
},

# The same page fetched through a proxy action with content to prepend: the
# prepend removes Content-Length, the response arrives in several brigades,
# and no Content-Length for a hashed copy of the inspected part is sent with
# the complete body.
{
	type => "config",
	comment => "SecHashEngine (proxy action, partial response without Content-Length)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecResponseBodyLimit 100
		SecResponseBodyLimitAction ProcessPartial
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		SecRule REQUEST_URI "\@streq /hash-proxy.html" "phase:1,proxy:'http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-many-links.html',prepend:'PREPEND',id:500403"
		<Files hash-many-links.html>
			ForceType text/html
		</Files>
	),
	prerun => sub {
		open(my $fh, ">", "$ENV{HTDOCS}/hash-many-links.html") or return 1;
		print $fh "<html><head><title>links</title></head><body>\n";
		print $fh "<a href=\"/item.php?id=1\">item</a>\n" for (1 .. 2000);
		print $fh "</body></html>\n";
		close($fh);
		return 0;
	},
	match_log => {
		# the hash engine does not run on the partial body
		-debug => [ qr/\[\/hash-proxy\.html\]\[4\] Hash completed in/, 1 ],
		error => [ qr/Access denied using proxy to \(phase 1\)/, 1 ],
		-error => [ qr/exit signal|double free/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/\APREPEND<html><head><title>links<\/title><\/head><body>\n(?:<a href="\/item\.php\?id=1">item<\/a>\n){2000}<\/body><\/html>\n\z/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-proxy.html",
	),
},

# A response under the limit is buffered whole: the hash engine runs on it and
# the hashed body is sent (the partial cases above must not take this path).
{
	type => "config",
	comment => "SecHashEngine (response under the limit is hashed)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecResponseBodyLimitAction ProcessPartial
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-links.html>
			ForceType text/html
		</Files>
	),
	prerun => sub {
		open(my $fh, ">", "$ENV{HTDOCS}/hash-links.html") or return 1;
		print $fh "<html><head><title>links</title></head><body>\n"
			. "<a href=\"/absolute.php?id=1\">absolute</a>\n"
			. "<a href=\"relative.php?id=2\">relative</a>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_log => {
		-error => [ qr/exit signal|double free/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="[^"]*absolute\.php\?id=1[^"]*crypt=[^"]+".*href="[^"]*relative\.php\?id=2[^"]*crypt=[^"]+"/s,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-links.html",
	),
},

# The hash engine on, but no SecHashMethod* for the page: the links are parsed
# and none is hashed. The HTML tree used to be left allocated (one per such
# response, until the process ended); it is now freed when the transaction
# ends. The harness cannot see the leak, but the case runs the new free and
# would catch it freeing the tree twice.
{
	type => "config",
	comment => "SecHashEngine (no hash method for the page)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		<Files hash-links.html>
			ForceType text/html
		</Files>
	),
	prerun => sub {
		open(my $fh, ">", "$ENV{HTDOCS}/hash-links.html") or return 1;
		print $fh "<html><head><title>links</title></head><body>\n"
			. "<a href=\"/absolute.php?id=1\">absolute</a>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_log => {
		# the tree is built, no link is hashed
		debug => [ qr/Successfully html parser generated\./, 1 ],
		-debug => [ qr/Hash completed/, 1 ],
		-error => [ qr/exit signal|double free/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/<a href="\/absolute\.php\?id=1">absolute<\/a>/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-links.html",
	),
},
