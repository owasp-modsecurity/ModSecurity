### Cookies with an empty name
#
# A cookie piece with an empty name ("=value") is kept under the empty name,
# as an argument without a name is, so that its value reaches the rules.

{
	type => "target",
	comment => "REQUEST_COOKIES value of a cookie with an empty name",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_COOKIES "\@contains <script>" "phase:1,deny,status:403,id:500980"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\).*\[id "500980"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Cookie" => "lang=en; =<script>alert(1)</script>",
		],
	),
},
{
	type => "target",
	comment => "REQUEST_COOKIES and REQUEST_COOKIES_NAMES count a cookie with an empty name",
	conf => qq(
		SecRuleEngine On
		SecRule &REQUEST_COOKIES "\@eq 2" "phase:1,chain,deny,status:403,id:500981"
		SecRule &REQUEST_COOKIES_NAMES "\@eq 2" "t:none"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\).*\[id "500981"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Cookie" => "lang=en; =x",
		],
	),
},
{
	type => "target",
	comment => "REQUEST_COOKIES value after a ; inside a quoted value",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_COOKIES "\@contains <script>" "phase:1,deny,status:403,id:500982"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\).*\[id "500982"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Cookie" => "id=\"a;=<script>alert(1)</script>\"",
		],
	),
},
{
	type => "target",
	comment => "REQUEST_COOKIES value of a cookie with an empty name (SecCookieFormat 1)",
	conf => qq(
		SecRuleEngine On
		SecCookieFormat 1
		SecRule REQUEST_COOKIES "\@contains <script>" "phase:1,deny,status:403,id:500983"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\).*\[id "500983"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Cookie" => "id=x,=<script>alert(1)</script>",
		],
	),
},
{
	type => "target",
	comment => "a cookie piece with neither a name nor = adds nothing",
	conf => qq(
		SecRuleEngine On
		SecRule &REQUEST_COOKIES "\@eq 2" "phase:1,deny,status:403,id:500984"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\).*\[id "500984"\]/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Cookie" => "a=1; ; b=2",
		],
	),
},
