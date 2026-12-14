### Test the %{VARNAME}M mod_log_config handler

# A request refused by httpd before post_read_request and answered through
# a proxied ErrorDocument gets its transaction context from the error log
# hook, so no phase ever runs for it.
{
	type => "misc",
	comment => "%{VARNAME}M (request refused before post_read_request, proxied ErrorDocument)",
	conf => qq(
		SecRuleEngine On
		SecAction "phase:1,pass,nolog,id:500500"
		LogFormat "%>s method=%{REQUEST_METHOD}M" modsecvar
		CustomLog $ENV{LOGS_DIR}/modsecvar.log modsecvar
		ErrorDocument 400 /error400
		ProxyPass /error400 http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt
	),
	match_log => {
		error => [ qr/AH01095: prefetch request body failed/, 1 ],
		-error => [ qr/exit signal/, 2 ],
		"$ENV{LOGS_DIR}/modsecvar.log" => [ qr/^400 method=GET$/m, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => normalize_raw_request_data(
		qq(
		GET /test.txt HTTP/1.1
		Host: localhost
		not a header

		),
	),
},

# Same, with a response variable. The refused request is inspected, so
# phase 3 runs on the error response and RESPONSE_HEADERS_NAMES holds its
# headers.
{
	type => "misc",
	comment => "%{VARNAME}M (request refused before post_read_request, RESPONSE_HEADERS_NAMES)",
	conf => qq(
		SecRuleEngine On
		SecAction "phase:1,pass,nolog,id:500501"
		LogFormat "%>s headers=%{RESPONSE_HEADERS_NAMES}M" modsecvar
		CustomLog $ENV{LOGS_DIR}/modsecvar.log modsecvar
		ErrorDocument 400 /error400
		ProxyPass /error400 http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt
	),
	match_log => {
		error => [ qr/AH01095: prefetch request body failed/, 1 ],
		-error => [ qr/exit signal/, 2 ],
		"$ENV{LOGS_DIR}/modsecvar.log" => [ qr/^400 headers=Content-Length$/m, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => normalize_raw_request_data(
		qq(
		GET /test.txt HTTP/1.1
		Host: localhost
		not a header

		),
	),
},

# With the engine off the context is created but no phase is processed.
{
	type => "misc",
	comment => "%{VARNAME}M (SecRuleEngine Off)",
	conf => qq(
		SecRuleEngine Off
		LogFormat "%>s method=%{REQUEST_METHOD}M" modsecvar
		CustomLog $ENV{LOGS_DIR}/modsecvar.log modsecvar
	),
	match_log => {
		-error => [ qr/exit signal/, 1 ],
		"$ENV{LOGS_DIR}/modsecvar.log" => [ qr/^200 method=GET$/m, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},

# A bare %{ENV} (no variable name) in a log format item.
{
	type => "misc",
	comment => "%{VARNAME}M (bare ENV)",
	conf => qq(
		SecRuleEngine On
		SecAction "phase:1,pass,nolog,id:500502"
		LogFormat "%>s env=%{ENV}M" modsecvar
		CustomLog $ENV{LOGS_DIR}/modsecvar.log modsecvar
	),
	match_log => {
		-error => [ qr/exit signal/, 1 ],
		"$ENV{LOGS_DIR}/modsecvar.log" => [ qr/^200 env=-$/m, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
