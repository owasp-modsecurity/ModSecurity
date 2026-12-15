### @ipMatch: a value that is not an address is escaped in the "bad
### specification" message. A non-address is a plain non-match, logged at
### level 4, so the message reaches only the debug log;
### a line feed in it used to start a new line there, and in the error log
### and audit log part H while it was logged at level 1. None of these
### rules matches, so RelevantOnly writes no audit record at all.
{
	type => "misc",
	comment => "ipMatch (line feed and quote in a value that is not an address, IPv4 branch)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecAuditEngine RelevantOnly
		SecAuditLogParts ABHZ
		SecAuditLog $ENV{AUDIT_LOG}
		SecRule ARGS:ip "\@ipMatch 10.0.0.0/8" "id:500415,phase:2,deny,status:403"
	),
	match_log => {
		debug => [ qr/\[4\] IPmatch: bad IPv4 specification "x\\"\\nAction- forged"\.$/m, 1 ],
		-audit => [ qr/^Action- forged/m, 1 ],
		-debug => [ qr/^Action- forged/m, 1 ],
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=x%22%0aAction-%20forged",
	),
},
{
	type => "misc",
	comment => "ipMatch (line feed in a value that is not an address, IPv6 branch)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecAuditEngine RelevantOnly
		SecAuditLogParts ABHZ
		SecAuditLog $ENV{AUDIT_LOG}
		SecRule ARGS:ip "\@ipMatch ::1" "id:500416,phase:2,deny,status:403"
	),
	match_log => {
		debug => [ qr/\[4\] IPmatch: bad IPv6 specification "::x\\nMessage: forged"\.$/m, 1 ],
		-audit => [ qr/^Message: forged/m, 1 ],
		-debug => [ qr/^Message: forged/m, 1 ],
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=::x%0aMessage:%20forged",
	),
},
{
	type => "misc",
	comment => "ipMatch (a long value that is not an address is cut in the message)",
	conf => qq(
		SecRuleEngine On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecAuditEngine RelevantOnly
		SecAuditLogParts ABHZ
		SecAuditLog $ENV{AUDIT_LOG}
		SecRule ARGS:ip "\@ipMatch 10.0.0.0/8" "id:500417,phase:2,deny,status:403"
	),
	match_log => {
		debug => [ qr/\[4\] IPmatch: bad IPv4 specification "a{64}\.\.\."\.$/m, 1 ],
		-audit => [ qr/^Message: .*a{65}/m, 1 ],
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?ip=" . ("a" x 200),
	),
},
