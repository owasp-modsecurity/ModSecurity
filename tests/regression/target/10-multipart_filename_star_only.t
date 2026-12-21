### GHSA-6vc5: a multipart part with filename* but no non-empty filename

#
{
	type => "misc",
	comment => "filename* only: control, a plain form field is valid (1/10)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		error => [ qr/data "RE 0, IP 0, SE 0"/s, 1 ],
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
			"Content-Length" => q(89),
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="q"
			Content-Type: text/plain

			x.txt
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "filename* only: a part with filename* and no filename is an invalid part (MULTIPART_STRICT_ERROR) (2/10)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		error => [ qr/data "RE 0, IP 1, SE 1"/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(113),
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="q"; filename*=UTF-8''x.txt
			Content-Type: text/plain

			x.txt
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "filename* only: filename=\"\" next to filename* is an invalid part (3/10)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		error => [ qr/data "RE 0, IP 1, SE 1"/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(126),
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="q"; filename=""; filename*=UTF-8''x.txt
			Content-Type: text/plain

			x.txt
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "filename* only: filename* before a non-empty filename is valid (4/10)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		error => [ qr/data "RE 0, IP 0, SE 0"/s, 1 ],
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
			"Content-Length" => q(131),
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="q"; filename*=UTF-8''x.txt; filename="x.txt"
			Content-Type: text/plain

			x.txt
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "filename* only: filename and filename* both present is valid (5/10)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		error => [ qr/data "RE 0, IP 0, SE 0"/s, 1 ],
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
			"Content-Length" => q(131),
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="q"; filename="x.txt"; filename*=UTF-8''x.txt
			Content-Type: text/plain

			x.txt
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "filename* only: the part stays a form field (ARGS_POST:q set, FILES:q not set) (6/10)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule ARGS_POST:q "\@streq attack" "id:2,phase:2,deny,status:403,log,t:none,chain"
		SecRule &FILES:q "\@eq 0" "t:none"
	),
	match_log => {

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
			"Content-Length" => q(114),
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="q"; filename*=UTF-8''x.txt
			Content-Type: text/plain

			attack
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "filename* only: filename=\"\" next to filename* stays a file (FILES:q set) (7/10)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule &FILES:q "\@eq 1" "id:2,phase:2,deny,status:403,log,t:none"
	),
	match_log => {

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
			"Content-Length" => q(131),
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="q"; filename=""; filename*=UTF-8''shell.php
			Content-Type: text/plain

			attack
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "filename* only: an empty filename* value without filename is an invalid part too (8/10)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		debug => [ qr/Multipart: Warning: filename\* without a non-empty filename in Content-Disposition, part "q"\./s, 1 ],
		error => [ qr/data "RE 0, IP 1, SE 1"/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(108),
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="q"; filename*=UTF-8''
			Content-Type: text/plain

			x.txt
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "filename* only: the warning names the part, not the decoded filename* value (CR/LF) (9/10)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		debug => [ qr/Multipart: Warning: filename\* without a non-empty filename in Content-Disposition, part "q"\./s, 1 ],
		error => [ qr/data "RE 0, IP 1, SE 1"/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(120),
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="q"; filename*=UTF-8''a%0d%0ab.txt
			Content-Type: text/plain

			x.txt
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "filename* only: a non-empty filename next to filename* stays a file (FILES:q set) (10/10)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule &FILES:q "\@eq 1" "id:2,phase:2,deny,status:403,log,t:none"
	),
	match_log => {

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
			"Content-Length" => q(132),
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="q"; filename="x.txt"; filename*=UTF-8''x.txt
			Content-Type: text/plain

			attack
			--b--
		),
	    ),
	),
},
