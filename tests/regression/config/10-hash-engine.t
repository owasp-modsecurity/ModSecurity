### Tests for the hash engine (SecHashEngine and friends)

# Some cases below write pages into htdocs in prerun. They are removed when the
# harness exits, whatever the outcome: an END block inside do { ...; () },
# which adds no element to the list of tests.
do {
	END { unlink(map { "$ENV{HTDOCS}/$_" } qw(hash-links.html hash-many-links.html hash-large.html hash-latin1.html hash-err-start.html hash-err-end.html hash-sjis.html hash-sjis-hdr.html hash-utf8.html hash-1252.html hash-sjis-ref.html hash-ascii.html hash-iso.html hash-sjis-q.html hash-two.html hash-ref-decl.html hash-cp932.html hash-bad-utf8.html hash-nocs.html hash-xsjis.html hash-ce.hxe hash-bom.html hash-u16.html hash-esc.html hash-adc.html hash-u16h.html hash-bom16.html hash-u8h.html hash-l1h.html hash-overlong.html hash-late.html hash-prescan.html hash-nul.html hash-empty.html hash-ascii-u8.html hash-bomle.html hash-u16nobom.html hash-he-space.html hash-link-cs.html hash-push.html hash-cache.html hash-cache-esc.html hash-bomh.html hash-bomx.html hash-xcs.html hash-pcs.html hash-qcs.html hash-bcs.html hash-comma.html hash-ctl.html hash-bsl.html hash-cl.html hash-nomethod.html hash-nomethod-ce.hxe hash-nomethod-loc.html)); require File::Path; File::Path::remove_tree("$ENV{TEMP_DIR}/hash-cache", "$ENV{TEMP_DIR}/hash-cl-cache"); }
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

# The hash engine on, but no SecHashMethod* for the page. The HTML tree used
# to be built and left allocated (one per such response, until the process
# ended). The page is now not parsed at all: nothing on it can be hashed, and
# the decisions not to rewrite a page are logged at level 3, which must not
# happen for every HTML response (the last three cases of this file).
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
		# the page is not parsed, no link is hashed
		debug => [ qr/No SecHashMethod applies to the response body, it is not parsed\./, 1 ],
		-debug => [ qr/Successfully html parser generated|Hash completed/, 1 ],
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

# The rewritten page is serialised through a libxml2 output buffer with an
# encoder; it must be flushed and taken whole. Without that, libxml2 2.9 sent
# only the unconverted end of a page over about 4 KB (an attacker could choose
# where it started), and newer libxml2 (2.15.4 checked) sent it without its end.
# A page well over 4 KB: the start (title, first link) and the end (last
# link, </html>) are both there and both links are hashed.
{
	type => "config",
	comment => "SecHashEngine (large page sent whole)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-large.html>
			ForceType text/html
		</Files>
	),
	prerun => sub {
		open(my $fh, ">", "$ENV{HTDOCS}/hash-large.html") or return 1;
		print $fh "<html><head><title>large</title></head><body>\n";
		print $fh "<a href=\"/page.php?id=$_\">link $_</a>\n" for (0 .. 299);
		print $fh "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/<title>large<\/title>.*href="[^"]*page\.php\?id=0&[^"]*crypt=[^"]+".*href="[^"]*page\.php\?id=299&[^"]*crypt=[^"]+">link 299<\/a>.*<\/html>\s*$/s,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-large.html",
	),
},

# A page in ISO-8859-1 (declared in a meta tag): the output keeps the
# encoding (one byte 0xE9, not UTF-8) and is sent whole.
{
	type => "config",
	comment => "SecHashEngine (ISO-8859-1 page sent whole)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-latin1.html>
			ForceType text/html
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-latin1.html") or return 1;
		print $fh "<html><head><meta http-equiv=\"Content-Type\" content=\"text/html; charset=ISO-8859-1\">"
			. "<title>latin1</title></head><body>\n"
			. "<p>caf\xE9</p>\n"
			. "<a href=\"/absolute.php?id=1\">absolute</a>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/<title>latin1<\/title>.*caf\xE9<.*href="[^"]*absolute\.php\?id=1[^"]*crypt=[^"]+".*<\/html>\s*$/s,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-latin1.html",
	),
},

# Phase 4 rules on STREAM_OUTPUT_BODY see the whole rewritten page (content
# injection off: the client gets the original page). They used to see only
# the end of it with libxml2 2.9, and miss its end with newer libxml2.
{
	type => "config",
	comment => "SecHashEngine (STREAM_OUTPUT_BODY rule, text at the start of a large page)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		SecRule STREAM_OUTPUT_BODY "\@contains error in your SQL syntax" "id:500406,phase:4,deny,status:403"
		<Files hash-err-start.html>
			ForceType text/html
		</Files>
	),
	prerun => sub {
		open(my $fh, ">", "$ENV{HTDOCS}/hash-err-start.html") or return 1;
		print $fh "<html><head><title>err</title></head><body>\n" . "<p>error in your SQL syntax</p>\n" . "<a href=\"/page.php?id=1\">link</a>\n"
			. join("", map { "<p>Paragraph $_ of a page that is long enough</p>\n" } (1 .. 120))
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-err-start.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (STREAM_OUTPUT_BODY rule, text at the end of a large page)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		SecRule STREAM_OUTPUT_BODY "\@contains error in your SQL syntax" "id:500407,phase:4,deny,status:403"
		<Files hash-err-end.html>
			ForceType text/html
		</Files>
	),
	prerun => sub {
		open(my $fh, ">", "$ENV{HTDOCS}/hash-err-end.html") or return 1;
		print $fh "<html><head><title>err</title></head><body>\n" . "<a href=\"/page.php?id=1\">link</a>\n"
			. join("", map { "<p>Paragraph $_ of a page that is long enough</p>\n" } (1 .. 120)) . "<p>error in your SQL syntax</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-err-end.html",
	),
},


# The page keeps its encoding and its declaration. It is rewritten only in
# an encoding where libxml2's output means the same to a browser: UTF-8
# (declared, valid), ISO-8859-1/windows-1252 (declared), or ASCII with
# character references for a plain ASCII body. Any other page (Shift_JIS,
# GBK, Big5..., no declaration, unknown charset) is sent unchanged, without
# hashes: re-encoding it could change bytes in the ASCII range (a Shift_JIS
# trail byte 0x5C, a yen sign written as 0x5C) and end a script string.
{
	type => "config",
	comment => "SecHashEngine (Shift_JIS page with non-ASCII bytes: sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-sjis.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-sjis.html") or return 1;
		print $fh "<html><head><meta http-equiv=\"Content-Type\" content=\"text/html; charset=Shift_JIS\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<script>var query = \"\x95\x5c\\\"-alert`1`//\"; document.title = query;</script>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	# logged at level 3: reaches the error log with the debug log off
	match_log => {
		error => [ qr/html_page_encoding: Charset \[Shift_JIS\] cannot be kept, the response is not rewritten\./, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/charset=Shift_JIS.*href="\/page\.php\?id=1".*var query = "\x95\x5c\x5c\x22-alert/s,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-sjis.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (charset=Shift_JIS in the header, ASCII page: backslashes stay)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-sjis-hdr.html>
			ForceType "text/html; charset=Shift_JIS"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-sjis-hdr.html") or return 1;
		print $fh "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<script>var q = \"a\\\" in{},location=name//\";</script>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/crypt=.*var q = "a\x5c\x22 in/s,
		-content => qr/\xc2\xa5|\xa5/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-sjis-hdr.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (UTF-8 page declared in a meta element keeps its bytes and charset)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-utf8.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-utf8.html") or return 1;
		print $fh "<html><head><meta charset=\"utf-8\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>Menu du caf\xc3\xa9 &eacute; &#165;</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/<meta charset="utf-8">.*crypt=.*Menu du caf\xc3\xa9 \xc3\xa9 \xc2\xa5/s,
		-content => qr/charset="?ISO-8859-1/i,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-utf8.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (windows-1252 page keeps bytes 0x80-0xFF)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-1252.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-1252.html") or return 1;
		print $fh "<html><head><meta charset=\"windows-1252\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>" . join("", map { chr } (0x80 .. 0xff)) . "</p>\n"
			. "<script>var s = \"" . join("", map { chr } (0x80 .. 0xff)) . "\";</script>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/<meta charset="windows-1252">.*crypt=.*<p>\x80\x81[\x80-\xff]{124}\xfe\xff<\/p>\s*<script>var s = "\x80\x81[\x80-\xff]{124}\xfe\xff";/s,
		-content => qr/charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-1252.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (character references on an ASCII Shift_JIS page stay references)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-sjis-ref.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-sjis-ref.html") or return 1;
		print $fh "<html><head><meta http-equiv=\"Content-Type\" content=\"text/html; charset=Shift_JIS\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<button onclick=\"go('&#233;\\&#39;-alert(1)//')\">b</button><button onclick=\"go('&#165;\\&#39;-alert(1)//')\">c</button><p>&nbsp;&copy;</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/charset=Shift_JIS.*crypt=.*go\('&#233;\x5c.*go\('&#165;\x5c/s,
		-content => qr/[\x80-\xff]|go\('\x5c\x5c|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-sjis-ref.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (no charset anywhere, ASCII page: rewritten without a declaration)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-ascii.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-ascii.html") or return 1;
		print $fh "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf&#233; &nbsp;</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/crypt=.*caf&#233;/s,
		-content => qr/charset=|[\x80-\xff]/i,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-ascii.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (no charset anywhere, non-ASCII page: sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-iso.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-iso.html") or return 1;
		print $fh "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xe9</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1".*caf\xe9/s,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-iso.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (quoted charset in http-equiv: Shift_JIS page sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-sjis-q.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-sjis-q.html") or return 1;
		print $fh "<html><head><meta http-equiv=\"Content-Type\" content=\"text/html; charset = 'Shift_JIS'\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<script>var q = \"\x95\x5c\\\"-x//\";</script>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1".*var q = "\x95\x5c\x5c\x22/s,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-sjis-q.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (two different declarations: page sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-two.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-two.html") or return 1;
		print $fh "<html><head><meta charset=\"utf-8\"><meta http-equiv=\"Content-Type\" content=\"text/html; charset=Shift_JIS\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xc3\xa9</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1"/,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-two.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (declaration with a character reference: page sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-ref-decl.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-ref-decl.html") or return 1;
		print $fh "<html><head><meta charset=\"&#117;tf-8\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xc3\xa9</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1"/,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-ref-decl.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (label browsers do not know (cp932): page sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-cp932.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-cp932.html") or return 1;
		print $fh "<html><head><meta charset=\"cp932\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>\x95\x5c</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1"/,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-cp932.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (meta charset utf-8 with invalid UTF-8: page sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-bad-utf8.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-bad-utf8.html") or return 1;
		print $fh "<html><head><meta charset=\"utf-8\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<script>var q = \"\xe3\\\"-x//\";</script>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1"/,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-bad-utf8.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (unknown charset in the header, non-ASCII page: sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-nocs.html>
			ForceType "text/html; charset=x-no-such-charset"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-nocs.html") or return 1;
		print $fh "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xe9</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1"/,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-nocs.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (charset=x-sjis in the header, non-ASCII page: sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-xsjis.html>
			ForceType "text/html; charset=x-sjis"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-xsjis.html") or return 1;
		print $fh "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<script>var q = \"\x95\x5c\\\" in{}//\";</script>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/var q = "\x95\x5c\x5c\x22 in/s,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-xsjis.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (Content-Encoding set: page sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<IfModule !mime_module>
			LoadModule mime_module $ENV{MODULES_DIR}/mod_mime.so
			TypesConfig /dev/null
		</IfModule>
		AddEncoding x-test .hxe
		<Files hash-ce.hxe>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-ce.hxe") or return 1;
		print $fh "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>x</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	# logged at level 3: reaches the error log with the debug log off
	match_log => {
		error => [ qr/init_response_body_html_parser: Content-Encoding \[[^\]]*\], the response is not rewritten\./, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1"/,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-ce.hxe",
	),
},
{
	type => "config",
	comment => "SecHashEngine (UTF-8 byte order mark on a UTF-8 page: rewritten as UTF-8, mark kept)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-bom.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-bom.html") or return 1;
		print $fh "\xef\xbb\xbf" . "<html><head><meta charset=\"utf-8\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xc3\xa9 &#165;</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/^\xef\xbb\xbf<.*crypt=.*caf\xc3\xa9 \xc2\xa5/s,
		-content => qr/\xef\xbb\xbf.*\xef\xbb\xbf|charset="?ISO-8859-1/s,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-bom.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (UTF-8 byte order mark decides over charset=ISO-8859-1 in the header: rewritten as UTF-8)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-bomh.html>
			ForceType "text/html; charset=ISO-8859-1"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-bomh.html") or return 1;
		print $fh "\xef\xbb\xbf" . "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xc3\xa9 &#165;</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/^\xef\xbb\xbf.*crypt=.*caf\xc3\xa9 \xc2\xa5/s,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-bomh.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (UTF-8 byte order mark on a page that is not UTF-8: sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-bomx.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-bomx.html") or return 1;
		print $fh "\xef\xbb\xbf" . "<html><head><meta charset=\"utf-8\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xe9</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	# logged at level 3: reaches the error log with the debug log off
	match_log => {
		error => [ qr/html_page_encoding: UTF-8 byte order mark on a body that is not UTF-8, the response is not rewritten\./, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/^\xef\xbb\xbf<html>.*href="\/page\.php\?id=1".*caf\xe9/s,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-bomx.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (x-charset=utf-8 in the header is no charset: the meta Shift_JIS decides, page sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-xcs.html>
			ForceType "text/html; x-charset=utf-8"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-xcs.html") or return 1;
		print $fh "<html><head><meta charset=\"shift_jis\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xc3\xa9</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	# logged at level 3: reaches the error log with the debug log off
	match_log => {
		error => [ qr/html_page_encoding: Charset \[shift_jis\] cannot be kept, the response is not rewritten\./, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1".*caf\xc3\xa9/s,
		-content => qr/crypt=/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-xcs.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (charset inside another parameter value is ignored, the first charset parameter decides: page sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-pcs.html>
			ForceType "text/html; foo=charset=utf-8; charset=shift_jis"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-pcs.html") or return 1;
		print $fh "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xc3\xa9 x</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	# logged at level 3: reaches the error log with the debug log off
	match_log => {
		error => [ qr/html_page_encoding: Charset \[shift_jis\] cannot be kept, the response is not rewritten\./, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1".*caf\xc3\xa9/s,
		-content => qr/crypt=/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-pcs.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (quoted charset parameter in the header: rewritten)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-qcs.html>
			ForceType "text/html; charset=\\"utf-8\\""
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-qcs.html") or return 1;
		print $fh "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xc3\xa9 &#165;</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/crypt=.*caf\xc3\xa9 \xc2\xa5/s,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-qcs.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (Content-Type that is not a MIME type: non-ASCII page sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html@
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-bcs.html>
			ForceType "text/html@; charset=utf-8"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-bcs.html") or return 1;
		print $fh "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xc3\xa9 &#165;</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	# logged at level 3: reaches the error log with the debug log off
	match_log => {
		error => [ qr/html_page_encoding: Charset \[none\] cannot be kept, the response is not rewritten\./, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1".*caf\xc3\xa9 &#165;/s,
		-content => qr/crypt=/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-bcs.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (two media types in Content-Type, a browser can take the second charset: page sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-comma.html>
			ForceType "text/html;charset=utf-8;a=b, text/html;charset=shift_jis"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-comma.html") or return 1;
		print $fh "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xc3\xa9 &#165;</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	# logged at level 3: reaches the error log with the debug log off
	match_log => {
		error => [ qr/html_page_encoding: Charset \[none\] cannot be kept, the response is not rewritten\./, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1".*caf\xc3\xa9 &#165;/s,
		-content => qr/crypt=/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-comma.html",
	),
},
# A control character cannot reach a client in an httpd response header, but
# the module reads the header before httpd checks it (and IIS or the
# standalone build may not check it at all).
{
	type => "config",
	comment => "SecHashEngine (charset value with a control character is skipped, the next charset parameter decides)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		<Files hash-ctl.html>
			ForceType "text/html; charset=\\"x\x01\\"; charset=utf-8"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-ctl.html") or return 1;
		print $fh "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xc3\xa9 &#165;</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	# httpd refuses to send a header with a control character (500), after
	# the module has read it: the decision is checked in the debug log.
	match_log => {
		debug => [ qr/init_response_body_html_parser: Parsing as \[UTF-8\], writing as \[UTF-8\]\./, 1 ],
		-debug => [ qr/cannot be kept/, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-ctl.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (backslash escape in a quoted charset value: rewritten)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-bsl.html>
			ForceType "text/html; charset=\\"utf\\-8\\""
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-bsl.html") or return 1;
		print $fh "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xc3\xa9 &#165;</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/crypt=.*caf\xc3\xa9 \xc2\xa5/s,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-bsl.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (meta charset utf-16 is read as UTF-8)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-u16.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-u16.html") or return 1;
		print $fh "<html><head><meta charset=\"utf-16\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xc3\xa9 &eacute;</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/<meta charset="utf-16">.*crypt=.*caf\xc3\xa9 \xc3\xa9/s,
		-content => qr/charset="?ISO-8859-1/i,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-u16.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (&#27; on an ASCII ISO-2022-JP page: no ESC byte is sent)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-esc.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-esc.html") or return 1;
		print $fh "<html><head><meta charset=\"ISO-2022-JP\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<button onclick=\"go('&#27;(J\\&#39;-alert(1)//')\">b</button>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	# libxml2 2.14 and later decode the reference to ESC, and the page is
	# then sent unchanged (logged at level 3); older versions drop it, and
	# the page is rewritten without it. Either way no ESC byte goes out.
	match_log => {
		-error => [ qr/Unable to inject hash/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1/,
		-content => qr/\x1b/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-esc.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (AddDefaultCharset Shift_JIS decides over a meta utf-8: page sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		AddDefaultCharset Shift_JIS
		<Files hash-adc.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-adc.html") or return 1;
		print $fh "<html><head><meta charset=\"utf-8\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<script>var q = \"\xc3\x81\\\"-x//\";</script>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1"/,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-adc.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (charset=utf-16 in the header, ASCII page: sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-u16h.html>
			ForceType "text/html; charset=utf-16"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-u16h.html") or return 1;
		print $fh "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>x</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1"/,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-u16h.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (UTF-16 byte order mark: page sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-bom16.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-bom16.html") or return 1;
		print $fh "\xfe\xff<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>x</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/^\xfe\xff/,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-bom16.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (charset=utf-8 in the header, valid UTF-8 page: rewritten)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-u8h.html>
			ForceType "text/html; charset=utf-8"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-u8h.html") or return 1;
		print $fh "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xc3\xa9 &#165;</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/crypt=.*caf\xc3\xa9 \xc2\xa5/s,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-u8h.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (charset=ISO-8859-1 in the header: bytes unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-l1h.html>
			ForceType "text/html; charset=ISO-8859-1"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-l1h.html") or return 1;
		print $fh "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xe9</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/crypt=.*caf\xe9</s,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-l1h.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (overlong UTF-8 on a utf-8 page: sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-overlong.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-overlong.html") or return 1;
		print $fh "<html><head><meta charset=\"utf-8\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>\xc0\xaf</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1"/,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-overlong.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (declaration after the first 1024 bytes: page sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-late.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-late.html") or return 1;
		print $fh "<html><head><!-- xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx --><meta charset=\"utf-8\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xc3\xa9</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1"/,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-late.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (other charset in a script within 1024 bytes: page sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-prescan.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-prescan.html") or return 1;
		print $fh "<html><head><script>var t = '<meta charset=Shift_JIS>';</script><meta charset=\"utf-8\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xc3\xa9</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1"/,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-prescan.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (NUL byte in the first 1024 bytes: page sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-nul.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-nul.html") or return 1;
		print $fh "<html><head><meta charset=\"utf-8\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>\x00caf\xc3\xa9</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	# logged at level 3: reaches the error log with the debug log off
	match_log => {
		error => [ qr/html_page_encoding: NUL byte, the response is not rewritten\./, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1"/,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-nul.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (empty meta charset: page sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-empty.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-empty.html") or return 1;
		print $fh "<html><head><meta charset=\"\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xc3\xa9</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1"/,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-empty.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (ASCII page with a meta utf-8: written as ASCII)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-ascii-u8.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-ascii-u8.html") or return 1;
		print $fh "<html><head><meta charset=\"utf-8\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf&#233;</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/<meta charset="utf-8">.*crypt=.*caf&#233;/s,
		-content => qr/[\x80-\xff]/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-ascii-u8.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (UTF-16LE byte order mark: page sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-bomle.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-bomle.html") or return 1;
		print $fh "\xff\xfe<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>x</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/^\xff\xfe/,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-bomle.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (UTF-16 page without a byte order mark: sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-u16nobom.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-u16nobom.html") or return 1;
		print $fh join("\x00", split(//, "<?xml version=\"1.0\" encoding=\"UTF-16LE\"?>")) . "\x00"
			. "<html><body><a href=\"/page.php?id=1\">l</a></body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/^<\x00\?\x00x\x00m\x00l.*href="\/page\.php\?id=1"/s,
		-content => qr/crypt=/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-u16nobom.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (http-equiv value with a space is ignored by browsers: page sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-he-space.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-he-space.html") or return 1;
		print $fh "<html><head><meta http-equiv=\" content-type\" content=\"text/html; charset=utf-8\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xc3\xa9</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1"/,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-he-space.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (charset only in a link element within 1024 bytes: page sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-link-cs.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-link-cs.html") or return 1;
		print $fh "<html><head><link rel=\"x\" charset=\"utf-8\"><!-- xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx --><meta charset=\"utf-8\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xc3\xa9</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1"/,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-link-cs.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (rewrite would move the meta past 1024 bytes: page sent unchanged)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-push.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-push.html") or return 1;
		print $fh "<html><head><!-- xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx --><meta charset=\"utf-8\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xc3\xa9</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1"/,
		-content => qr/crypt=|charset="?ISO-8859-1/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-push.html",
	),
},
# The hash engine no longer writes its own Content-Type ("text/html;UTF-8",
# without "charset="). httpd replaced it in the response, but mod_cache stored
# it, so every later client got it from the cache: a rewritten page, and also
# a page the engine then sent unchanged (its meta element would have moved
# past the first 1024 bytes). Two requests: the first one
# (in prerun) fills the cache, the second one is answered from it.
{
	type => "config",
	comment => "SecHashEngine (mod_cache: a rewritten page keeps its Content-Type)",
	conf => qq(
		<IfModule !cache_module>
			LoadModule cache_module $ENV{MODULES_DIR}/mod_cache.so
		</IfModule>
		<IfModule !cache_disk_module>
			LoadModule cache_disk_module $ENV{MODULES_DIR}/mod_cache_disk.so
		</IfModule>
		CacheRoot $ENV{TEMP_DIR}/hash-cache
		CacheEnable disk /
		CacheHeader On
		CacheDefaultExpire 600
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-cache.html>
			ForceType "text/html; charset=utf-8"
		</Files>
	),
	prerun => sub {
		use File::Path qw(remove_tree make_path);
		remove_tree("$ENV{TEMP_DIR}/hash-cache");
		make_path("$ENV{TEMP_DIR}/hash-cache") or return 1;
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-cache.html") or return 1;
		print $fh "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "</body></html>\n";
		close($fh);
		# a day old: mod_cache then treats the stored copy as fresh
		utime(time - 86400, time - 86400, "$ENV{HTDOCS}/hash-cache.html") or return 1;
		my $r = LWP::UserAgent->new->request(HTTP::Request->new(
			GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-cache.html"));
		return ($r->code == 200 && $r->content =~ /crypt=/) ? 0 : 1;
	},
	match_response => {
		status => qr/^200$/,
		content => qr/crypt=/,
		raw => qr/^X-Cache: HIT.*^Content-Type: text\/html; charset=utf-8\r?$|^Content-Type: text\/html; charset=utf-8\r?\n.*^X-Cache: HIT/msi,
		-raw => qr/^Content-Type: (?!text\/html; charset=utf-8\r?$)/mi,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-cache.html",
	),
},
{
	type => "config",
	comment => "SecHashEngine (mod_cache: a page sent unchanged after the rewrite keeps its Content-Type)",
	conf => qq(
		<IfModule !cache_module>
			LoadModule cache_module $ENV{MODULES_DIR}/mod_cache.so
		</IfModule>
		<IfModule !cache_disk_module>
			LoadModule cache_disk_module $ENV{MODULES_DIR}/mod_cache_disk.so
		</IfModule>
		CacheRoot $ENV{TEMP_DIR}/hash-cache
		CacheEnable disk /
		CacheHeader On
		CacheDefaultExpire 600
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		<Files hash-cache-esc.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		use File::Path qw(remove_tree make_path);
		remove_tree("$ENV{TEMP_DIR}/hash-cache");
		make_path("$ENV{TEMP_DIR}/hash-cache") or return 1;
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-cache-esc.html") or return 1;
		print $fh "<html><head><!-- " . ("x" x 960) . " --><meta charset=\"utf-8\"><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xc3\xa9</p>\n"
			. "</body></html>\n";
		close($fh);
		# a day old: mod_cache then treats the stored copy as fresh
		utime(time - 86400, time - 86400, "$ENV{HTDOCS}/hash-cache-esc.html") or return 1;
		my $r = LWP::UserAgent->new->request(HTTP::Request->new(
			GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-cache-esc.html"));
		return ($r->code == 200 && $r->content !~ /crypt=/) ? 0 : 1;
	},
	# the first request (prerun) went out unchanged: the rewrite would move
	# the meta element past the first 1024 bytes
	match_log => {
		error => [ qr/The rewritten page contains ESC, or a browser would not find its charset, the response is not rewritten\./, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/caf\xc3\xa9/,
		-content => qr/crypt=/,
		raw => qr/^X-Cache: HIT.*^Content-Type: text\/html\r?$|^Content-Type: text\/html\r?\n.*^X-Cache: HIT/msi,
		-raw => qr/^Content-Type: (?!text\/html\r?$)/mi,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-cache-esc.html",
	),
},
# SecContentInjection Off: the rewritten page is not sent, so the original
# Content-Length must stay. On a direct response httpd's content-length
# filter recomputes the header, which hides a wrong value; with mod_cache in
# the chain the header set by the hash engine reaches the client.
{
	type => "config",
	comment => "SecHashEngine (SecContentInjection Off: Content-Length of the original page)",
	conf => qq(
		<IfModule !cache_module>
			LoadModule cache_module $ENV{MODULES_DIR}/mod_cache.so
		</IfModule>
		<IfModule !cache_disk_module>
			LoadModule cache_disk_module $ENV{MODULES_DIR}/mod_cache_disk.so
		</IfModule>
		CacheRoot $ENV{TEMP_DIR}/hash-cl-cache
		CacheEnable disk /
		CacheHeader On
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection Off
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashHref "\\.php"
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		<Files hash-cl.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		use File::Path qw(remove_tree make_path);
		remove_tree("$ENV{TEMP_DIR}/hash-cl-cache");
		make_path("$ENV{TEMP_DIR}/hash-cl-cache") or return 1;
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-cl.html") or return 1;
		# 91 bytes
		print $fh "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_log => {
		debug => [ qr/hash_response_body_links: Processed \[1\] links, \[1\] hashed\./, 1 ],
		-debug => [ qr/inject_hashed_response_body: Setting new content value/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/\A<html><head><title>s<\/title><\/head><body>\n<a href="\/page\.php\?id=1">link<\/a>\n<\/body><\/html>\n\z/,
		raw => qr/^Content-Length: 91\r?$/m,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-cl.html",
	),
},

# No SecHashMethod* for the page, and a page the hash engine would not
# rewrite (non-ASCII, no charset anywhere): nothing is logged at level 3, and
# STREAM_OUTPUT_BODY still holds the page for phase 4 rules.
{
	type => "config",
	comment => "SecHashEngine (no hash method, non-ASCII page without a charset: no level-3 message)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecRule STREAM_OUTPUT_BODY "\@contains <p>caf" "id:500460,phase:4,log,pass,msg:'stream output body copied'"
		<Files hash-nomethod.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-nomethod.html") or return 1;
		print $fh "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xe9</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_log => {
		error => [ qr/stream output body copied/, 1 ],
		-error => [ qr/not rewritten/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/\A<html><head><title>s<\/title><\/head><body>\n<a href="\/page\.php\?id=1">link<\/a>\n<p>caf\xe9<\/p>\n<\/body><\/html>\n\z/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-nomethod.html",
	),
},

# The same with Content-Encoding set (the other level-3 decision, in
# init_response_body_html_parser()).
{
	type => "config",
	comment => "SecHashEngine (no hash method, Content-Encoding set: no level-3 message)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		<IfModule !mime_module>
			LoadModule mime_module $ENV{MODULES_DIR}/mod_mime.so
			TypesConfig /dev/null
		</IfModule>
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		AddEncoding x-test .hxe
		<Files hash-nomethod-ce.hxe>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-nomethod-ce.hxe") or return 1;
		print $fh "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_log => {
		debug => [ qr/No SecHashMethod applies to the response body, it is not parsed\./, 1 ],
		-error => [ qr/not rewritten/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/href="\/page\.php\?id=1"/,
		-content => qr/crypt=/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-nomethod-ce.hxe",
	),
},

# Only SecHashMethodRx HashLocation (a response header, not the body), and a
# body method only in another location: the page is not parsed either.
{
	type => "config",
	comment => "SecHashEngine (only HashLocation, body method in another location: page not parsed)",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecContentInjection On
		SecStreamOutBodyInspection On
		SecHashEngine On
		SecHashKey rand KeyOnly
		SecHashMethodRx HashLocation "\\.php"
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		<Location /hash-elsewhere>
			SecHashMethodRx HashHref "\\.php"
		</Location>
		<Files hash-nomethod-loc.html>
			ForceType "text/html"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">:raw", "$ENV{HTDOCS}/hash-nomethod-loc.html") or return 1;
		print $fh "<html><head><title>s</title></head><body>\n"
			. "<a href=\"/page.php?id=1\">link</a>\n"
			. "<p>caf\xe9</p>\n"
			. "</body></html>\n";
		close($fh);
		return 0;
	},
	match_log => {
		debug => [ qr/No SecHashMethod applies to the response body, it is not parsed\./, 1 ],
		-debug => [ qr/Successfully html parser generated/, 1 ],
		-error => [ qr/not rewritten/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
		content => qr/\A<html><head><title>s<\/title><\/head><body>\n<a href="\/page\.php\?id=1">link<\/a>\n<p>caf\xe9<\/p>\n<\/body><\/html>\n\z/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/hash-nomethod-loc.html",
	),
},
