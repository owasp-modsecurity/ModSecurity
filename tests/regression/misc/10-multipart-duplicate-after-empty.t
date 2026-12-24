### Multipart: a parameter repeated after an empty first value is a duplicate

# filename after an empty filename
{
	type => "misc",
	comment => "multipart: filename after an empty filename is a duplicate",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule REQBODY_ERROR "!\@eq 0" "id:500330,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/Duplicate Content-Disposition filename: x/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=xyz),
		],
		"--xyz\r\n"
		. "Content-Disposition: form-data; name=\"id\"; filename=\"\"; filename=\"x\"\r\n"
		. "\r\n"
		. "1' OR 1=1-- -\r\n"
		. "--xyz--\r\n",
	),
},

# filename* after an empty filename*
{
	type => "misc",
	comment => "multipart: filename* after an empty filename* is a duplicate",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500331,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/Duplicate Content-Disposition filename\*:/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=xyz),
		],
		"--xyz\r\n"
		. "Content-Disposition: form-data; name=\"id\"; filename*=utf-8''; filename*=utf-8''x\r\n"
		. "\r\n"
		. "1' OR 1=1-- -\r\n"
		. "--xyz--\r\n",
	),
},

# filename* after a NUL-only filename*
{
	type => "misc",
	comment => "multipart: filename* after a NUL-only filename* is a duplicate",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500334,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/Duplicate Content-Disposition filename\*:/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=xyz),
		],
		"--xyz\r\n"
		. "Content-Disposition: form-data; name=\"id\"; filename*=utf-8''%00; filename*=utf-8''x\r\n"
		. "\r\n"
		. "1' OR 1=1-- -\r\n"
		. "--xyz--\r\n",
	),
},

# an empty filename alone is accepted
{
	type => "misc",
	comment => "multipart: an empty filename alone is not a duplicate",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule REQBODY_ERROR "!\@eq 0" "id:500332,phase:2,deny,status:400"
	),
	match_log => {
		-debug => [ qr/Duplicate Content-Disposition/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=xyz),
		],
		"--xyz\r\n"
		. "Content-Disposition: form-data; name=\"id\"; filename=\"\"\r\n"
		. "\r\n"
		. "1\r\n"
		. "--xyz--\r\n",
	),
},

# name after an empty name
{
	type => "misc",
	comment => "multipart: name after an empty name is a duplicate",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule REQBODY_ERROR "!\@eq 0" "id:500333,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/Duplicate Content-Disposition name: id/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=xyz),
		],
		"--xyz\r\n"
		. "Content-Disposition: form-data; name=\"\"; name=\"id\"\r\n"
		. "\r\n"
		. "1\r\n"
		. "--xyz--\r\n",
	),
},
