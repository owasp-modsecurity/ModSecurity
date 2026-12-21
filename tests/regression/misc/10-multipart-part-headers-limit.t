### Multipart: the part-name copies of MULTIPART_PART_HEADERS count against
### SecRequestBodyNoFilesLimit
#
# One part, a 300-byte name and 6 header lines (Content-Disposition and
# X-00 .. X-04): the header lines are 388 bytes of body data, and the 6
# name copies add 1800, so 2188 bytes are counted at the end of the part
# headers; the part data ("v") adds 1 more.
#
# Over the limit, the cases with ProcessPartial check what
# MULTIPART_PART_HEADERS keeps (a phase 5 rule) and the debug log: phase 2
# does not run there either, as modsecurity_request_body_end() answers 413 at
# the end of the body. The DetectionOnly case checks that 413 too (unchanged
# behaviour of modsecurity_request_body_end(), which this fix now reaches
# sooner).

{
	type => "misc",
	comment => "multipart: MULTIPART_PART_HEADERS name copies over SecRequestBodyNoFilesLimit (Reject)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRequestBodyNoFilesLimit 1000
	),
	match_log => {
		error => [ qr/Request body no files data length is larger than the configured limit \(1000\)/, 1 ],
	},
	match_response => {
		status => qr/^413$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=bnd),
		],
		"--bnd\r\n"
		. "Content-Disposition: form-data; name=\"" . ("n" x 299) . "0\"\r\n"
		. "X-00: a\r\nX-01: a\r\nX-02: a\r\nX-03: a\r\nX-04: a\r\n"
		. "\r\n"
		. "v\r\n"
		. "--bnd--\r\n",
	),
},
{
	type => "misc",
	comment => "multipart: MULTIPART_PART_HEADERS name copies over SecRequestBodyNoFilesLimit, final boundary at the end of the body (Reject)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRequestBodyNoFilesLimit 1000
	),
	match_log => {
		error => [ qr/Request body no files data length is larger than the configured limit \(1000\)/, 1 ],
	},
	match_response => {
		status => qr/^413$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=bnd),
		],
		"--bnd\r\n"
		. "Content-Disposition: form-data; name=\"" . ("n" x 299) . "0\"\r\n"
		. "X-00: a\r\nX-01: a\r\nX-02: a\r\nX-03: a\r\nX-04: a\r\n"
		. "\r\n"
		. "v\r\n"
		. "--bnd--",
	),
},
{
	type => "misc",
	comment => "multipart: MULTIPART_PART_HEADERS lines over SecRequestBodyNoFilesLimit are not kept (ProcessPartial)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRequestBodyLimitAction ProcessPartial
		SecRequestBodyNoFilesLimit 1100
		SecRule &MULTIPART_PART_HEADERS "\@eq 2" "id:500380,phase:5,pass,log,msg:'part header lines kept: 2'"
	),
	match_log => {
		debug => [ qr/MULTIPART_PART_HEADERS reached SecRequestBodyNoFilesLimit \(1100\), 2 of 6 part header lines kept\./, 1 ],
		error => [ qr/part header lines kept: 2/, 1 ],
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=bnd),
		],
		"--bnd\r\n"
		. "Content-Disposition: form-data; name=\"" . ("n" x 299) . "0\"\r\n"
		. "X-00: a\r\nX-01: a\r\nX-02: a\r\nX-03: a\r\nX-04: a\r\n"
		. "\r\n"
		. "v\r\n"
		. "--bnd--\r\n",
	),
},
{
	type => "misc",
	comment => "multipart: MULTIPART_PART_HEADERS exactly at SecRequestBodyNoFilesLimit is kept in full",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRequestBodyLimitAction ProcessPartial
		SecRequestBodyNoFilesLimit 2189
		SecRule &MULTIPART_PART_HEADERS "\@eq 6" "id:500381,phase:2,chain,deny,status:403"
			SecRule REQBODY_ERROR "\@eq 0"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=bnd),
		],
		"--bnd\r\n"
		. "Content-Disposition: form-data; name=\"" . ("n" x 299) . "0\"\r\n"
		. "X-00: a\r\nX-01: a\r\nX-02: a\r\nX-03: a\r\nX-04: a\r\n"
		. "\r\n"
		. "v\r\n"
		. "--bnd--\r\n",
	),
},
{
	type => "misc",
	comment => "multipart: MULTIPART_PART_HEADERS name copies one name short of SecRequestBodyNoFilesLimit (Reject)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRequestBodyNoFilesLimit 2187
		SecRule &MULTIPART_PART_HEADERS "\@eq 5" "id:500382,phase:5,pass,log,msg:'part header lines kept: 5'"
	),
	match_log => {
		debug => [ qr/MULTIPART_PART_HEADERS reached SecRequestBodyNoFilesLimit \(2187\), 5 of 6 part header lines kept\./, 1 ],
		error => [ qr/part header lines kept: 5/, 1 ],
	},
	match_response => {
		status => qr/^413$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=bnd),
		],
		"--bnd\r\n"
		. "Content-Disposition: form-data; name=\"" . ("n" x 299) . "0\"\r\n"
		. "X-00: a\r\nX-01: a\r\nX-02: a\r\nX-03: a\r\nX-04: a\r\n"
		. "\r\n"
		. "v\r\n"
		. "--bnd--\r\n",
	),
},
{
	type => "misc",
	comment => "multipart: MULTIPART_PART_HEADERS name copies of several parts add up",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRequestBodyNoFilesLimit 1500
		SecRule &MULTIPART_PART_HEADERS "\@eq 2" "id:500385,phase:5,pass,log,msg:'part header lines kept: 2'"
	),
	match_log => {
		debug => [ qr/SecRequestBodyNoFilesLimit \(1500\), 0 of 2 part header lines kept\./, 1 ],
		error => [ qr/part header lines kept: 2/, 1 ],
	},
	match_response => {
		status => qr/^413$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=bnd),
		],
		"--bnd\r\n"
		. "Content-Disposition: form-data; name=\"" . ("n" x 299) . "0\"\r\n"
		. "X-00: a\r\n"
		. "\r\n"
		. "v\r\n"
		. "--bnd\r\n"
		. "Content-Disposition: form-data; name=\"" . ("n" x 299) . "1\"\r\n"
		. "X-00: a\r\n"
		. "\r\n"
		. "v\r\n"
		. "--bnd\r\n"
		. "Content-Disposition: form-data; name=\"" . ("n" x 299) . "2\"\r\n"
		. "X-00: a\r\n"
		. "\r\n"
		. "v\r\n"
		. "--bnd--\r\n",
	),
},
{
	type => "misc",
	comment => "multipart: MULTIPART_PART_HEADERS over SecRequestBodyNoFilesLimit in DetectionOnly",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRequestBodyNoFilesLimit 1000
	),
	match_log => {
		debug => [ qr/MULTIPART_PART_HEADERS reached SecRequestBodyNoFilesLimit \(1000\), 2 of 6 part header lines kept\./, 1 ],
	},
	match_response => {
		status => qr/^413$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=bnd),
		],
		"--bnd\r\n"
		. "Content-Disposition: form-data; name=\"" . ("n" x 299) . "0\"\r\n"
		. "X-00: a\r\nX-01: a\r\nX-02: a\r\nX-03: a\r\nX-04: a\r\n"
		. "\r\n"
		. "v\r\n"
		. "--bnd--\r\n",
	),
},
{
	type => "misc",
	comment => "multipart: MULTIPART_PART_HEADERS under the default SecRequestBodyNoFilesLimit is kept in full",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule REQBODY_ERROR "!\@eq 0" "id:500383,phase:2,deny,status:400"
		SecRule &MULTIPART_PART_HEADERS "\@eq 6" "id:500384,phase:2,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=bnd),
		],
		"--bnd\r\n"
		. "Content-Disposition: form-data; name=\"" . ("n" x 299) . "0\"\r\n"
		. "X-00: a\r\nX-01: a\r\nX-02: a\r\nX-03: a\r\nX-04: a\r\n"
		. "\r\n"
		. "v\r\n"
		. "--bnd--\r\n",
	),
},
{
	type => "misc",
	comment => "multipart: MULTIPART_PART_HEADERS of a part with an empty name adds nothing to the count",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRequestBodyNoFilesLimit 400
		SecRule REQBODY_ERROR "!\@eq 0" "id:500386,phase:2,deny,status:400"
		SecRule &MULTIPART_PART_HEADERS "\@eq 6" "id:500387,phase:2,deny,status:403"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=bnd),
		],
		"--bnd\r\n"
		. "Content-Disposition: form-data; name=\"\"\r\n"
		. "X-00: a\r\nX-01: a\r\nX-02: a\r\nX-03: a\r\nX-04: a\r\n"
		. "\r\n"
		. "v\r\n"
		. "--bnd--\r\n",
	),
},
