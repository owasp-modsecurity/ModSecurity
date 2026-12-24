### SecStreamInBodyInspection with a body that is over SecRequestBodyLimit but not rejected
#
# What these cases can show depends on the build:
# - --enable-large-stream-input (and IIS) used to size the first stream buffer as
#   min(Content-Length, SecRequestBodyLimit) and copy the whole first bucket
#   into it. The cases whose first bucket is over the limit (2 and 3) write
#   past the heap block there without the fix: without a sanitizer the
#   httpd child usually aborts ("malloc(): corrupted top size", no response),
#   with ASan the error log shows a heap-buffer-overflow.
# - The default build never had that preallocation: on it, all cases here pass
#   with and without the fix. They are coverage tests there, and they are why
#   CI also runs the regression suite on a --enable-large-stream-input build.
# - The other cases are controls (body exactly at the limit, a later bucket going
#   over it) and pass without the fix on every build.
# The debug log checks make sure the body really arrives in buckets of the
# sizes the cases rely on.

# Control: the body is exactly SecRequestBodyLimit bytes
{
	type => "config",
	comment => "SecStreamInBodyInspection (ProcessPartial, body equal to SecRequestBodyLimit)",
	conf => q(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRequestBodyLimitAction ProcessPartial
		SecRequestBodyLimit 4096
		SecRule STREAM_INPUT_BODY "@rx [^B]" "phase:2,deny,status:403,id:500310"
	),
	match_log => {
		-error => [ qr/AddressSanitizer|exit signal/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/plain",
		],
		"B" x 4096,
	),
},

# The body is over SecRequestBodyLimit and arrives in one bucket (httpd reads up to 8000 bytes at once over HTTP)
{
	type => "config",
	comment => "SecStreamInBodyInspection (ProcessPartial, first bucket larger than SecRequestBodyLimit)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRequestBodyLimitAction ProcessPartial
		SecRequestBodyLimit 4096
		SecRule STREAM_INPUT_BODY "\@rx [^B]" "phase:2,deny,status:403,id:500311"
	),
	match_log => {
		debug => [ qr/Input filter: Bucket type \S+ contains (?:409[7-9]|4[1-9]\d\d|[5-9]\d{3}|\d{5,}) bytes\./, 1 ],
		-error => [ qr/AddressSanitizer|exit signal/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/plain",
		],
		"B" x 8000,
	),
},

# The same with SecRuleEngine DetectionOnly and SecRequestBodyLimitAction Reject
# (Reject from a <Location>). DetectionOnly never interrupts, so Reject behaves
# as ProcessPartial there: reading stops after the bucket that goes over the
# limit, as in the case above: the stream holds the whole first bucket (more
# than the limit), but not the whole body.
{
	type => "config",
	comment => "SecStreamInBodyInspection (DetectionOnly with Reject, first bucket larger than SecRequestBodyLimit)",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRequestBodyLimit 4096
		<Location />
			SecRequestBodyLimitAction Reject
		</Location>
		SecRule STREAM_INPUT_BODY "\@rx ^B{4097,19999}\$" "phase:2,log,pass,id:500312"
	),
	match_log => {
		debug => [ qr/Input filter: Bucket type \S+ contains (?:409[7-9]|4[1-9]\d\d|[5-9]\d{3}|\d{5,}) bytes\./, 1 ],
		error => [ qr/Pattern match .* at STREAM_INPUT_BODY\. .*id "500312"/, 1 ],
		-error => [ qr/AddressSanitizer|exit signal/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/plain",
		],
		"B" x 20000,
	),
},

# The first bucket fits, a later one goes over SecRequestBodyLimit
{
	type => "config",
	comment => "SecStreamInBodyInspection (ProcessPartial, later bucket goes over SecRequestBodyLimit)",
	conf => q(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecStreamInBodyInspection On
		SecRequestBodyLimitAction ProcessPartial
		SecRequestBodyLimit 10000
		SecRule STREAM_INPUT_BODY "@rx [^B]" "phase:2,deny,status:403,id:500313"
	),
	match_log => {
		-error => [ qr/AddressSanitizer|exit signal/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/plain",
		],
		"B" x 20000,
	),
},
