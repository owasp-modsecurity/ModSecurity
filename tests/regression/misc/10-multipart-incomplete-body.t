### A multipart body that is not complete (no closing delimiter, or cut
### by SecRequestBodyLimitAction ProcessPartial).
#
# The body is not rejected with a 500 any more: REQBODY_ERROR is set and
# the rules in phase 2 decide. The fields of the parts that were fully
# received must still be in ARGS, and MULTIPART_STRICT_ERROR must be set,
# so that neither the ARGS rules nor rule 200003 are bypassed. None of the
# rules below looks at REQBODY_ERROR.

{
	type => "misc",
	comment => "multipart incomplete body (final boundary missing, ARGS of the complete parts)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRule ARGS:a "\@streq attack" "id:500511,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/Final boundary missing/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XXX),
		],
		normalize_raw_request_data(
			q(
				--XXX
				Content-Disposition: form-data; name="a"

				attack
				--XXX
				Content-Disposition: form-data; name="b"

				x
			),
		),
	),
},

{
	type => "misc",
	comment => "multipart incomplete body (final boundary missing, ARGS_NAMES of the complete parts)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRule ARGS_NAMES "\@streq evil" "id:500512,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/Final boundary missing/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XXX),
		],
		normalize_raw_request_data(
			q(
				--XXX
				Content-Disposition: form-data; name="evil"

				x
				--XXX
				Content-Disposition: form-data; name="b"

				x
			),
		),
	),
},

{
	type => "misc",
	comment => "multipart incomplete body (cut by ProcessPartial, ARGS of the complete parts)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRequestBodyLimit 131072
		SecRequestBodyLimitAction ProcessPartial
		SecRule ARGS:a "\@streq attack" "id:500513,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/Final boundary missing/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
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
				Content-Disposition: form-data; name="a"

				attack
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
	comment => "multipart incomplete body (final boundary missing, MULTIPART_STRICT_ERROR)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500514,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/Final boundary missing/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XXX),
		],
		normalize_raw_request_data(
			q(
				--XXX
				Content-Disposition: form-data; name="a"

				x
			),
		),
	),
},

{
	type => "misc",
	comment => "multipart incomplete body (cut by ProcessPartial, MULTIPART_STRICT_ERROR)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRequestBodyLimit 131072
		SecRequestBodyLimitAction ProcessPartial
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500515,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/Final boundary missing/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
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
	comment => "multipart incomplete body (no boundaries found, MULTIPART_STRICT_ERROR)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 4
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500516,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/No boundaries found in payload/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=XXX),
		],
		"x",
	),
},
