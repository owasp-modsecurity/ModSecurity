### Budget for the bytes of JSON argument names and values

{
	type => "rule",
	comment => "json args budget - names that repeat a long parent key are bounded",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500702,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/JSON: Argument names and values exceed the limit of 65536 bytes for a 2606 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 2606 bytes
		join('', '{"', 'k' x 200, '":{', join(',', ('"a":1') x 400), '}}'),
	),
},
{
	type => "rule",
	comment => "json args budget - arguments of exactly 64 KiB are accepted",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 900" "id:500702,phase:2,deny,status:403,log"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 6211 bytes
		join('', '{"', 'k' x 69, '":{', join(',', ('"a":12') x 736, ('"a":1') x 164), '}}'),
	),
},
{
	type => "rule",
	comment => "json args budget - arguments one byte over 64 KiB are refused",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 900" "id:500702,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/Argument names and values exceed the limit of 65536 bytes for a 6212 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 6212 bytes
		join('', '{"', 'k' x 69, '":{', join(',', ('"a":12') x 737, ('"a":1') x 163), '}}'),
	),
},
{
	type => "rule",
	comment => "json args budget - above 64 KiB, arguments of exactly 8 times the body size are accepted",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 9" "id:500702,phase:2,deny,status:403,log"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 9153 bytes
		join('', '{"', 'k' x 8133, '":{', join(',', ('"a":1') x 9), '}}', ' ' x 960),
	),
},
{
	type => "rule",
	comment => "json args budget - above 64 KiB, arguments one byte over 8 times the body size are refused",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 9" "id:500702,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/Argument names and values exceed the limit of 73224 bytes for a 9153 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 9153 bytes
		join('', '{"', 'k' x 8133, '":{', join(',', ('"a":12') x 1, ('"a":1') x 8), '}}', ' ' x 959),
	),
},
{
	type => "rule",
	comment => "json args budget - an array of 999 small values under a short key is accepted",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 999" "id:500702,phase:2,deny,status:403,log"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 2020 bytes
		join('', '{"', 'K' x 16, '":[', join(',', ('0') x 999), ']}'),
	),
},
{
	type => "rule",
	comment => "json args budget - an ordinary nested document is accepted",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 363" "id:500702,phase:2,deny,status:403,log"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 5585 bytes
		join('', '{"order":{"customer":{"name":"Jane Doe","address":{"city":"Budapest","zip":"1011"}},"items":[{"id":0,"name":"item number 0","tags":["a","b"],"price":{"amount":0.5,"currency":"EUR"}},{"id":1,"name":"item number 1","tags":["a","b"],"price":{"amount":1.5,"currency":"EUR"}},{"id":2,"name":"item number 2","tags":["a","b"],"price":{"amount":2.5,"currency":"EUR"}},{"id":3,"name":"item number 3","tags":["a","b"],"price":{"amount":3.5,"currency":"EUR"}},{"id":4,"name":"item number 4","tags":["a","b"],"price":{"amount":4.5,"currency":"EUR"}},{"id":5,"name":"item number 5","tags":["a","b"],"price":{"amount":5.5,"currency":"EUR"}},{"id":6,"name":"item number 6","tags":["a","b"],"price":{"amount":6.5,"currency":"EUR"}},{"id":7,"name":"item number 7","tags":["a","b"],"price":{"amount":7.5,"currency":"EUR"}},{"id":8,"name":"item number 8","tags":["a","b"],"price":{"amount":8.5,"currency":"EUR"}},{"id":9,"name":"item number 9","tags":["a","b"],"price":{"amount":9.5,"currency":"EUR"}},{"id":10,"name":"item number 10","tags":["a","b"],"price":{"amount":10.5,"currency":"EUR"}},{"id":11,"name":"item number 11","tags":["a","b"],"price":{"amount":11.5,"currency":"EUR"}},{"id":12,"name":"item number 12","tags":["a","b"],"price":{"amount":12.5,"currency":"EUR"}},{"id":13,"name":"item number 13","tags":["a","b"],"price":{"amount":13.5,"currency":"EUR"}},{"id":14,"name":"item number 14","tags":["a","b"],"price":{"amount":14.5,"currency":"EUR"}},{"id":15,"name":"item number 15","tags":["a","b"],"price":{"amount":15.5,"currency":"EUR"}},{"id":16,"name":"item number 16","tags":["a","b"],"price":{"amount":16.5,"currency":"EUR"}},{"id":17,"name":"item number 17","tags":["a","b"],"price":{"amount":17.5,"currency":"EUR"}},{"id":18,"name":"item number 18","tags":["a","b"],"price":{"amount":18.5,"currency":"EUR"}},{"id":19,"name":"item number 19","tags":["a","b"],"price":{"amount":19.5,"currency":"EUR"}},{"id":20,"name":"item number 20","tags":["a","b"],"price":{"amount":20.5,"currency":"EUR"}},{"id":21,"name":"item number 21","tags":["a","b"],"price":{"amount":21.5,"currency":"EUR"}},{"id":22,"name":"item number 22","tags":["a","b"],"price":{"amount":22.5,"currency":"EUR"}},{"id":23,"name":"item number 23","tags":["a","b"],"price":{"amount":23.5,"currency":"EUR"}},{"id":24,"name":"item number 24","tags":["a","b"],"price":{"amount":24.5,"currency":"EUR"}},{"id":25,"name":"item number 25","tags":["a","b"],"price":{"amount":25.5,"currency":"EUR"}},{"id":26,"name":"item number 26","tags":["a","b"],"price":{"amount":26.5,"currency":"EUR"}},{"id":27,"name":"item number 27","tags":["a","b"],"price":{"amount":27.5,"currency":"EUR"}},{"id":28,"name":"item number 28","tags":["a","b"],"price":{"amount":28.5,"currency":"EUR"}},{"id":29,"name":"item number 29","tags":["a","b"],"price":{"amount":29.5,"currency":"EUR"}},{"id":30,"name":"item number 30","tags":["a","b"],"price":{"amount":30.5,"currency":"EUR"}},{"id":31,"name":"item number 31","tags":["a","b"],"price":{"amount":31.5,"currency":"EUR"}},{"id":32,"name":"item number 32","tags":["a","b"],"price":{"amount":32.5,"currency":"EUR"}},{"id":33,"name":"item number 33","tags":["a","b"],"price":{"amount":33.5,"currency":"EUR"}},{"id":34,"name":"item number 34","tags":["a","b"],"price":{"amount":34.5,"currency":"EUR"}},{"id":35,"name":"item number 35","tags":["a","b"],"price":{"amount":35.5,"currency":"EUR"}},{"id":36,"name":"item number 36","tags":["a","b"],"price":{"amount":36.5,"currency":"EUR"}},{"id":37,"name":"item number 37","tags":["a","b"],"price":{"amount":37.5,"currency":"EUR"}},{"id":38,"name":"item number 38","tags":["a","b"],"price":{"amount":38.5,"currency":"EUR"}},{"id":39,"name":"item number 39","tags":["a","b"],"price":{"amount":39.5,"currency":"EUR"}},{"id":40,"name":"item number 40","tags":["a","b"],"price":{"amount":40.5,"currency":"EUR"}},{"id":41,"name":"item number 41","tags":["a","b"],"price":{"amount":41.5,"currency":"EUR"}},{"id":42,"name":"item number 42","tags":["a","b"],"price":{"amount":42.5,"currency":"EUR"}},{"id":43,"name":"item number 43","tags":["a","b"],"price":{"amount":43.5,"currency":"EUR"}},{"id":44,"name":"item number 44","tags":["a","b"],"price":{"amount":44.5,"currency":"EUR"}},{"id":45,"name":"item number 45","tags":["a","b"],"price":{"amount":45.5,"currency":"EUR"}},{"id":46,"name":"item number 46","tags":["a","b"],"price":{"amount":46.5,"currency":"EUR"}},{"id":47,"name":"item number 47","tags":["a","b"],"price":{"amount":47.5,"currency":"EUR"}},{"id":48,"name":"item number 48","tags":["a","b"],"price":{"amount":48.5,"currency":"EUR"}},{"id":49,"name":"item number 49","tags":["a","b"],"price":{"amount":49.5,"currency":"EUR"}},{"id":50,"name":"item number 50","tags":["a","b"],"price":{"amount":50.5,"currency":"EUR"}},{"id":51,"name":"item number 51","tags":["a","b"],"price":{"amount":51.5,"currency":"EUR"}},{"id":52,"name":"item number 52","tags":["a","b"],"price":{"amount":52.5,"currency":"EUR"}},{"id":53,"name":"item number 53","tags":["a","b"],"price":{"amount":53.5,"currency":"EUR"}},{"id":54,"name":"item number 54","tags":["a","b"],"price":{"amount":54.5,"currency":"EUR"}},{"id":55,"name":"item number 55","tags":["a","b"],"price":{"amount":55.5,"currency":"EUR"}},{"id":56,"name":"item number 56","tags":["a","b"],"price":{"amount":56.5,"currency":"EUR"}},{"id":57,"name":"item number 57","tags":["a","b"],"price":{"amount":57.5,"currency":"EUR"}},{"id":58,"name":"item number 58","tags":["a","b"],"price":{"amount":58.5,"currency":"EUR"}},{"id":59,"name":"item number 59","tags":["a","b"],"price":{"amount":59.5,"currency":"EUR"}}]}}'),
	),
},
{
	type => "rule",
	comment => "json args budget - a polygon of 400 points is accepted",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 802" "id:500702,phase:2,deny,status:403,log"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 9666 bytes
		join('', '{"type":"Feature","geometry":{"type":"Polygon","coordinates":[[[19.0000000,47.0000000],[19.0001000,47.0001000],[19.0002000,47.0002000],[19.0003000,47.0003000],[19.0004000,47.0004000],[19.0005000,47.0005000],[19.0006000,47.0006000],[19.0007000,47.0007000],[19.0008000,47.0008000],[19.0009000,47.0009000],[19.0010000,47.0010000],[19.0011000,47.0011000],[19.0012000,47.0012000],[19.0013000,47.0013000],[19.0014000,47.0014000],[19.0015000,47.0015000],[19.0016000,47.0016000],[19.0017000,47.0017000],[19.0018000,47.0018000],[19.0019000,47.0019000],[19.0020000,47.0020000],[19.0021000,47.0021000],[19.0022000,47.0022000],[19.0023000,47.0023000],[19.0024000,47.0024000],[19.0025000,47.0025000],[19.0026000,47.0026000],[19.0027000,47.0027000],[19.0028000,47.0028000],[19.0029000,47.0029000],[19.0030000,47.0030000],[19.0031000,47.0031000],[19.0032000,47.0032000],[19.0033000,47.0033000],[19.0034000,47.0034000],[19.0035000,47.0035000],[19.0036000,47.0036000],[19.0037000,47.0037000],[19.0038000,47.0038000],[19.0039000,47.0039000],[19.0040000,47.0040000],[19.0041000,47.0041000],[19.0042000,47.0042000],[19.0043000,47.0043000],[19.0044000,47.0044000],[19.0045000,47.0045000],[19.0046000,47.0046000],[19.0047000,47.0047000],[19.0048000,47.0048000],[19.0049000,47.0049000],[19.0050000,47.0050000],[19.0051000,47.0051000],[19.0052000,47.0052000],[19.0053000,47.0053000],[19.0054000,47.0054000],[19.0055000,47.0055000],[19.0056000,47.0056000],[19.0057000,47.0057000],[19.0058000,47.0058000],[19.0059000,47.0059000],[19.0060000,47.0060000],[19.0061000,47.0061000],[19.0062000,47.0062000],[19.0063000,47.0063000],[19.0064000,47.0064000],[19.0065000,47.0065000],[19.0066000,47.0066000],[19.0067000,47.0067000],[19.0068000,47.0068000],[19.0069000,47.0069000],[19.0070000,47.0070000],[19.0071000,47.0071000],[19.0072000,47.0072000],[19.0073000,47.0073000],[19.0074000,47.0074000],[19.0075000,47.0075000],[19.0076000,47.0076000],[19.0077000,47.0077000],[19.0078000,47.0078000],[19.0079000,47.0079000],[19.0080000,47.0080000],[19.0081000,47.0081000],[19.0082000,47.0082000],[19.0083000,47.0083000],[19.0084000,47.0084000],[19.0085000,47.0085000],[19.0086000,47.0086000],[19.0087000,47.0087000],[19.0088000,47.0088000],[19.0089000,47.0089000],[19.0090000,47.0090000],[19.0091000,47.0091000],[19.0092000,47.0092000],[19.0093000,47.0093000],[19.0094000,47.0094000],[19.0095000,47.0095000],[19.0096000,47.0096000],[19.0097000,47.0097000],[19.0098000,47.0098000],[19.0099000,47.0099000],[19.0100000,47.0100000],[19.0101000,47.0101000],[19.0102000,47.0102000],[19.0103000,47.0103000],[19.0104000,47.0104000],[19.0105000,47.0105000],[19.0106000,47.0106000],[19.0107000,47.0107000],[19.0108000,47.0108000],[19.0109000,47.0109000],[19.0110000,47.0110000],[19.0111000,47.0111000],[19.0112000,47.0112000],[19.0113000,47.0113000],[19.0114000,47.0114000],[19.0115000,47.0115000],[19.0116000,47.0116000],[19.0117000,47.0117000],[19.0118000,47.0118000],[19.0119000,47.0119000],[19.0120000,47.0120000],[19.0121000,47.0121000],[19.0122000,47.0122000],[19.0123000,47.0123000],[19.0124000,47.0124000],[19.0125000,47.0125000],[19.0126000,47.0126000],[19.0127000,47.0127000],[19.0128000,47.0128000],[19.0129000,47.0129000],[19.0130000,47.0130000],[19.0131000,47.0131000],[19.0132000,47.0132000],[19.0133000,47.0133000],[19.0134000,47.0134000],[19.0135000,47.0135000],[19.0136000,47.0136000],[19.0137000,47.0137000],[19.0138000,47.0138000],[19.0139000,47.0139000],[19.0140000,47.0140000],[19.0141000,47.0141000],[19.0142000,47.0142000],[19.0143000,47.0143000],[19.0144000,47.0144000],[19.0145000,47.0145000],[19.0146000,47.0146000],[19.0147000,47.0147000],[19.0148000,47.0148000],[19.0149000,47.0149000],[19.0150000,47.0150000],[19.0151000,47.0151000],[19.0152000,47.0152000],[19.0153000,47.0153000],[19.0154000,47.0154000],[19.0155000,47.0155000],[19.0156000,47.0156000],[19.0157000,47.0157000],[19.0158000,47.0158000],[19.0159000,47.0159000],[19.0160000,47.0160000],[19.0161000,47.0161000],[19.0162000,47.0162000],[19.0163000,47.0163000],[19.0164000,47.0164000],[19.0165000,47.0165000],[19.0166000,47.0166000],[19.0167000,47.0167000],[19.0168000,47.0168000],[19.0169000,47.0169000],[19.0170000,47.0170000],[19.0171000,47.0171000],[19.0172000,47.0172000],[19.0173000,47.0173000],[19.0174000,47.0174000],[19.0175000,47.0175000],[19.0176000,47.0176000],[19.0177000,47.0177000],[19.0178000,47.0178000],[19.0179000,47.0179000],[19.0180000,47.0180000],[19.0181000,47.0181000],[19.0182000,47.0182000],[19.0183000,47.0183000],[19.0184000,47.0184000],[19.0185000,47.0185000],[19.0186000,47.0186000],[19.0187000,47.0187000],[19.0188000,47.0188000],[19.0189000,47.0189000],[19.0190000,47.0190000],[19.0191000,47.0191000],[19.0192000,47.0192000],[19.0193000,47.0193000],[19.0194000,47.0194000],[19.0195000,47.0195000],[19.0196000,47.0196000],[19.0197000,47.0197000],[19.0198000,47.0198000],[19.0199000,47.0199000],[19.0200000,47.0200000],[19.0201000,47.0201000],[19.0202000,47.0202000],[19.0203000,47.0203000],[19.0204000,47.0204000],[19.0205000,47.0205000],[19.0206000,47.0206000],[19.0207000,47.0207000],[19.0208000,47.0208000],[19.0209000,47.0209000],[19.0210000,47.0210000],[19.0211000,47.0211000],[19.0212000,47.0212000],[19.0213000,47.0213000],[19.0214000,47.0214000],[19.0215000,47.0215000],[19.0216000,47.0216000],[19.0217000,47.0217000],[19.0218000,47.0218000],[19.0219000,47.0219000],[19.0220000,47.0220000],[19.0221000,47.0221000],[19.0222000,47.0222000],[19.0223000,47.0223000],[19.0224000,47.0224000],[19.0225000,47.0225000],[19.0226000,47.0226000],[19.0227000,47.0227000],[19.0228000,47.0228000],[19.0229000,47.0229000],[19.0230000,47.0230000],[19.0231000,47.0231000],[19.0232000,47.0232000],[19.0233000,47.0233000],[19.0234000,47.0234000],[19.0235000,47.0235000],[19.0236000,47.0236000],[19.0237000,47.0237000],[19.0238000,47.0238000],[19.0239000,47.0239000],[19.0240000,47.0240000],[19.0241000,47.0241000],[19.0242000,47.0242000],[19.0243000,47.0243000],[19.0244000,47.0244000],[19.0245000,47.0245000],[19.0246000,47.0246000],[19.0247000,47.0247000],[19.0248000,47.0248000],[19.0249000,47.0249000],[19.0250000,47.0250000],[19.0251000,47.0251000],[19.0252000,47.0252000],[19.0253000,47.0253000],[19.0254000,47.0254000],[19.0255000,47.0255000],[19.0256000,47.0256000],[19.0257000,47.0257000],[19.0258000,47.0258000],[19.0259000,47.0259000],[19.0260000,47.0260000],[19.0261000,47.0261000],[19.0262000,47.0262000],[19.0263000,47.0263000],[19.0264000,47.0264000],[19.0265000,47.0265000],[19.0266000,47.0266000],[19.0267000,47.0267000],[19.0268000,47.0268000],[19.0269000,47.0269000],[19.0270000,47.0270000],[19.0271000,47.0271000],[19.0272000,47.0272000],[19.0273000,47.0273000],[19.0274000,47.0274000],[19.0275000,47.0275000],[19.0276000,47.0276000],[19.0277000,47.0277000],[19.0278000,47.0278000],[19.0279000,47.0279000],[19.0280000,47.0280000],[19.0281000,47.0281000],[19.0282000,47.0282000],[19.0283000,47.0283000],[19.0284000,47.0284000],[19.0285000,47.0285000],[19.0286000,47.0286000],[19.0287000,47.0287000],[19.0288000,47.0288000],[19.0289000,47.0289000],[19.0290000,47.0290000],[19.0291000,47.0291000],[19.0292000,47.0292000],[19.0293000,47.0293000],[19.0294000,47.0294000],[19.0295000,47.0295000],[19.0296000,47.0296000],[19.0297000,47.0297000],[19.0298000,47.0298000],[19.0299000,47.0299000],[19.0300000,47.0300000],[19.0301000,47.0301000],[19.0302000,47.0302000],[19.0303000,47.0303000],[19.0304000,47.0304000],[19.0305000,47.0305000],[19.0306000,47.0306000],[19.0307000,47.0307000],[19.0308000,47.0308000],[19.0309000,47.0309000],[19.0310000,47.0310000],[19.0311000,47.0311000],[19.0312000,47.0312000],[19.0313000,47.0313000],[19.0314000,47.0314000],[19.0315000,47.0315000],[19.0316000,47.0316000],[19.0317000,47.0317000],[19.0318000,47.0318000],[19.0319000,47.0319000],[19.0320000,47.0320000],[19.0321000,47.0321000],[19.0322000,47.0322000],[19.0323000,47.0323000],[19.0324000,47.0324000],[19.0325000,47.0325000],[19.0326000,47.0326000],[19.0327000,47.0327000],[19.0328000,47.0328000],[19.0329000,47.0329000],[19.0330000,47.0330000],[19.0331000,47.0331000],[19.0332000,47.0332000],[19.0333000,47.0333000],[19.0334000,47.0334000],[19.0335000,47.0335000],[19.0336000,47.0336000],[19.0337000,47.0337000],[19.0338000,47.0338000],[19.0339000,47.0339000],[19.0340000,47.0340000],[19.0341000,47.0341000],[19.0342000,47.0342000],[19.0343000,47.0343000],[19.0344000,47.0344000],[19.0345000,47.0345000],[19.0346000,47.0346000],[19.0347000,47.0347000],[19.0348000,47.0348000],[19.0349000,47.0349000],[19.0350000,47.0350000],[19.0351000,47.0351000],[19.0352000,47.0352000],[19.0353000,47.0353000],[19.0354000,47.0354000],[19.0355000,47.0355000],[19.0356000,47.0356000],[19.0357000,47.0357000],[19.0358000,47.0358000],[19.0359000,47.0359000],[19.0360000,47.0360000],[19.0361000,47.0361000],[19.0362000,47.0362000],[19.0363000,47.0363000],[19.0364000,47.0364000],[19.0365000,47.0365000],[19.0366000,47.0366000],[19.0367000,47.0367000],[19.0368000,47.0368000],[19.0369000,47.0369000],[19.0370000,47.0370000],[19.0371000,47.0371000],[19.0372000,47.0372000],[19.0373000,47.0373000],[19.0374000,47.0374000],[19.0375000,47.0375000],[19.0376000,47.0376000],[19.0377000,47.0377000],[19.0378000,47.0378000],[19.0379000,47.0379000],[19.0380000,47.0380000],[19.0381000,47.0381000],[19.0382000,47.0382000],[19.0383000,47.0383000],[19.0384000,47.0384000],[19.0385000,47.0385000],[19.0386000,47.0386000],[19.0387000,47.0387000],[19.0388000,47.0388000],[19.0389000,47.0389000],[19.0390000,47.0390000],[19.0391000,47.0391000],[19.0392000,47.0392000],[19.0393000,47.0393000],[19.0394000,47.0394000],[19.0395000,47.0395000],[19.0396000,47.0396000],[19.0397000,47.0397000],[19.0398000,47.0398000],[19.0399000,47.0399000]]]}}'),
	),
},
{
	type => "rule",
	comment => "json args budget - an array of 990 ids before a large value is accepted",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 991" "id:500702,phase:2,deny,status:403,log"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 104015 bytes
		join('', '{"selectedProductIdsForBulkUpdate01":[', join(',', ('123') x 990), '],"attachment":"', 'x' x 100000, '"}'),
	),
},
{
	type => "rule",
	comment => "json args budget - with ProcessPartial, the limit follows the part of the body that is processed",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyLimit 16000
		SecRequestBodyNoFilesLimit 131072
		SecRequestBodyLimitAction ProcessPartial
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 6500" "id:500702,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/JSON: Argument names and values exceed the limit of 1\d{5} bytes for a 1\d{4} byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 39206 bytes
		join('', '{"', 'k' x 200, '":{', join(',', ('"a":1') x 6500), '}}'),
	),
},
{
	type => "rule",
	comment => "json args budget - without Content-Length, names early in the body are refused",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 991" "id:500702,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/JSON: Argument names and values exceed the limit of 65536 bytes for a 8192 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => normalize_raw_request_data(
		qq(
			POST /test.txt HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			User-Agent: $ENV{USER_AGENT}
			Content-Type: application/json
			Transfer-Encoding: chunked

		),
	)
	.encode_chunked(
		join('', '{"selectedProductIdsForBulkUpdate01":[', join(',', ('123') x 990), '],"attachment":"', 'x' x 100000, '"}'),
		1024
	),
},
{
	type => "rule",
	comment => "json args budget - without Content-Length, names late in the body count against the bytes parsed so far",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 801" "id:500702,phase:2,deny,status:403,log"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(
		qq(
			POST /test.txt HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			User-Agent: $ENV{USER_AGENT}
			Content-Type: application/json
			Transfer-Encoding: chunked

		),
	)
	.encode_chunked(
		join('', '{"pad":"', 'x' x 30000, '","', 'k' x 100, '":[', join(',', ('1') x 800), ']}'),
		1024
	),
},
{
	type => "rule",
	comment => "json args budget - SecRequestBodyArgumentsBytesFloor raises the limit, exactly at the limit",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyArgumentsBytesFloor 81200
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500702,phase:2,deny,status:403,log"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 2606 bytes, the arguments take 81200
		join('', '{"', 'k' x 200, '":{', join(',', ('"a":1') x 400), '}}'),
	),
},
{
	type => "rule",
	comment => "json args budget - SecRequestBodyArgumentsBytesFloor, one byte over the limit",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyArgumentsBytesFloor 81199
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500702,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/JSON: Argument names and values exceed the limit of 81199 bytes for a 2606 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 2606 bytes, the arguments take 81200
		join('', '{"', 'k' x 200, '":{', join(',', ('"a":1') x 400), '}}'),
	),
},
{
	type => "rule",
	comment => "json args budget - SecRequestBodyArgumentsBytesFactor raises the limit",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyArgumentsBytesFactor 32
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500702,phase:2,deny,status:403,log"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 2606 bytes, the arguments take 81200
		join('', '{"', 'k' x 200, '":{', join(',', ('"a":1') x 400), '}}'),
	),
},
{
	type => "rule",
	comment => "json args budget - SecRequestBodyArgumentsBytesFactor, over the limit",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyArgumentsBytesFactor 31
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500702,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/JSON: Argument names and values exceed the limit of 80786 bytes for a 2606 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 2606 bytes, the arguments take 81200
		join('', '{"', 'k' x 200, '":{', join(',', ('"a":1') x 400), '}}'),
	),
},
{
	type => "rule",
	comment => "json args budget - the smallest values of both directives",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyArgumentsBytesFactor 1
		SecRequestBodyArgumentsBytesFloor 1
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500702,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/JSON: Argument names and values exceed the limit of 2606 bytes for a 2606 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 2606 bytes, the arguments take 81200
		join('', '{"', 'k' x 200, '":{', join(',', ('"a":1') x 400), '}}'),
	),
},
{
	type => "rule",
	comment => "json args budget - a lower floor leaves the default factor",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyArgumentsBytesFloor 1
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500702,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/JSON: Argument names and values exceed the limit of 20848 bytes for a 2606 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 2606 bytes, the arguments take 81200
		join('', '{"', 'k' x 200, '":{', join(',', ('"a":1') x 400), '}}'),
	),
},
{
	type => "rule",
	comment => "json args budget - a lower factor leaves the default floor",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyArgumentsBytesFactor 1
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500702,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/JSON: Argument names and values exceed the limit of 65536 bytes for a 2606 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 2606 bytes, the arguments take 81200
		join('', '{"', 'k' x 200, '":{', join(',', ('"a":1') x 400), '}}'),
	),
},
{
	type => "rule",
	comment => "json args budget - a very large factor does not overflow",
	# factor * 2606 wraps around to less than 2606 in 64 or 32 bits (the size of long)
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyArgumentsBytesFactor @{[ (length(pack("l!", 0)) == 8) ? "7078566413549330" : "1648108" ]}
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500702,phase:2,deny,status:403,log"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 2606 bytes, the arguments take 81200
		join('', '{"', 'k' x 200, '":{', join(',', ('"a":1') x 400), '}}'),
	),
},
{
	type => "rule",
	comment => "json args budget - a Location inherits both directives",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyArgumentsBytesFactor 1
		SecRequestBodyArgumentsBytesFloor 81200
		<Location /test.txt>
			SecRequestBodyNoFilesLimit 131072
		</Location>
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500702,phase:2,deny,status:403,log"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 2606 bytes, the arguments take 81200
		join('', '{"', 'k' x 200, '":{', join(',', ('"a":1') x 400), '}}'),
	),
},
{
	type => "rule",
	comment => "json args budget - a Location overrides the floor and inherits the factor",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyArgumentsBytesFactor 31
		SecRequestBodyArgumentsBytesFloor 81200
		<Location /test.txt>
			SecRequestBodyArgumentsBytesFloor 1
		</Location>
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500702,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/JSON: Argument names and values exceed the limit of 80786 bytes for a 2606 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 2606 bytes, the arguments take 81200
		join('', '{"', 'k' x 200, '":{', join(',', ('"a":1') x 400), '}}'),
	),
},
{
	type => "rule",
	comment => "json args budget - a Location overrides the factor and inherits the floor",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyArgumentsBytesFactor 32
		SecRequestBodyArgumentsBytesFloor 70000
		<Location /test.txt>
			SecRequestBodyArgumentsBytesFactor 1
		</Location>
		SecRule REQUEST_HEADERS:Content-Type "application/json" \\
			"id:500700,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=JSON"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500701,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500702,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/JSON: Argument names and values exceed the limit of 70000 bytes for a 2606 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/json",
		],
		# 2606 bytes, the arguments take 81200
		join('', '{"', 'k' x 200, '":{', join(',', ('"a":1') x 400), '}}'),
	),
},
{
	type => "rule",
	comment => "args budget - invalid values of the two directives are configuration errors",
	test => sub {
		my %expected = (
			# not a positive number, not only a number, over the range of long
			(map { $_ => 0 } ("0", "-1", "abc", "8k", "8.5", "99999999999999999999")),
			"8" => 1,
		);
		for my $directive ("SecRequestBodyArgumentsBytesFactor", "SecRequestBodyArgumentsBytesFloor") {
			for my $value (sort keys %expected) {
				my @cmd = ($HTTPD, "-d", $opt{S}, "-f", $opt{C}, "-c", "Listen localhost:$opt{p}", "-c", "$directive $value", "-t");
				my $pid = open3(undef, my $fh, undef, @cmd);
				my $out = join("", <$fh>);
				close($fh);
				waitpid($pid, 0);
				my $refused = ($? != 0 and $out =~ /Invalid value for \Q$directive: $value\E/) ? 1 : 0;
				if ($expected{$value} ? $? != 0 : !$refused) {
					msg("$directive $value: unexpected result: $out");
					return 1;
				}
			}
		}
		return 0;
	},
},
