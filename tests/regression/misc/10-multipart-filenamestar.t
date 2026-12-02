
# 
{
	type => "misc",
	comment => "multipart Content-Disposition should allow filename* field (1/7)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRuleEngine On
		SecRule MULTIPART_FILENAME "\@contains 0" "id:1,phase:2,pass,t:trim"
	),
	match_log => {
		debug => [ qr/Target value: "03CB1664.txt"/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(360),
			"Content-Type" => q(multipart/form-data; boundary=--------------------------756b6d74fa1a8ee2),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="name"
			
			test
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="filedata"; filename="03CB1664.txt"; filename*=utf-8''03CB1664.txt
			Content-Type: text/plain
			
			This is a very small test file..
			----------------------------756b6d74fa1a8ee2--
		),
	    ),
	),
},



# 
{
	type => "misc",
	comment => "multipart Content-Disposition should allow filename* field (2/7)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRuleEngine On
		SecRule MULTIPART_FILENAME "\@contains 0" "id:1,phase:2,pass,t:trim"
	),
	match_log => {
		debug => [ qr/Target value: "ab0-_xy.txt"/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(364),
			"Content-Type" => q(multipart/form-data; boundary=--------------------------756b6d74fa1a8ee2),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="name"
			
			test
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="filedata"; filename*= ISO-8859-1''ab0-_xy.txt; filename="ab0-_xy.txt"
			Content-Type: text/plain
			
			This is a very small test file..
			----------------------------756b6d74fa1a8ee2--
		),
	    ),
	),
},



# 
{
	type => "misc",
	comment => "multipart Content-Disposition should allow filename* field (3/7)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRuleEngine On
		SecRule MULTIPART_FILENAME "\@eq 03CB1664.txt" "id:1,phase:2,deny,t:trim"
	),
	match_log => {
		debug => [ qr/Target value: "03CB1664.txt"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(335),
			"Content-Type" => q(multipart/form-data; boundary=--------------------------756b6d74fa1a8ee2),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="name"
			
			test
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="filedata"; filename*=utf-8''03CB1664.txt
			Content-Type: text/plain
			
			This is a very small test file..
			----------------------------756b6d74fa1a8ee2--
		),
	    ),
	),
},



# 
{
	type => "misc",
	comment => "multipart Content-Disposition filename* field expects charset (4/7)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRuleEngine On
		SecRule MULTIPART_FILENAME "\@contains 0" "id:1,phase:2,pass,t:trim"
	),
	match_log => {
		debug => [ qr/Multipart: Invalid Content-Disposition header \(-16/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(355),
			"Content-Type" => q(multipart/form-data; boundary=--------------------------756b6d74fa1a8ee2),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="name"
			
			test
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="filedata"; filename="03CB1664.txt"; filename*=''03CB1664.txt
			Content-Type: text/plain
			
			This is a very small test file..
			----------------------------756b6d74fa1a8ee2--
		),
	    ),
	),
},



# 
{
	type => "misc",
	comment => "multipart Content-Disposition filename* invalid syntax (5/7)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRuleEngine On
		SecRule MULTIPART_FILENAME "\@contains 0" "id:1,phase:2,pass,t:trim"
	),
	match_log => {
		debug => [ qr/Multipart: Invalid Content-Disposition header \(-17/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(359),
			"Content-Type" => q(multipart/form-data; boundary=--------------------------756b6d74fa1a8ee2),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="name"
			
			test
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="filedata"; filename="03CB1664.txt"; filename*=UTF-8'03CB1664.txt
			Content-Type: text/plain
			
			This is a very small test file..
			----------------------------756b6d74fa1a8ee2--
		),
	    ),
	),
},



# 
{
	type => "misc",
	comment => "multipart Content-Disposition filename* value can contain hexa chars (6/7)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRuleEngine On
		SecRule MULTIPART_FILENAME "\@contains 0" "id:1,phase:2,pass,t:trim"
	),
	match_log => {
		debug => [ qr/Multipart: Invalid Content-Disposition header \(-18/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(358),
			"Content-Type" => q(multipart/form-data; boundary=--------------------------756b6d74fa1a8ee2),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="name"
			
			test
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="filedata"; filename="03CB1664.txt"; filename*=utf-8''%61%4G.txt
			Content-Type: text/plain
			
			This is a very small test file..
			----------------------------756b6d74fa1a8ee2--
		),
	    ),
	),
},



# 
{
	type => "misc",
	comment => "multipart Content-Disposition should allow filename* field (7/7)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRuleEngine On
		SecRule REQBODY_ERROR "!\@eq 0" "id:1,phase:2,deny,status:403"
	),
	match_log => {

	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(358),
			"Content-Type" => q(multipart/form-data; boundary=--------------------------756b6d74fa1a8ee2),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="name"
			
			test
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="filedata"; filename="03CB1664.txt"; filename*=utf-8''%61%62.txt
			Content-Type: text/plain
			
			This is a very small test file..
			----------------------------756b6d74fa1a8ee2--
		),
	    ),
	),
},

{
	type => "misc",
	comment => "multipart Content-Disposition filename* value ends where the client ended it",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule MULTIPART_FILENAME "\@streq AAAAA" "id:2,phase:2,pass,log,msg:'file name parsed as sent'"
		SecRule MULTIPART_FILENAME "!\@streq AAAAA" "id:1,phase:2,deny,status:403,msg:'file name is %{MATCHED_VAR}'"
	),
	match_log => {
		error => [ qr/file name parsed as sent/, 1 ],
		-error => [ qr/file name is/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		# This case depends on the APR pool layout. It assumes the stock APR
		# allocator (8 KiB nodes, no APR_POOL_DEBUG; verified with Debian sid's
		# APR package) and the apr_psprintf() growth pattern seen there. The
		# folded header value below is exactly 4096 bytes, the largest value the
		# "Part header too long" check (strlen > MULTIPART_BUF_SIZE in
		# msc_multipart.c) accepts. With another pool layout (APR_POOL_DEBUG
		# gives each allocation its own malloc) the filename* copy is followed
		# by unrelated heap bytes instead of the "N" bytes, so without the fix
		# the case may pass, fail or crash; run it under ASan to catch the
		# over-read there. If that check or MULTIPART_BUF_SIZE changes, the
		# padding below has to follow: otherwise the part is rejected as "Part
		# header too long" (REQBODY_ERROR), MULTIPART_FILENAME stays empty and
		# the case fails.
		"--b\r\n"
		# apr_psprintf() of this folded header leaves 4047 bytes of it in the unused part of a pool node
		. ("N" x 4060) . ": " . ("v" x 10) . "\r\n " . ("d" x 4085) . "\r\n"
		# fills the node in use, so that the filename* value is allocated in that unused part
		. "X-Pad: " . ("x" x 4020) . "\r\n"
		. qq(Content-Disposition: form-data; name="f"; filename*=UTF-8''AAAAA\r\n)
		. "\r\n"
		. "x\r\n"
		. "--b--\r\n",
	),
},


