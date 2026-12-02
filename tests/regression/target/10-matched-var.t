### Operators that read their input as a C string (@ipMatch, @ipMatchFromFile,
### @geoLookup): MATCHED_VAR, cached and shortened transformation results
### (ARGS:ip), and MATCHED_VARS (cases 16-17; case 17 depends on the memory
### layout, see its comment)
###
### Cases 1-7 check MATCHED_VAR without a transformation. Whether they fail on
### an unfixed build depends on what follows the unterminated copy in the
### request pool: they failed in our runs, but an allocation change elsewhere
### can make them pass without the fix. The cases with t:removeWhitespace /
### t:removeNulls further down are deterministic: the stale bytes come from
### the input, not from the pool.

# the 8-byte value fills its pool allocation exactly
{
	type => "target",
	comment => "MATCHED_VAR (\@ipMatch, 8-byte address)",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:ip "\@rx ^[0-9.]+\$" "id:1,phase:1,t:none,deny,status:403,chain"
			SecRule MATCHED_VAR "\@ipMatch 10.0.0.0/8" "t:none"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)\. IPmatch: "10\.0\.0\.1" matched at MATCHED_VAR\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=10.0.0.1",
	),
},
# the 13-byte value leaves 3 bytes of padding in its pool allocation
{
	type => "target",
	comment => "MATCHED_VAR (\@ipMatch, 13-byte address)",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:ip "\@rx ^[0-9.]+\$" "id:1,phase:1,t:none,deny,status:403,chain"
			SecRule MATCHED_VAR "\@ipMatch 10.0.0.0/8" "t:none"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)\. IPmatch: "10\.10\.100\.123" matched at MATCHED_VAR\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=10.10.100.123",
	),
},
# no t: action at all on the chained rule
{
	type => "target",
	comment => "MATCHED_VAR (\@ipMatch, no transformation action)",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:ip "\@rx ^[0-9.]+\$" "id:1,phase:1,t:none,deny,status:403,chain"
			SecRule MATCHED_VAR "\@ipMatch 10.0.0.0/8"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)\. IPmatch: "10\.1\.2\.3" matched at MATCHED_VAR\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=10.1.2.3",
	),
},
# guard: an address outside the list must not match (catches a fix that
# would match everything); on the base it fails with "Rule processing failed"
{
	type => "target",
	comment => "MATCHED_VAR (\@ipMatch, address not in the list, guard)",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:ip "\@rx ^[0-9.]+\$" "id:1,phase:1,t:none,deny,status:403,chain"
			SecRule MATCHED_VAR "\@ipMatch 10.0.0.0/8" "t:none"
	),
	match_log => {
		-error => [ qr/Access denied|Rule processing failed/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=11.1.2.3",
	),
},
# allow-list form: negated operator
{
	type => "target",
	comment => "MATCHED_VAR (!\@ipMatch, address not in the list)",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:ip "\@rx ^[0-9.]+\$" "id:1,phase:1,t:none,deny,status:403,chain"
			SecRule MATCHED_VAR "!\@ipMatch 10.0.0.0/8" "t:none"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)\. Match of "ipMatch 10\.0\.0\.0\/8" against "MATCHED_VAR" required\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=11.1.2.3",
	),
},
# short IPv6 value
{
	type => "target",
	comment => "MATCHED_VAR (\@ipMatch, IPv6 ::1)",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:ip "\@rx ^[0-9a-f:]+\$" "id:1,phase:1,t:none,deny,status:403,chain"
			SecRule MATCHED_VAR "\@ipMatch ::1" "t:none"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)\. IPmatch: "::1" matched at MATCHED_VAR\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=::1",
	),
},
# @ipMatchFromFile uses the same lookup
{
	type => "target",
	comment => "MATCHED_VAR (\@ipMatchFromFile, 8-byte address)",
	conf => sub {
		open(my $fh, ">", "$ENV{TEMP_DIR}/10-matched-var-ips.txt") or die "$!\n";
		print $fh "10.0.0.0/8\n";
		close($fh);
		return qq(
			SecRuleEngine On
			SecRule ARGS:ip "\@rx ^[0-9.]+\$" "id:1,phase:1,t:none,deny,status:403,chain"
				SecRule MATCHED_VAR "\@ipMatchFromFile $ENV{TEMP_DIR}/10-matched-var-ips.txt" "t:none"
		);
	},
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)\. IPmatchFromFile: "10\.0\.0\.1" matched at MATCHED_VAR\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=10.0.0.1",
	),
},
# a NUL byte inside the value: the length is kept, the operator sees the
# bytes after the NUL
{
	type => "target",
	comment => "MATCHED_VAR (embedded NUL byte, length kept)",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:x "\@rx ^a" "id:1,phase:1,t:none,deny,status:403,chain"
			SecRule MATCHED_VAR "\@rx \\x00b\$" "t:none"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)\. Pattern match .* at MATCHED_VAR\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?x=a%00b",
	),
},

### Fully cached transformation result as the input of an operator that
### reads it as a C string (SecCacheTransformations). Pool-layout dependent:
### with debug level 9 an unfixed build failed in our runs, without it the
### unfixed build passed. Kept as a regression test for the cached path.
{
	type => "target",
	comment => "cached transformation (\@ipMatch, second rule with the same t: chain)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecCacheTransformations On "minlen:1"
		SecRule ARGS:ip "\@ipMatch 192.168.0.0/16" "id:1,phase:1,t:none,t:urlDecode,pass,nolog"
		SecRule ARGS:ip "\@ipMatch 10.0.0.0/8" "id:2,phase:1,t:none,t:urlDecode,deny,status:403"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)\. IPmatch: "10\.0\.0\.1" matched at ARGS:ip\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=10%252e0.0.1",
	),
},

### Transformations that shorten the value in place (t:removeWhitespace,
### t:removeNulls, ...) leave the old bytes after the new end. Operators that
### need a C string must stop at the value length. Deterministic: the stale
### bytes come from the request.

# deny-list: trailing spaces removed, "10.0.0.1   " must not be seen
{
	type => "target",
	comment => "t:removeWhitespace (\@ipMatch, trailing spaces)",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:ip "\@ipMatch 10.0.0.0/8" "id:1,phase:1,t:none,t:removeWhitespace,deny,status:403"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)\. IPmatch: "10\.0\.0\.1" matched at ARGS:ip\./, 1 ],
		-error => [ qr/Rule processing failed/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=10.0.0.1%20%20%20",
	),
},
# the stale tail turns "10.0.0.1" into the valid address "10.0.0.11":
# no error at all, just the wrong address checked
{
	type => "target",
	comment => "t:removeWhitespace (\@ipMatch, inner space, stale byte)",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:ip "\@ipMatch 10.0.0.1" "id:1,phase:1,t:none,t:removeWhitespace,deny,status:403"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)\. IPmatch: "10\.0\.0\.1" matched at ARGS:ip\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=10.0.0.%201",
	),
},
# allow-list form: an address outside the list must be denied
{
	type => "target",
	comment => "t:removeWhitespace (!\@ipMatch, trailing space)",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:ip "!\@ipMatch 10.0.0.0/8" "id:1,phase:1,t:none,t:removeWhitespace,deny,status:403"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)\. Match of "ipMatch 10\.0\.0\.0\/8" against "ARGS:ip" required\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=11.1.2.3%20",
	),
},
{
	type => "target",
	comment => "t:removeNulls (\@ipMatch, inner NUL, stale byte)",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:ip "\@ipMatch 10.0.0.1" "id:1,phase:1,t:none,t:removeNulls,deny,status:403"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)\. IPmatch: "10\.0\.0\.1" matched at ARGS:ip\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=10.0.0.%001",
	),
},
{
	type => "target",
	comment => "t:removeWhitespace (\@ipMatchFromFile, trailing spaces)",
	conf => sub {
		open(my $fh, ">", "$ENV{TEMP_DIR}/10-matched-var-ips.txt") or die "$!\n";
		print $fh "10.0.0.0/8\n";
		close($fh);
		return qq(
			SecRuleEngine On
			SecRule ARGS:ip "\@ipMatchFromFile $ENV{TEMP_DIR}/10-matched-var-ips.txt" "id:1,phase:1,t:none,t:removeWhitespace,deny,status:403"
		);
	},
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 1\)\. IPmatchFromFile: "10\.0\.0\.1" matched at ARGS:ip\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=10.0.0.1%20%20",
	),
},
# MATCHED_VAR plus a shortening transformation. The test setup has no GeoIP
# database, so this checks the host string @geoLookup uses, through its
# "attempted without a database" message, not a lookup result.
{
	type => "target",
	comment => "MATCHED_VAR, t:removeWhitespace (\@geoLookup host string)",
	conf => qq(
		SecRuleEngine On
		SecRule ARGS:ip "\@rx ^[0-9. ]+\$" "id:1,phase:1,t:none,pass,nolog,chain"
			SecRule MATCHED_VAR "\@geoLookup" "t:none,t:removeWhitespace"
	),
	match_log => {
		error => [ qr/Geo lookup for "10\.0\.0\.1" attempted without a database\./, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=10.0.0.1%20%20%20",
	),
},

### MATCHED_VARS keeps the whole value. Its values used to be copied up to
### the first NUL byte while the length stayed, so everything that reads the
### value by its length (operators, transformations, macros, logging, and now
### the copy in @ipMatch) read past the copy.

# deterministic: the bytes after the NUL are part of the value
{
	type => "target",
	comment => "MATCHED_VARS (embedded NUL byte, length kept)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRule ARGS:x "\@rx ^a" "id:1,phase:2,t:none,deny,status:403,chain"
			SecRule MATCHED_VARS "\@rx \\x00b\$" "t:none"
	),
	match_log => {
		error => [ qr/Access denied with code 403 \(phase 2\)\. Pattern match .* at ARGS:x\./, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"x=a%00b",
	),
},
# @ipMatch copies MATCHED_VARS by its length: with a large value after the
# NUL, a short copy of the value crashed the child process. The crash
# depends on the memory layout (2 of 3 runs in ours); the case above fails
# without the fix every time.
{
	type => "target",
	comment => "MATCHED_VARS (\@ipMatch, embedded NUL byte, large value)",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecRequestBodyLimit 20000000
		SecRequestBodyNoFilesLimit 20000000
		SecRule ARGS:x "\@rx ^1" "id:1,phase:2,t:none,pass,nolog,chain"
			SecRule MATCHED_VARS "\@ipMatch 10.0.0.0/8" "t:none"
		SecRule ARGS:x "\@rx ^1" "id:2,phase:2,t:none,pass,log,msg:'after'"
	),
	match_log => {
		error => [ qr/msg "after"/, 1 ],
		-error => [ qr/exit signal/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"x=1%00" . ("A" x 8000000),
	),
},
