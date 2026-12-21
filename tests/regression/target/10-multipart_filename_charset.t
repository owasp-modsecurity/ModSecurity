
# 
{
	type => "misc",
	comment => "Testing Variables :: MULTIPART_FILENAME filename* expects charset (1/5)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRuleEngine On
		SecRule &MULTIPART_FILENAME_CHARSET "\@gt 0""id:1,phase:2,deny,t:none,chain"
		SecRule MULTIPART_FILENAME_CHARSET "!\@within utf-8,iso-8859-1,us-ascii" "t:lowercase"
	),
	match_log => {

	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(329),
			"Content-Type" => q(multipart/form-data; boundary=--------------------------756b6d74fa1a8ee2),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="name"
			
			test
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="filedata"; filename="03CB1664.txt"
			Content-Type: text/plain
			
			This is a very small test file..
			----------------------------756b6d74fa1a8ee2--
		),
	    ),
	),
},



# 
{
	type => "misc",
	comment => "Testing Variables :: MULTIPART_FILENAME filename* expects charset (2/5)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRuleEngine On
		SecRule &MULTIPART_FILENAME_CHARSET "\@gt 0""id:1,phase:2,deny,t:none,chain"
		SecRule MULTIPART_FILENAME_CHARSET "!\@rx ^(?:utf-8|iso-8859-1|us-ascii)\$" "t:lowercase"
	),
	match_log => {

	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(358),
			"Content-Type" => q(multipart/form-data; boundary=--------------------------756b6d74fa1a8ee2),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="name"
			
			test
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="filedata"; filename="03CB1664.txt"; filename*=f-8''03CB1664.txt
			Content-Type: text/plain
			
			This is a very small test file..
			----------------------------756b6d74fa1a8ee2--
		),
	    ),
	),
},



# 
{
	type => "misc",
	comment => "Testing Variables :: MULTIPART_FILENAME filename* expects charset (3/5)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRuleEngine On
		SecRule &MULTIPART_FILENAME_CHARSET "\@gt 0""id:1,phase:2,deny,t:none,chain"
		SecRule MULTIPART_FILENAME_CHARSET "!\@rx ^(?:utf-8|iso-8859-1|us-ascii)\$" "t:lowercase"
	),
	match_log => {

	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(360),
			"Content-Type" => q(multipart/form-data; boundary=--------------------------756b6d74fa1a8ee2),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="name"
			
			test
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="filedata"; filename="03CB1664.txt"; filename*=utf-8''03CB1664.txt
			Content-Type: text/plain
			
			This is a very small test file..
			----------------------------756b6d74fa1a8ee2--
		),
	    ),
	),
},



# 
{
	type => "misc",
	comment => "Testing Variables :: MULTIPART_FILENAME_CHARSET",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRuleEngine On
		SecRule MULTIPART_FILENAME_CHARSET "\@strEq utf-8" "id:1,phase:2,pass,t:none,t:trim,t:lowercase"
	),
	match_log => {
		debug => [ qr/Target value: "utf-8"/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(145),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename*=UTF-8''shell.php
			Content-Type: image/jpeg
			
			<?php system($_GET['c']); ?>
			
			--b--
		),
	    ),
	),
},



# 
{
	type => "misc",
	comment => "Testing Variables :: MULTIPART_FILENAME_CHARSET with lowercase",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRuleEngine On
		SecRule MULTIPART_FILENAME_CHARSET "\@strEq utf-8" "id:1,phase:2,pass,t:none,t:trim,t:lowercase"
	),
	match_log => {
		debug => [ qr/Target value: "utf-8"/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(145),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename*=utf-8''shell.php
			Content-Type: image/jpeg
			
			<?php system($_GET['c']); ?>
			
			--b--
		),
	    ),
	),
},



# 
{
	type => "misc",
	comment => "Testing Variables :: MULTIPART_FILENAME_CHARSET with key",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRuleEngine On
		SecRule MULTIPART_FILENAME_CHARSET:file "\@strEq utf-8" "id:1,phase:2,deny,t:none,t:trim,t:lowercase"
	),
	match_log => {
		debug => [ qr/Target value: "utf-8"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(145),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename*=UTF-8''shell.php
			Content-Type: image/jpeg
			
			<?php system($_GET['c']); ?>
			
			--b--
		),
	    ),
	),
},



# 
{
	type => "misc",
	comment => "Testing Variables :: MULTIPART_FILENAME_LANGUAGE",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRuleEngine On
		SecRule MULTIPART_FILENAME_LANGUAGE "\@streq en" "id:1,phase:2,pass,t:none,t:trim,t:lowercase"
	),
	match_log => {
		debug => [ qr/Target value: "en"/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(147),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename*=UTF-8'en'shell.php
			Content-Type: image/jpeg
			
			<?php system($_GET['c']); ?>
			
			--b--
		),
	    ),
	),
},



# 
{
	type => "misc",
	comment => "Testing Variables :: MULTIPART_FILENAME_LANGUAGE with key",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRuleEngine On
		SecRule MULTIPART_FILENAME_LANGUAGE:file "\@strEq fr" "id:1,phase:2,deny,t:none,t:trim,t:lowercase"
	),
	match_log => {
		debug => [ qr/Target value: "fr"/s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(143),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename*=UTF-8'fr'r%C3%A9sum%C3%A9.pdf
			Content-Type: application/pdf
			
			%PDF-1.7
			
			--b--
		),
	    ),
	),
},



# 
{
	type => "misc",
	comment => "Testing Variables :: MULTIPART_FILENAME with duplicate CD header",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRuleEngine On
		SecRule MULTIPART_STRICT_ERROR "\@eq 1" "id:1,phase:2,deny,t:none,chain"
		SecRule MULTIPART_DUPLICATE_PART_HEADER "\@eq 1"
	),
	match_log => {
		debug => [ qr/Multipart: Duplicate part header: Content-Disposition./s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(212),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename*=UTF-8''shell.php
			Content-Disposition: form-data; name="file"; filename="image.jpg"
			Content-Type: image/jpeg
			
			<?php system($_GET['c']); ?>
			
			--b--
		),
	    ),
	),
},



# 
{
	type => "misc",
	comment => "Testing Variables :: MULTIPART_FILENAME with duplicate CT header",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRuleEngine On
		SecRule MULTIPART_STRICT_ERROR "\@eq 1" "id:1,phase:2,deny,t:none,chain"
		SecRule MULTIPART_DUPLICATE_PART_HEADER "\@eq 1"
	),
	match_log => {
		debug => [ qr/Multipart: Duplicate part header: Content-Type./s, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(178),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename*=UTF-8''shell.php
			Content-Type: image/jpeg
			Content-Type: application/x-php
			
			<?php system($_GET['c']); ?>
			
			--b--
		),
	    ),
	),
},



# 
{
	type => "misc",
	comment => "Testing Variables :: MULTIPART_FILENAME filename* expects charset (4/5)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRuleEngine On
		SecRule MULTIPART_FILENAME_CHARSET "\@strEq UTF-8" "id:1,phase:2,deny,t:trim"
	),
	match_log => {

	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(360),
			"Content-Type" => q(multipart/form-data; boundary=--------------------------756b6d74fa1a8ee2),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="name"
			
			test
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="filedata"; filename="03CB1664.txt"; filename*=UTF-8''03CB1664.txt
			Content-Type: text/plain
			
			This is a very small test file..
			----------------------------756b6d74fa1a8ee2--
		),
	    ),
	),
},



# 
{
	type => "misc",
	comment => "Testing Variables :: MULTIPART_FILENAME filename* expects charset (5/5)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecRuleEngine On
		SecRule &MULTIPART_FILENAME_CHARSET "&gt 0" "id:1,phase:2,deny,t:none,chain"
		SecRule MULTIPART_FILENAME_CHARSET "!\@rx ^(?:utf-8|iso-8859-1|us-ascii)\$" "t:none,t:lowercase"
	),
	match_log => {

	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(329),
			"Content-Type" => q(multipart/form-data; boundary=--------------------------756b6d74fa1a8ee2),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="name"
			
			test
			----------------------------756b6d74fa1a8ee2
			Content-Disposition: form-data; name="filedata"; filename="03CB1664.txt"
			Content-Type: text/plain
			
			This is a very small test file..
			----------------------------756b6d74fa1a8ee2--
		),
	    ),
	),
},



#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: utf-8 is allowed",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		error => [ qr/data "RE 0, IP 0, SE 0"/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(133),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename="a.txt"; filename*=utf-8''a.txt
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: UTF-8 is allowed (label case-insensitive)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		error => [ qr/data "RE 0, IP 0, SE 0"/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(133),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename="a.txt"; filename*=UTF-8''a.txt
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: ISO-8859-1 is allowed",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		error => [ qr/data "RE 0, IP 0, SE 0"/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(138),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename="a.txt"; filename*=ISO-8859-1''a.txt
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: Us-Ascii is allowed",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		error => [ qr/data "RE 0, IP 0, SE 0"/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(139),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename="a.txt"; filename*=Us-Ascii''a%7E.txt
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: utf-8 with multi-byte characters is allowed",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		error => [ qr/data "RE 0, IP 0, SE 0"/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(153),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename="resume.txt"; filename*=utf-8''r%C3%A9sum%C3%A9.txt
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: utf-8 adds no byte rule",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		error => [ qr/data "RE 0, IP 0, SE 0"/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(145),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename="a.txt"; filename*=utf-8''a%C2%80%C2%9F.txt
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: iso-8859-1 byte 0xE9 is allowed",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		error => [ qr/data "RE 0, IP 0, SE 0"/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(141),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename="a.txt"; filename*=iso-8859-1''a%E9.txt
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: iso-8859-1 bytes 0xA0 and 0xFF are allowed",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		error => [ qr/data "RE 0, IP 0, SE 0"/s, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(144),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename="a.txt"; filename*=iso-8859-1''a%A0%FF.txt
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: utf8 without hyphen is not allowed",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		debug => [ qr/Multipart: Warning: filename\* charset not allowed: utf8\./s, 1 ],
		error => [ qr/data "RE 0, IP 1, SE 1"/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(132),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename="a.txt"; filename*=utf8''a.txt
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: windows-1252 is not allowed, also next to an equal filename",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		debug => [ qr/Multipart: Warning: filename\* charset not allowed: windows-1252\./s, 1 ],
		error => [ qr/data "RE 0, IP 1, SE 1"/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(148),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename="shell.jsp"; filename*=windows-1252''shell.jsp
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: utf-16 is not allowed",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		debug => [ qr/Multipart: Warning: filename\* charset not allowed: utf-16\./s, 1 ],
		error => [ qr/data "RE 0, IP 1, SE 1"/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(131),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename="x"; filename*=utf-16''%FF%FE
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: IBM037 is not allowed",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		debug => [ qr/Multipart: Warning: filename\* charset not allowed: IBM037\./s, 1 ],
		error => [ qr/data "RE 0, IP 1, SE 1"/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(160),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename="notes.txt"; filename*=IBM037''%A2%88%85%93%93%4B%91%A2%97
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: utf-7 is not allowed",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		debug => [ qr/Multipart: Warning: filename\* charset not allowed: utf-7\./s, 1 ],
		error => [ qr/data "RE 0, IP 1, SE 1"/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(145),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename="shell.php"; filename*=utf-7''shell.+AHA-hp
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: iso-8859-15 is not allowed (no prefix match)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		debug => [ qr/Multipart: Warning: filename\* charset not allowed: iso-8859-15\./s, 1 ],
		error => [ qr/data "RE 0, IP 1, SE 1"/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(139),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename="a.txt"; filename*=iso-8859-15''a.txt
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: utf is not allowed (no prefix match)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		debug => [ qr/Multipart: Warning: filename\* charset not allowed: utf\./s, 1 ],
		error => [ qr/data "RE 0, IP 1, SE 1"/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(131),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename="a.txt"; filename*=utf''a.txt
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: iso-8859-1 byte 0x80 is not allowed",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		debug => [ qr/Multipart: Warning: filename\* byte not allowed under charset iso-8859-1\./s, 1 ],
		error => [ qr/data "RE 0, IP 1, SE 1"/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(141),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename="a.txt"; filename*=iso-8859-1''a%80.txt
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: ISO-8859-1 byte 0x9F is not allowed",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		debug => [ qr/Multipart: Warning: filename\* byte not allowed under charset ISO-8859-1\./s, 1 ],
		error => [ qr/data "RE 0, IP 1, SE 1"/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(141),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename="a.txt"; filename*=ISO-8859-1''a%9F.txt
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: us-ascii byte 0x80 is not allowed",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		debug => [ qr/Multipart: Warning: filename\* byte not allowed under charset us-ascii\./s, 1 ],
		error => [ qr/data "RE 0, IP 1, SE 1"/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(139),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename="a.txt"; filename*=us-ascii''a%80.txt
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: US-ASCII byte 0xFF is not allowed",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		debug => [ qr/Multipart: Warning: filename\* byte not allowed under charset US-ASCII\./s, 1 ],
		error => [ qr/data "RE 0, IP 1, SE 1"/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(139),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename="a.txt"; filename*=US-ASCII''a%FF.txt
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: us-ascii byte 0xE9 after a NUL byte is not allowed",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		debug => [ qr/Multipart: Warning: filename\* byte not allowed under charset us-ascii\./s, 1 ],
		error => [ qr/data "RE 0, IP 1, SE 1"/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(142),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename="a.txt"; filename*=us-ascii''a%00%E9.txt
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: iso-2022-jp without filename is not allowed",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		debug => [ qr/Multipart: Warning: filename\* charset not allowed: iso-2022-jp\./s, 1 ],
		error => [ qr/data "RE 0, IP 1, SE 1"/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(123),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename*=iso-2022-jp''%1B%28B
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: IBM037 before filename is not allowed",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		debug => [ qr/Multipart: Warning: filename\* charset not allowed: IBM037\./s, 1 ],
		error => [ qr/data "RE 0, IP 1, SE 1"/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(160),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename*=IBM037''%A2%88%85%93%93%4B%91%A2%97; filename="notes.txt"
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},

#
{
	type => "misc",
	comment => "MULTIPART_FILENAME_CHARSET allow-list: us-ascii byte 0x80 without filename is not allowed",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRequestBodyAccess On
		SecAction "id:990100,phase:2,pass,log,t:none,msg:'PARSER_STATE',logdata:'RE %{REQBODY_ERROR}, IP %{MULTIPART_INVALID_PART}, SE %{MULTIPART_STRICT_ERROR}'"
		SecRule REQBODY_ERROR "!\@eq 0" "id:990101,phase:2,deny,status:400,log,t:none"
		SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:990102,phase:2,deny,status:400,log,t:none"
	),
	match_log => {
		debug => [ qr/Multipart: Warning: filename\* byte not allowed under charset us-ascii\./s, 1 ],
		error => [ qr/data "RE 0, IP 1, SE 1"/s, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Host" => q(localhost),
			"User-Agent" => q(curl/7.38.0),
			"Accept" => q(*/*),
			"Content-Length" => q(121),
			"Content-Type" => q(multipart/form-data; boundary=b),
			"Expect" => q(100-continue),
		],
	    normalize_raw_request_data(
		q(
			--b
			Content-Disposition: form-data; name="file"; filename*=us-ascii''a%80.txt
			Content-Type: text/plain

			test
			--b--
		),
	    ),
	),
},
