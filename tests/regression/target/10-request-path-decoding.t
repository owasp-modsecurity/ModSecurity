{
	type => "target",
	comment => "encoded path and raw query agree across phases",
	conf => qq(
		SecRuleEngine On
		SecAction "id:710001,phase:1,pass,nolog,setvar:'tx.early_uri=%{REQUEST_URI}'"
		SecRule REQUEST_FILENAME "\@streq /test.txt" "id:710002,phase:1,pass,log,t:none,msg:'p1 filename'"
		SecRule REQUEST_BASENAME "\@streq test.txt" "id:710003,phase:1,pass,log,t:none,msg:'p1 basename'"
		SecRule REQUEST_URI "\@streq /test.txt?x=a%26b%3Dc&quote=%2527" "id:710004,phase:1,pass,log,t:none,msg:'p1 uri'"
		SecRule QUERY_STRING "\@streq x=a%26b%3Dc&quote=%2527" "id:710005,phase:1,pass,log,t:none,msg:'p1 query'"
		SecRule QUERY_STRING "\@contains '" "id:710006,phase:1,deny,status:403,log,t:none,t:urlDecodeUni"
		SecRule REQUEST_FILENAME "\@streq /test.txt" "id:710007,phase:2,pass,log,t:none,msg:'p2 filename'"
		SecRule REQUEST_BASENAME "\@streq test.txt" "id:710008,phase:2,pass,log,t:none,msg:'p2 basename'"
		SecRule REQUEST_URI "\@streq /test.txt?x=a%26b%3Dc&quote=%2527" "id:710009,phase:2,pass,log,t:none,msg:'p2 uri'"
		SecRule QUERY_STRING "\@streq x=a%26b%3Dc&quote=%2527" "id:710010,phase:2,pass,log,t:none,msg:'p2 query'"
		SecRule REQUEST_URI "\@streq %{tx.early_uri}" "id:710011,phase:2,pass,log,t:none,msg:'phases agree'"
	),
	match_log => {
		error => [ qr/p1 filename.*p1 basename.*p1 uri.*p1 query.*p2 filename.*p2 basename.*p2 uri.*p2 query.*phases agree/s, 1 ],
	},
	match_response => { status => qr/^200$/ },
	request => new HTTP::Request(GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/t%65st.txt?x=a%26b%3Dc&quote=%2527"),
},
{
	type => "target",
	comment => "plus in encoded path and absent query",
	conf => qq(
		SecRuleEngine On
		SecCacheTransformations On "minlen:1"
		SecAction "id:710020,phase:1,pass,nolog,setvar:'tx.early_uri=%{REQUEST_URI}'"
		SecRule REQUEST_FILENAME "\@streq /d x/fA+b.txt" "id:710021,phase:1,pass,log,t:none,msg:'p1 filename'"
		SecRule REQUEST_FILENAME "\@streq /d x/fa+b.txt" "id:710019,phase:1,pass,log,t:none,t:lowercase,msg:'p1 cached filename'"
		SecRule REQUEST_FILENAME "\@streq /d x/fa+b.txt" "id:710018,phase:1,pass,log,t:none,t:lowercase,msg:'p1 reused filename'"
		SecRule REQUEST_BASENAME "\@streq fA+b.txt" "id:710022,phase:1,pass,log,t:none,msg:'p1 basename'"
		SecRule REQUEST_URI "\@streq /d x/fA+b.txt" "id:710023,phase:1,pass,log,t:none,msg:'p1 uri'"
		SecRule QUERY_STRING "\@rx ^\$" "id:710024,phase:1,pass,log,t:none,msg:'unexpected query'"
		SecRule REQUEST_FILENAME "\@streq /d x/fA+b.txt" "id:710025,phase:2,pass,log,t:none,msg:'p2 filename'"
		SecRule REQUEST_BASENAME "\@streq fA+b.txt" "id:710026,phase:2,pass,log,t:none,msg:'p2 basename'"
		SecRule REQUEST_URI "\@streq /d x/fA+b.txt" "id:710027,phase:2,pass,log,t:none,msg:'p2 uri'"
		SecRule QUERY_STRING "\@rx ^\$" "id:710028,phase:2,pass,log,t:none,msg:'unexpected query'"
		SecRule REQUEST_URI "\@streq %{tx.early_uri}" "id:710029,phase:2,pass,log,t:none,msg:'phases agree'"
	),
	match_log => {
		error => [ qr/p1 filename.*p1 cached filename.*p1 reused filename.*p1 basename.*p1 uri.*p2 filename.*p2 basename.*p2 uri.*phases agree/s, 1 ],
		-error => [ qr/unexpected query/, 1 ],
	},
	match_response => { status => qr/^404$/ },
	request => new HTTP::Request(GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/d%20x/f%41+b.txt"),
},
{
	type => "target",
	comment => "path is not decoded twice",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_FILENAME "\@streq /test%2etxt" "id:710030,phase:1,pass,log,t:none,msg:'p1 filename'"
		SecRule REQUEST_BASENAME "\@streq test%2etxt" "id:710031,phase:1,pass,log,t:none,msg:'p1 basename'"
		SecRule REQUEST_URI "\@streq /test%2etxt" "id:710032,phase:1,pass,log,t:none,msg:'p1 uri'"
		SecRule REQUEST_FILENAME "\@streq /test%2etxt" "id:710033,phase:2,pass,log,t:none,msg:'p2 filename'"
		SecRule REQUEST_BASENAME "\@streq test%2etxt" "id:710034,phase:2,pass,log,t:none,msg:'p2 basename'"
		SecRule REQUEST_URI "\@streq /test%2etxt" "id:710035,phase:2,pass,log,t:none,msg:'p2 uri'"
	),
	match_log => {
		error => [ qr/p1 filename.*p1 basename.*p1 uri.*p2 filename.*p2 basename.*p2 uri/s, 1 ],
	},
	match_response => { status => qr/^404$/ },
	request => new HTTP::Request(GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test%252etxt"),
},
# httpd rejects NUL and invalid escapes in paths before normal phase 2.
{
	type => "target",
	comment => "embedded NUL remains visible after phase 1 denial",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_FILENAME "\@contains attack" "id:710040,phase:1,pass,log,t:none,msg:'p1 filename'"
		SecRule REQUEST_BASENAME "\@contains attack" "id:710041,phase:1,pass,log,t:none,msg:'p1 basename'"
		SecRule REQUEST_URI "\@contains attack?x=%26" "id:710042,phase:1,pass,log,t:none,msg:'p1 uri'"
		SecAction "id:710043,phase:1,deny,status:403,log"
		SecRule REQUEST_FILENAME "\@contains attack" "id:710044,phase:5,pass,log,t:none,msg:'p5 filename'"
		SecRule REQUEST_BASENAME "\@contains attack" "id:710045,phase:5,pass,log,t:none,msg:'p5 basename'"
		SecRule REQUEST_URI "\@contains attack?x=%26" "id:710046,phase:5,pass,log,t:none,msg:'p5 uri'"
	),
	match_log => {
		error => [ qr/p1 filename.*p1 basename.*p1 uri.*p5 filename.*p5 basename.*p5 uri/s, 1 ],
	},
	match_response => { status => qr/^403$/ },
	request => new HTTP::Request(GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/t%65st%00attack?x=%26"),
},
{
	type => "target",
	comment => "invalid escape is retained after phase 1 denial",
	conf => qq(
		SecRuleEngine On
		SecRule REQUEST_FILENAME "\@streq /test%zz.txt" "id:710050,phase:1,pass,log,t:none,msg:'p1 filename'"
		SecRule REQUEST_BASENAME "\@streq test%zz.txt" "id:710051,phase:1,pass,log,t:none,msg:'p1 basename'"
		SecRule REQUEST_URI "\@streq /test%zz.txt?x=%26" "id:710052,phase:1,pass,log,t:none,msg:'p1 uri'"
		SecAction "id:710053,phase:1,deny,status:403,log"
		SecRule REQUEST_FILENAME "\@streq /test%zz.txt" "id:710054,phase:5,pass,log,t:none,msg:'p5 filename'"
		SecRule REQUEST_BASENAME "\@streq test%zz.txt" "id:710055,phase:5,pass,log,t:none,msg:'p5 basename'"
		SecRule REQUEST_URI "\@streq /test%zz.txt?x=%26" "id:710056,phase:5,pass,log,t:none,msg:'p5 uri'"
	),
	match_log => {
		error => [ qr/p1 filename.*p1 basename.*p1 uri.*p5 filename.*p5 basename.*p5 uri/s, 1 ],
	},
	match_response => { status => qr/^403$/ },
	request => new HTTP::Request(GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/t%65st%zz.txt?x=%26"),
},
{
	type => "target",
	comment => "path first evaluated in phase 5 after phase 1 denial",
	conf => qq(
		SecRuleEngine On
		SecAction "id:710070,phase:1,deny,status:403,log"
		SecRule REQUEST_FILENAME "\@streq /test.txt" "id:710071,phase:5,pass,log,t:none,msg:'p5 filename'"
		SecRule REQUEST_BASENAME "\@streq test.txt" "id:710072,phase:5,pass,log,t:none,msg:'p5 basename'"
		SecRule REQUEST_URI "\@streq /test.txt?x=%26" "id:710073,phase:5,pass,log,t:none,msg:'p5 uri'"
	),
	match_log => {
		error => [ qr/p5 filename.*p5 basename.*p5 uri/s, 1 ],
	},
	match_response => { status => qr/^403$/ },
	request => new HTTP::Request(GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/t%65st.txt?x=%26"),
},
{
	type => "target",
	comment => "encoded NUL and invalid escape remain raw in the query",
	conf => qq(
		SecRuleEngine On
		SecRule QUERY_STRING "\@streq x=%00attack&invalid=%zz" "id:710060,phase:1,pass,log,t:none,msg:'p1 query'"
		SecRule REQUEST_URI "\@streq /test.txt?x=%00attack&invalid=%zz" "id:710061,phase:1,pass,log,t:none,msg:'p1 uri'"
		SecRule QUERY_STRING "\@streq x=%00attack&invalid=%zz" "id:710062,phase:2,pass,log,t:none,msg:'p2 query'"
		SecRule REQUEST_URI "\@streq /test.txt?x=%00attack&invalid=%zz" "id:710063,phase:2,pass,log,t:none,msg:'p2 uri'"
	),
	match_log => {
		error => [ qr/p1 query.*p1 uri.*p2 query.*p2 uri/s, 1 ],
	},
	match_response => { status => qr/^200$/ },
	request => new HTTP::Request(GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/t%65st.txt?x=%00attack&invalid=%zz"),
},
