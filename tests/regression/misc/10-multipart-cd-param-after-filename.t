### Multipart: the filename value must be followed by "; " when another parameter follows

{
	type => "misc",
	comment => "multipart: filename followed by ;filename* without a blank is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500370,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/filename value not followed by "; "/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; name=\"id\"; filename=\"a.txt\";filename*=UTF-8''a.txt\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: filename followed by ;name without a blank is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500371,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/filename value not followed by "; "/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; filename=\"a.txt\";name=\"id\"\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: whitespace before the ; after filename is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500372,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/filename value not followed by "; "/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; name=\"id\"; filename=\"a.txt\" ; filename*=UTF-8''a.txt\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: filename followed by \"; \" and another parameter is no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500379,phase:2,deny,status:400"
		SecRule FILES_NAMES "\@streq id" "id:500380,phase:2,deny,status:403"
	),
	match_log => {
		-debug => [ qr/filename value not followed by/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; filename=\"a.txt\"; name=\"id\"\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: unquoted filename followed by ;name without a blank is a strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500390,phase:2,deny,status:400"
	),
	match_log => {
		debug => [ qr/filename value not followed by "; "/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; filename=a.txt;name=id\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},

{
	type => "misc",
	comment => "multipart: filename followed by \";\" + tab and another parameter is no strict error",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:500391,phase:2,deny,status:400"
		SecRule FILES_NAMES "\@streq id" "id:500392,phase:2,deny,status:403"
	),
	match_log => {
		-debug => [ qr/filename value not followed by/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => q(multipart/form-data; boundary=b),
		],
		"--b\r\n"
		. "Content-Disposition: form-data; filename=\"a.txt\";\tname=\"id\"\r\n"
		. "\r\n"
		. "payload-123\r\n"
		. "--b--\r\n",
	),
},
