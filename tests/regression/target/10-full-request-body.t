### FULL_REQUEST holds the request body for every body processor

# The body part of FULL_REQUEST must be the stored request body, whichever
# processor parsed it (or none did), and wherever it is stored (memory or
# disk). A marker that is only in the body must be found.
{
	type => "target",
	comment => "FULL_REQUEST holds a multipart body",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule FULL_REQUEST "\@contains MARKER_IN_BODY" "id:500300,phase:2,deny,status:403,t:none"
	),
	match_log => {
		debug => [ qr/Target value: "POST \/test.txt HTTP\/1.1\\n\\n.*Content-Type: multipart\/form-data; boundary=0000\\n.*\\n\\n--0000\\r\\nContent-Disposition: form-data; name="a"\\r\\n\\r\\nMARKER_IN_BODY\\r\\n--0000--\\r\\n/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "multipart/form-data; boundary=0000",
		],
		qq(--0000\r\nContent-Disposition: form-data; name="a"\r\n\r\nMARKER_IN_BODY\r\n--0000--\r\n),
	),
},
{
	type => "target",
	comment => "FULL_REQUEST holds a JSON body",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^application/json" \\
			"id:500301,phase:1,pass,nolog,t:none,t:lowercase,ctl:requestBodyProcessor=JSON"
		SecRule FULL_REQUEST "\@contains MARKER_IN_BODY" "id:500302,phase:2,deny,status:403,t:none"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		q({"a":"MARKER_IN_BODY"}),
	),
},
{
	type => "target",
	comment => "FULL_REQUEST holds an XML body",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^text/xml" \\
			"id:500303,phase:1,pass,nolog,t:none,t:lowercase,ctl:requestBodyProcessor=XML"
		SecRule FULL_REQUEST "\@contains MARKER_IN_BODY" "id:500304,phase:2,deny,status:403,t:none"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/xml",
		],
		q(<a>MARKER_IN_BODY</a>),
	),
},
{
	type => "target",
	comment => "FULL_REQUEST holds a body without a processor",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule FULL_REQUEST "\@contains MARKER_IN_BODY" "id:500305,phase:2,deny,status:403,t:none"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/plain",
		],
		"a=MARKER_IN_BODY",
	),
},
# The body is larger than SecRequestBodyInMemoryLimit and is stored on disk.
# The marker is near its end.
{
	type => "target",
	comment => "FULL_REQUEST holds a multipart body stored on disk",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyInMemoryLimit 1024
		SecTmpDir "$ENV{TEMP_DIR}"
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule FULL_REQUEST "\@contains MARKER_IN_BODY" "id:500306,phase:2,deny,status:403,t:none"
	),
	match_log => {
		debug => [ qr/Request too large to store in memory, switching to disk/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "multipart/form-data; boundary=0000",
		],
		qq(--0000\r\nContent-Disposition: form-data; name="a"\r\n\r\n)
		. ("A" x 20000) . "MARKER_IN_BODY"
		. qq(\r\n--0000--\r\n),
	),
},
# FULL_REQUEST_LENGTH evaluated between two FULL_REQUEST rules must not
# change the reused FULL_REQUEST value: the marker at the end of the body is
# still found.
{
	type => "target",
	comment => "FULL_REQUEST after FULL_REQUEST_LENGTH keeps the end of the body",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule FULL_REQUEST "\@contains MARKER_START" "id:500310,phase:2,pass,nolog,t:none"
		SecRule FULL_REQUEST_LENGTH "\@gt 0" "id:500311,phase:2,pass,nolog"
		SecRule FULL_REQUEST "\@contains MARKER_END" "id:500312,phase:2,deny,status:403,t:none"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "multipart/form-data; boundary=0000",
		],
		qq(--0000\r\nContent-Disposition: form-data; name="a"\r\n\r\nMARKER_START\r\n--0000\r\nContent-Disposition: form-data; name="b"\r\n\r\nMARKER_END\r\n--0000--\r\n),
	),
},
# FULL_REQUEST in phase 1 (before the body is read) and in phase 2 of the
# same transaction: the phase 2 value holds the body.
{
	type => "target",
	comment => "FULL_REQUEST in phase 1 and phase 2",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule FULL_REQUEST "\@contains MARKER_IN_BODY" "id:500313,phase:1,deny,status:401,t:none"
		SecRule FULL_REQUEST "\@contains MARKER_IN_BODY" "id:500314,phase:2,deny,status:403,t:none"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "multipart/form-data; boundary=0000",
		],
		qq(--0000\r\nContent-Disposition: form-data; name="a"\r\n\r\nMARKER_IN_BODY\r\n--0000--\r\n),
	),
},
# A transformation in one rule does not change the value a later rule sees.
{
	type => "target",
	comment => "FULL_REQUEST with t:lowercase, then without a transformation",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule FULL_REQUEST "\@contains marker_in_body" "id:500315,phase:2,pass,nolog,t:none,t:lowercase"
		SecRule FULL_REQUEST "\@contains MARKER_IN_BODY" "id:500316,phase:2,deny,status:403,t:none"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "multipart/form-data; boundary=0000",
		],
		qq(--0000\r\nContent-Disposition: form-data; name="a"\r\n\r\nMARKER_IN_BODY\r\n--0000--\r\n),
	),
},
# FULL_REQUEST through a macro, after a rule on FULL_REQUEST.
{
	type => "target",
	comment => "FULL_REQUEST in a macro after a rule on FULL_REQUEST",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule FULL_REQUEST "\@contains MARKER_IN_BODY" "id:500317,phase:2,pass,nolog,t:none"
		SecAction "id:500318,phase:2,pass,nolog,setvar:tx.full=%{FULL_REQUEST}"
		SecRule TX:full "\@contains MARKER_IN_BODY" "id:500319,phase:2,deny,status:403,t:none"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "multipart/form-data; boundary=0000",
		],
		qq(--0000\r\nContent-Disposition: form-data; name="a"\r\n\r\nMARKER_IN_BODY\r\n--0000--\r\n),
	),
},
# Control: a body without the marker must not match.
{
	type => "target",
	comment => "FULL_REQUEST without the marker in a multipart body",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule FULL_REQUEST "\@contains MARKER_IN_BODY" "id:500307,phase:2,deny,status:403,t:none"
	),
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "multipart/form-data; boundary=0000",
		],
		qq(--0000\r\nContent-Disposition: form-data; name="a"\r\n\r\nSOMETHING_ELSE\r\n--0000--\r\n),
	),
},
# FULL_REQUEST named twice in one rule and in a second rule: every copy holds
# the body.
{
	type => "target",
	comment => "FULL_REQUEST evaluated several times in one transaction",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule FULL_REQUEST|FULL_REQUEST "\@contains MARKER_IN_BODY" "id:500308,phase:2,pass,log,t:none"
		SecRule FULL_REQUEST "\@contains MARKER_IN_BODY" "id:500309,phase:2,deny,status:403,t:none"
	),
	match_log => {
		error => [ qr/id "500308".*id "500308".*id "500309"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "multipart/form-data; boundary=0000",
		],
		qq(--0000\r\nContent-Disposition: form-data; name="a"\r\n\r\nMARKER_IN_BODY\r\n--0000--\r\n),
	),
},
