### Budget for the bytes of XML argument names and values (SecParseXmlIntoArgs)

{
	type => "rule",
	comment => "xml args budget - names that repeat a long parent element are bounded",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^text/xml\$" \\
			"id:500710,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500711,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500712,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/XML: Argument names and values exceed the limit of 65536 bytes for a 3605 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/xml",
		],
		# 3605 bytes
		join('', '<', 'r' x 200, '>', join('', ('<a>1</a>') x 400), '</', 'r' x 200, '>'),
	),
},
{
	type => "rule",
	comment => "xml args budget - the budget also applies with SecParseXmlIntoArgs OnlyArgs",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs OnlyArgs
		SecRule REQUEST_HEADERS:Content-Type "^text/xml\$" \\
			"id:500710,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500711,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500712,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/XML: Argument names and values exceed the limit of 65536 bytes for a 3605 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/xml",
		],
		# 3605 bytes
		join('', '<', 'r' x 200, '>', join('', ('<a>1</a>') x 400), '</', 'r' x 200, '>'),
	),
},
{
	type => "rule",
	comment => "xml args budget - arguments of exactly 64 KiB are accepted",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^text/xml\$" \\
			"id:500710,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500711,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 900" "id:500712,phase:2,deny,status:403,log"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/xml",
		],
		# 8071 bytes
		join('', '<', 'r' x 65, '>', join('', ('<a>12</a>') x 736, ('<a>1</a>') x 164), '</', 'r' x 65, '>'),
	),
},
{
	type => "rule",
	comment => "xml args budget - arguments one byte over 64 KiB are refused",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^text/xml\$" \\
			"id:500710,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500711,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 900" "id:500712,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/Argument names and values exceed the limit of 65536 bytes for a 8072 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/xml",
		],
		# 8072 bytes
		join('', '<', 'r' x 65, '>', join('', ('<a>12</a>') x 737, ('<a>1</a>') x 163), '</', 'r' x 65, '>'),
	),
},
{
	type => "rule",
	comment => "xml args budget - above 64 KiB, arguments of exactly 8 times the body size are accepted",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^text/xml\$" \\
			"id:500710,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500711,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 17" "id:500712,phase:2,deny,status:403,log"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/xml",
		],
		# 8571 bytes
		join('', '<', 'r' x 4026, '>', join('', ('<a>12</a>') x 7, ('<a>1</a>') x 10), '</', 'r' x 4026, '>', ' ' x 371),
	),
},
{
	type => "rule",
	comment => "xml args budget - above 64 KiB, arguments one byte over 8 times the body size are refused",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^text/xml\$" \\
			"id:500710,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500711,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 17" "id:500712,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/Argument names and values exceed the limit of 68560 bytes for a 8570 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/xml",
		],
		# 8570 bytes
		join('', '<', 'r' x 4026, '>', join('', ('<a>1</a>') x 17), '</', 'r' x 4026, '>', ' ' x 377),
	),
},
{
	type => "rule",
	comment => "xml args budget - in DetectionOnly the request passes with REQBODY_ERROR set",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^text/xml\$" \\
			"id:500710,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500711,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500712,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/XML: Argument names and values exceed the limit of 65536 bytes for a 3605 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/xml",
		],
		# 3605 bytes
		join('', '<', 'r' x 200, '>', join('', ('<a>1</a>') x 400), '</', 'r' x 200, '>'),
	),
},
{
	type => "rule",
	comment => "xml args budget - a body without Content-Length is refused over the floor",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^text/xml\$" \\
			"id:500710,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500711,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500712,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/XML: Argument names and values exceed the limit of \d+ bytes for a \d+ byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => normalize_raw_request_data(
		qq(
			POST /test.txt HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			User-Agent: $ENV{USER_AGENT}
			Content-Type: text/xml
			Transfer-Encoding: chunked

		),
	)
	.encode_chunked(
		join('', '<', 'r' x 200, '>', join('', ('<a>1</a>') x 400), '</', 'r' x 200, '>'),
		1024
	),
},
{
	type => "rule",
	comment => "xml args budget - without Content-Length, leaves late in the body count against the bytes parsed so far",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^text/xml\$" \\
			"id:500710,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500711,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 801" "id:500712,phase:2,deny,status:403,log"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => normalize_raw_request_data(
		qq(
			POST /test.txt HTTP/1.1
			Host: $ENV{SERVER_NAME}:$ENV{SERVER_PORT}
			User-Agent: $ENV{USER_AGENT}
			Content-Type: text/xml
			Transfer-Encoding: chunked

		),
	)
	.encode_chunked(
		join('', '<r><p>', 'x' x 30000, '</p><', 'k' x 100, '>', join('', ('<a>1</a>') x 800), '</', 'k' x 100, '></r>'),
		1024
	),
},
{
	type => "rule",
	comment => "xml args budget - an ordinary nested document is accepted",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^text/xml\$" \\
			"id:500710,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500711,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 182" "id:500712,phase:2,deny,status:403,log"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/xml",
		],
		# 4248 bytes
		join('', '<order><customer><name>Jane Doe</name><city>Budapest</city></customer><item><id>0</id><name>item number 0</name><price>0.5</price></item><item><id>1</id><name>item number 1</name><price>1.5</price></item><item><id>2</id><name>item number 2</name><price>2.5</price></item><item><id>3</id><name>item number 3</name><price>3.5</price></item><item><id>4</id><name>item number 4</name><price>4.5</price></item><item><id>5</id><name>item number 5</name><price>5.5</price></item><item><id>6</id><name>item number 6</name><price>6.5</price></item><item><id>7</id><name>item number 7</name><price>7.5</price></item><item><id>8</id><name>item number 8</name><price>8.5</price></item><item><id>9</id><name>item number 9</name><price>9.5</price></item><item><id>10</id><name>item number 10</name><price>10.5</price></item><item><id>11</id><name>item number 11</name><price>11.5</price></item><item><id>12</id><name>item number 12</name><price>12.5</price></item><item><id>13</id><name>item number 13</name><price>13.5</price></item><item><id>14</id><name>item number 14</name><price>14.5</price></item><item><id>15</id><name>item number 15</name><price>15.5</price></item><item><id>16</id><name>item number 16</name><price>16.5</price></item><item><id>17</id><name>item number 17</name><price>17.5</price></item><item><id>18</id><name>item number 18</name><price>18.5</price></item><item><id>19</id><name>item number 19</name><price>19.5</price></item><item><id>20</id><name>item number 20</name><price>20.5</price></item><item><id>21</id><name>item number 21</name><price>21.5</price></item><item><id>22</id><name>item number 22</name><price>22.5</price></item><item><id>23</id><name>item number 23</name><price>23.5</price></item><item><id>24</id><name>item number 24</name><price>24.5</price></item><item><id>25</id><name>item number 25</name><price>25.5</price></item><item><id>26</id><name>item number 26</name><price>26.5</price></item><item><id>27</id><name>item number 27</name><price>27.5</price></item><item><id>28</id><name>item number 28</name><price>28.5</price></item><item><id>29</id><name>item number 29</name><price>29.5</price></item><item><id>30</id><name>item number 30</name><price>30.5</price></item><item><id>31</id><name>item number 31</name><price>31.5</price></item><item><id>32</id><name>item number 32</name><price>32.5</price></item><item><id>33</id><name>item number 33</name><price>33.5</price></item><item><id>34</id><name>item number 34</name><price>34.5</price></item><item><id>35</id><name>item number 35</name><price>35.5</price></item><item><id>36</id><name>item number 36</name><price>36.5</price></item><item><id>37</id><name>item number 37</name><price>37.5</price></item><item><id>38</id><name>item number 38</name><price>38.5</price></item><item><id>39</id><name>item number 39</name><price>39.5</price></item><item><id>40</id><name>item number 40</name><price>40.5</price></item><item><id>41</id><name>item number 41</name><price>41.5</price></item><item><id>42</id><name>item number 42</name><price>42.5</price></item><item><id>43</id><name>item number 43</name><price>43.5</price></item><item><id>44</id><name>item number 44</name><price>44.5</price></item><item><id>45</id><name>item number 45</name><price>45.5</price></item><item><id>46</id><name>item number 46</name><price>46.5</price></item><item><id>47</id><name>item number 47</name><price>47.5</price></item><item><id>48</id><name>item number 48</name><price>48.5</price></item><item><id>49</id><name>item number 49</name><price>49.5</price></item><item><id>50</id><name>item number 50</name><price>50.5</price></item><item><id>51</id><name>item number 51</name><price>51.5</price></item><item><id>52</id><name>item number 52</name><price>52.5</price></item><item><id>53</id><name>item number 53</name><price>53.5</price></item><item><id>54</id><name>item number 54</name><price>54.5</price></item><item><id>55</id><name>item number 55</name><price>55.5</price></item><item><id>56</id><name>item number 56</name><price>56.5</price></item><item><id>57</id><name>item number 57</name><price>57.5</price></item><item><id>58</id><name>item number 58</name><price>58.5</price></item><item><id>59</id><name>item number 59</name><price>59.5</price></item></order>'),
	),
},
{
	type => "rule",
	comment => "xml args budget - attributes on a long element path are bounded",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^text/xml\$" \\
			"id:500710,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500711,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 401" "id:500712,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/XML: Argument names and values exceed the limit of 65536 bytes for a 3899 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/xml",
		],
		# 3899 bytes
		join('', '<', 'r' x 200, '><e ', join(' ', map { "a$_=\"1\"" } 0 .. 399), '/></', 'r' x 200, '>'),
	),
},
{
	type => "rule",
	comment => "xml args budget - namespace declarations on a long element path are bounded",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs On
		SecRule REQUEST_HEADERS:Content-Type "^text/xml\$" \\
			"id:500710,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500711,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 401" "id:500712,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/XML: Argument names and values exceed the limit of 65536 bytes for a 6299 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/xml",
		],
		# 6299 bytes
		join('', '<', 'r' x 200, '><e ', join(' ', map { "xmlns:p$_=\"u\"" } 0 .. 399), '/></', 'r' x 200, '>'),
	),
},
{
	type => "rule",
	comment => "xml args budget - SecRequestBodyArgumentsBytesFloor raises the limit, exactly at the limit",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs On
		SecRequestBodyArgumentsBytesFloor 82800
		SecRule REQUEST_HEADERS:Content-Type "^text/xml\$" \\
			"id:500710,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500711,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500712,phase:2,deny,status:403,log"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/xml",
		],
		# 3605 bytes, the arguments take 82800
		join('', '<', 'r' x 200, '>', join('', ('<a>1</a>') x 400), '</', 'r' x 200, '>'),
	),
},
{
	type => "rule",
	comment => "xml args budget - SecRequestBodyArgumentsBytesFloor, one byte over the limit",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs On
		SecRequestBodyArgumentsBytesFloor 82799
		SecRule REQUEST_HEADERS:Content-Type "^text/xml\$" \\
			"id:500710,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500711,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500712,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/XML: Argument names and values exceed the limit of 82799 bytes for a 3605 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/xml",
		],
		# 3605 bytes, the arguments take 82800
		join('', '<', 'r' x 200, '>', join('', ('<a>1</a>') x 400), '</', 'r' x 200, '>'),
	),
},
{
	type => "rule",
	comment => "xml args budget - SecRequestBodyArgumentsBytesFactor raises the limit",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs On
		SecRequestBodyArgumentsBytesFactor 23
		SecRule REQUEST_HEADERS:Content-Type "^text/xml\$" \\
			"id:500710,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500711,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500712,phase:2,deny,status:403,log"
	),
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/xml",
		],
		# 3605 bytes, the arguments take 82800
		join('', '<', 'r' x 200, '>', join('', ('<a>1</a>') x 400), '</', 'r' x 200, '>'),
	),
},
{
	type => "rule",
	comment => "xml args budget - SecRequestBodyArgumentsBytesFactor, over the limit",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs On
		SecRequestBodyArgumentsBytesFactor 22
		SecRule REQUEST_HEADERS:Content-Type "^text/xml\$" \\
			"id:500710,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500711,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500712,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/XML: Argument names and values exceed the limit of 79310 bytes for a 3605 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/xml",
		],
		# 3605 bytes, the arguments take 82800
		join('', '<', 'r' x 200, '>', join('', ('<a>1</a>') x 400), '</', 'r' x 200, '>'),
	),
},
{
	type => "rule",
	comment => "xml args budget - the smallest values of both directives",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecParseXmlIntoArgs On
		SecRequestBodyArgumentsBytesFactor 1
		SecRequestBodyArgumentsBytesFloor 1
		SecRule REQUEST_HEADERS:Content-Type "^text/xml\$" \\
			"id:500710,phase:1,t:none,t:lowercase,pass,nolog,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500711,phase:2,deny,status:400,log"
		SecRule &ARGS "\@eq 400" "id:500712,phase:2,deny,status:403,log"
	),
	match_log => {
		debug => [ qr/XML: Argument names and values exceed the limit of 3605 bytes for a 3605 byte request body/, 1 ],
	},
	match_response => {
		status => qr/^400$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "text/xml",
		],
		# 3605 bytes, the arguments take 82800
		join('', '<', 'r' x 200, '>', join('', ('<a>1</a>') x 400), '</', 'r' x 200, '>'),
	),
},
