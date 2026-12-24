### Whitespace around the media type of the response Content-Type
#
# The media type is compared with SecResponseBodyMimeType without the
# optional whitespace around it, so "text/html ; charset=utf-8" is inspected
# as text/html.
#
# The cases write pages into htdocs in prerun. They are removed when the
# harness exits, whatever the outcome: an END block inside do { ...; () },
# which adds no element to the list of tests.
do {
	END { unlink(map { "$ENV{HTDOCS}/$_" } qw(ct-ws-space.html ct-ws-tab.html ct-ws-trailing.html ct-ws-other.html ct-ws-leading.html)); }
	();
},

{
	type => "config",
	comment => "SecResponseBodyMimeType with a space before the ; of the Content-Type",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecRule RESPONSE_BODY "LEAKED" "phase:4,deny,status:403,id:500990"
		<Files ct-ws-space.html>
			ForceType "text/html ; charset=utf-8"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">", "$ENV{HTDOCS}/ct-ws-space.html") or return 1;
		print $fh "<html><body><p>LEAKED</p></body></html>\n";
		close($fh);
		return 0;
	},
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 4\).*\[id "500990"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/ct-ws-space.html",
	),
},
{
	type => "config",
	comment => "SecResponseBodyMimeType with a tab before the ; of the Content-Type",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecRule RESPONSE_BODY "LEAKED" "phase:4,deny,status:403,id:500991"
		<Files ct-ws-tab.html>
			ForceType "text/html\t;charset=utf-8"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">", "$ENV{HTDOCS}/ct-ws-tab.html") or return 1;
		print $fh "<html><body><p>LEAKED</p></body></html>\n";
		close($fh);
		return 0;
	},
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 4\).*\[id "500991"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/ct-ws-tab.html",
	),
},
{
	type => "config",
	comment => "SecResponseBodyMimeType with a space after the media type and no parameters",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecRule RESPONSE_BODY "LEAKED" "phase:4,deny,status:403,id:500992"
		<Files ct-ws-trailing.html>
			ForceType "text/html "
		</Files>
	),
	prerun => sub {
		open(my $fh, ">", "$ENV{HTDOCS}/ct-ws-trailing.html") or return 1;
		print $fh "<html><body><p>LEAKED</p></body></html>\n";
		close($fh);
		return 0;
	},
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 4\).*\[id "500992"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/ct-ws-trailing.html",
	),
},
{
	type => "config",
	comment => "SecResponseBodyMimeType: a type that is not listed stays uninspected",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecResponseBodyMimeType text/plain
		SecRule RESPONSE_BODY "LEAKED" "phase:4,deny,status:403,id:500993"
		<Files ct-ws-other.html>
			ForceType "text/html ; charset=utf-8"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">", "$ENV{HTDOCS}/ct-ws-other.html") or return 1;
		print $fh "<html><body><p>LEAKED</p></body></html>\n";
		close($fh);
		return 0;
	},
	match_log => {
		debug => [ qr/Not buffering response body for unconfigured MIME type "text\/html"\./, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/ct-ws-other.html",
	),
},
{
	type => "config",
	comment => "SecResponseBodyMimeType with a tab before the media type",
	conf => qq(
		SecRuleEngine On
		SecResponseBodyAccess On
		SecResponseBodyMimeType text/html
		SecRule RESPONSE_BODY "LEAKED" "phase:4,deny,status:403,id:500994"
		<Files ct-ws-leading.html>
			ForceType "\ttext/html; charset=utf-8"
		</Files>
	),
	prerun => sub {
		open(my $fh, ">", "$ENV{HTDOCS}/ct-ws-leading.html") or return 1;
		print $fh "<html><body><p>LEAKED</p></body></html>\n";
		close($fh);
		return 0;
	},
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 4\).*\[id "500994"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/ct-ws-leading.html",
	),
},
