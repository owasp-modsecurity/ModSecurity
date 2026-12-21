### MULTIPART_UNMATCHED_BOUNDARY
#
# 0: no unmatched boundary
# 1: unmatched boundary, not followed by a valid one
# 2: unmatched boundary followed by a valid one (eg. part data starting with "--")
#
# The basic cases are checked with the 'strict' ("!@eq 0") and the
# 'permissive' ("@eq 1") rule, the others with the rule that tells their
# values apart.
#
# Value 1 remains if no valid boundary follows the unmatched line (broken
# body, REQBODY_ERROR is also set), or if the unmatched line is before the
# first boundary (preamble, MULTIPART_STRICT_ERROR is also set).
# A preamble line keeps the value at 1 for the whole body. A line that
# contains the boundary but does not start with it is counted like an
# unmatched line. Lines after the closing delimiter are not checked.

{
	type => "target",
	comment => "MULTIPART_UNMATCHED_BOUNDARY :: valid body, !\@eq 0",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "!\@eq 0" "id:500401,phase:2,deny,log"
	),
	match_log => {
		debug => [ qr/Target value: "0"/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
	    normalize_raw_request_data(
		q(
			--0000
			Content-Disposition: form-data; name="name"

			Brian Rectanus
			--0000
			Content-Disposition: form-data; name="image"; filename="image.jpg"
			Content-Type: image/jpeg

			BINARYDATA
			--0000--
		),
	    ),
	),
},

{
	type => "target",
	comment => "MULTIPART_UNMATCHED_BOUNDARY :: valid body, \@eq 1",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "\@eq 1" "id:500402,phase:2,deny,log"
	),
	match_log => {
		debug => [ qr/Target value: "0"/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
	    normalize_raw_request_data(
		q(
			--0000
			Content-Disposition: form-data; name="name"

			Brian Rectanus
			--0000
			Content-Disposition: form-data; name="image"; filename="image.jpg"
			Content-Type: image/jpeg

			BINARYDATA
			--0000--
		),
	    ),
	),
},

{
	type => "target",
	comment => "MULTIPART_UNMATCHED_BOUNDARY :: unmatched line not followed by a boundary, !\@eq 0",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "!\@eq 0" "id:500403,phase:2,deny,log"
	),
	match_log => {
		debug => [ qr/Final boundary missing.*Target value: "1".*Rule returned 1\./s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
	    normalize_raw_request_data(
		q(
			--0000
			Content-Disposition: form-data; name="name"

			Brian Rectanus
			--0000
			Content-Disposition: form-data; name="image"; filename="image.jpg"
			Content-Type: image/jpeg

			--BINARYDATA
			more data
		),
	    ),
	),
},

{
	type => "target",
	comment => "MULTIPART_UNMATCHED_BOUNDARY :: unmatched line not followed by a boundary, \@eq 1",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "\@eq 1" "id:500404,phase:2,deny,log"
	),
	match_log => {
		debug => [ qr/Final boundary missing.*Target value: "1".*Rule returned 1\./s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
	    normalize_raw_request_data(
		q(
			--0000
			Content-Disposition: form-data; name="name"

			Brian Rectanus
			--0000
			Content-Disposition: form-data; name="image"; filename="image.jpg"
			Content-Type: image/jpeg

			--BINARYDATA
			more data
		),
	    ),
	),
},

{
	type => "target",
	comment => "MULTIPART_UNMATCHED_BOUNDARY :: part data starts with '--', !\@eq 0",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "!\@eq 0" "id:500405,phase:2,deny,log"
	),
	match_log => {
		debug => [ qr/Target value: "2"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
	    normalize_raw_request_data(
		q(
			--0000
			Content-Disposition: form-data; name="name"

			--Brian Rectanus
			--0000
			Content-Disposition: form-data; name="image"; filename="image.jpg"
			Content-Type: image/jpeg

			BINARYDATA
			--0000--
		),
	    ),
	),
},

{
	type => "target",
	comment => "MULTIPART_UNMATCHED_BOUNDARY :: part data starts with '--', \@eq 1",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "\@eq 1" "id:500406,phase:2,deny,log"
	),
	match_log => {
		debug => [ qr/Target value: "2"/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
	    normalize_raw_request_data(
		q(
			--0000
			Content-Disposition: form-data; name="name"

			--Brian Rectanus
			--0000
			Content-Disposition: form-data; name="image"; filename="image.jpg"
			Content-Type: image/jpeg

			BINARYDATA
			--0000--
		),
	    ),
	),
},

{
	type => "target",
	comment => "MULTIPART_UNMATCHED_BOUNDARY :: '--' in last part, no final CRLF, !\@eq 0",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "!\@eq 0" "id:500407,phase:2,deny,log"
	),
	match_log => {
		debug => [ qr/Target value: "2"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
	    normalize_raw_request_data(
		q(
			--0000
			Content-Disposition: form-data; name="name"

			Brian Rectanus
			--0000
			Content-Disposition: form-data; name="image"; filename="image.jpg"
			Content-Type: image/jpeg

			--BINARYDATA
			--0000--),
	    ),
	),
},

{
	type => "target",
	comment => "MULTIPART_UNMATCHED_BOUNDARY :: '--' in last part, no final CRLF, \@eq 1",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "\@eq 1" "id:500408,phase:2,deny,log"
	),
	match_log => {
		debug => [ qr/Target value: "2"/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
	    normalize_raw_request_data(
		q(
			--0000
			Content-Disposition: form-data; name="name"

			Brian Rectanus
			--0000
			Content-Disposition: form-data; name="image"; filename="image.jpg"
			Content-Type: image/jpeg

			--BINARYDATA
			--0000--),
	    ),
	),
},

{
	type => "target",
	comment => "MULTIPART_UNMATCHED_BOUNDARY :: '--' line before the first boundary, !\@eq 0",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "!\@eq 0" "id:500409,phase:2,deny,log"
	),
	match_log => {
		debug => [ qr/Target value: "1"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
	    normalize_raw_request_data(
		q(
			--preamble
			--0000
			Content-Disposition: form-data; name="name"

			Brian Rectanus
			--0000
			Content-Disposition: form-data; name="image"; filename="image.jpg"
			Content-Type: image/jpeg

			BINARYDATA
			--0000--
		),
	    ),
	),
},

{
	type => "target",
	comment => "MULTIPART_UNMATCHED_BOUNDARY :: '--' line before the first boundary, \@eq 1",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "\@eq 1" "id:500410,phase:2,deny,log"
	),
	match_log => {
		debug => [ qr/Target value: "1"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
	    normalize_raw_request_data(
		q(
			--preamble
			--0000
			Content-Disposition: form-data; name="name"

			Brian Rectanus
			--0000
			Content-Disposition: form-data; name="image"; filename="image.jpg"
			Content-Type: image/jpeg

			BINARYDATA
			--0000--
		),
	    ),
	),
},

{
	type => "target",
	comment => "MULTIPART_UNMATCHED_BOUNDARY :: '--' line before the first boundary and in part data, !\@eq 0",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "!\@eq 0" "id:500411,phase:2,deny,log"
	),
	match_log => {
		debug => [ qr/against MULTIPART_UNMATCHED_BOUNDARY\.\n[^\n]*Target value: "1"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
	    normalize_raw_request_data(
		q(
			--preamble
			--0000
			Content-Disposition: form-data; name="name"

			Brian Rectanus
			--0000
			Content-Disposition: form-data; name="image"; filename="image.jpg"
			Content-Type: image/jpeg

			--BINARYDATA
			--0000
			Content-Disposition: form-data; name="image2"; filename="image2.jpg"
			Content-Type: image/jpeg

			BINARYDATA
			--0000--
		),
	    ),
	),
},

{
	type => "target",
	comment => "MULTIPART_UNMATCHED_BOUNDARY :: '--' line before the first boundary and in part data, \@eq 1",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "\@eq 1" "id:500412,phase:2,deny,log"
	),
	match_log => {
		debug => [ qr/against MULTIPART_UNMATCHED_BOUNDARY\.\n[^\n]*Target value: "1"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
	    normalize_raw_request_data(
		q(
			--preamble
			--0000
			Content-Disposition: form-data; name="name"

			Brian Rectanus
			--0000
			Content-Disposition: form-data; name="image"; filename="image.jpg"
			Content-Type: image/jpeg

			--BINARYDATA
			--0000
			Content-Disposition: form-data; name="image2"; filename="image2.jpg"
			Content-Type: image/jpeg

			BINARYDATA
			--0000--
		),
	    ),
	),
},

{
	type => "target",
	comment => "MULTIPART_UNMATCHED_BOUNDARY :: boundary inside a part data line, valid delimiter after it, !\@eq 0",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "!\@eq 0" "id:500413,phase:2,deny,log"
	),
	match_log => {
		debug => [ qr/against MULTIPART_UNMATCHED_BOUNDARY\.\n[^\n]*Target value: "2"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
	    normalize_raw_request_data(
		q(
			--0000
			Content-Disposition: form-data; name="name"

			foo--0000bar
			--0000
			Content-Disposition: form-data; name="image"; filename="image.jpg"
			Content-Type: image/jpeg

			BINARYDATA
			--0000--
		),
	    ),
	),
},

{
	type => "target",
	comment => "MULTIPART_UNMATCHED_BOUNDARY :: boundary inside a part data line, valid delimiter after it, \@eq 1",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "\@eq 1" "id:500414,phase:2,deny,log"
	),
	match_log => {
		debug => [ qr/against MULTIPART_UNMATCHED_BOUNDARY\.\n[^\n]*Target value: "2"/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
	    normalize_raw_request_data(
		q(
			--0000
			Content-Disposition: form-data; name="name"

			foo--0000bar
			--0000
			Content-Disposition: form-data; name="image"; filename="image.jpg"
			Content-Type: image/jpeg

			BINARYDATA
			--0000--
		),
	    ),
	),
},

{
	type => "target",
	comment => "MULTIPART_UNMATCHED_BOUNDARY :: boundary inside a part data line, no valid delimiter after it, \@eq 1",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "\@eq 1" "id:500415,phase:2,deny,log"
	),
	match_log => {
		debug => [ qr/Final boundary missing.*against MULTIPART_UNMATCHED_BOUNDARY\.\n[^\n]*Target value: "1"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
	    normalize_raw_request_data(
		q(
			--0000
			Content-Disposition: form-data; name="name"

			Brian Rectanus
			--0000
			Content-Disposition: form-data; name="image"; filename="image.jpg"
			Content-Type: image/jpeg

			foo--0000bar
			more data
		),
	    ),
	),
},

{
	type => "target",
	comment => "MULTIPART_UNMATCHED_BOUNDARY :: '--' line in a part, valid delimiter, then truncated, \@eq 1",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "\@eq 1" "id:500416,phase:2,deny,log"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500417,phase:2,deny,status:400,log"
	),
	match_log => {
		debug => [ qr/Final boundary missing.*against MULTIPART_UNMATCHED_BOUNDARY\.\n[^\n]*Target value: "2".*Rule returned 0\..*against REQBODY_ERROR\..*Rule returned 1\./s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
	    normalize_raw_request_data(
		q(
			--0000
			Content-Disposition: form-data; name="name"

			Brian Rectanus
			--0000
			Content-Disposition: form-data; name="image"; filename="image.jpg"
			Content-Type: image/jpeg

			--BINARYDATA
			--0000
			Content-Disposition: form-data; name="image2"; filename="image2.jpg"
			Content-Type: image/jpeg

			more data
		),
	    ),
	),
},

{
	type => "target",
	comment => "MULTIPART_UNMATCHED_BOUNDARY :: '--' line after the closing delimiter, \@eq 1",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "\@eq 1" "id:500418,phase:2,deny,log"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500419,phase:2,deny,status:400,log"
	),
	match_log => {
		debug => [ qr/against MULTIPART_UNMATCHED_BOUNDARY\.\n[^\n]*Target value: "0".*Rule returned 0\..*against MULTIPART_STRICT_ERROR\..*Rule returned 1\./s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
	    normalize_raw_request_data(
		q(
			--0000
			Content-Disposition: form-data; name="name"

			Brian Rectanus
			--0000--
			--after
		),
	    ),
	),
},

{
	type => "target",
	comment => "MULTIPART_UNMATCHED_BOUNDARY :: '--' line before the first boundary, no final CRLF, \@eq 1",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "\@eq 1" "id:500420,phase:2,deny,log"
	),
	match_log => {
		debug => [ qr/against MULTIPART_UNMATCHED_BOUNDARY\.\n[^\n]*Target value: "1"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
	    normalize_raw_request_data(
		q(
			--preamble
			--0000
			Content-Disposition: form-data; name="name"

			Brian Rectanus
			--0000
			Content-Disposition: form-data; name="image"; filename="image.jpg"
			Content-Type: image/jpeg

			BINARYDATA
			--0000--),
	    ),
	),
},

{
	type => "target",
	comment => "MULTIPART_UNMATCHED_BOUNDARY :: boundary inside a line before the first boundary, \@eq 1",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_UNMATCHED_BOUNDARY "\@eq 1" "id:500421,phase:2,deny,log"
	),
	match_log => {
		debug => [ qr/against MULTIPART_UNMATCHED_BOUNDARY\.\n[^\n]*Target value: "1"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=0000),
		],
	    normalize_raw_request_data(
		q(
			foo--0000bar
			--0000
			Content-Disposition: form-data; name="name"

			Brian Rectanus
			--0000
			Content-Disposition: form-data; name="image"; filename="image.jpg"
			Content-Type: image/jpeg

			BINARYDATA
			--0000--
		),
	    ),
	),
},
