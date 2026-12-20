### Regex errors in @verifyCC, @verifyCPF and @verifySSN are handled as in
### @rx: a PCRE limit sets TX:MSC_PCRE_LIMITS_EXCEEDED and the rule goes on
### with its next variable; another regex error sets TX:MSC_PCRE_ERROR.
###
### The lazy [ -]*? in the patterns below takes one separator per step, so a
### digit followed by a long run of dashes exceeds a low match limit.

{
	type => "misc",
	comment => "PCRE limits in verifyCC: the next variable is still inspected",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecPcreMatchLimit 100
		SecPcreMatchLimitRecursion 100
		SecRule ARGS "\@verifyCC (?:\\\\d[ -]*?){13,16}" "id:500920,phase:2,deny,status:403,t:none,log"
	),
	match_log => {
		debug => [ qr/PCRE limits exceeded/, 1 ],
		-error => [ qr/Rule processing failed|exit signal/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"note=9" . ("-" x 1200) . "&card=4111111111111111",
	),
},
{
	type => "misc",
	comment => "PCRE limits in verifyCC: TX:MSC_PCRE_LIMITS_EXCEEDED is set",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecPcreMatchLimit 100
		SecPcreMatchLimitRecursion 100
		SecRule ARGS "\@verifyCC (?:\\\\d[ -]*?){13,16}" "id:500921,phase:2,deny,status:403,t:none,log"
		SecRule TX:MSC_PCRE_LIMITS_EXCEEDED "!\@streq 0" "id:500922,phase:2,deny,status:500,t:none,log"
	),
	match_log => {
		debug => [ qr/PCRE limits exceeded/, 1 ],
		-error => [ qr/Rule processing failed|exit signal/, 1 ],
	},
	match_response => {
		status => qr/^500$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"card=9" . ("-" x 1200) . "4111111111111111",
	),
},
# A negated rule does not match on a PCRE limit (as !@rx).
{
	type => "misc",
	comment => "PCRE limits in verifyCC: a negated rule does not match",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecPcreMatchLimit 100
		SecPcreMatchLimitRecursion 100
		SecRule ARGS:card "!\@verifyCC (?:\\\\d[ -]*?){13,16}" "id:500923,phase:2,deny,status:403,t:none,log"
	),
	match_log => {
		debug => [ qr/PCRE limits exceeded/, 1 ],
		-error => [ qr/Rule processing failed|exit signal/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"card=9" . ("-" x 1200),
	),
},
{
	type => "misc",
	comment => "PCRE limits in verifyCPF: the next variable is still inspected",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecPcreMatchLimit 100
		SecPcreMatchLimitRecursion 100
		SecRule ARGS "\@verifyCPF (?:\\\\d[ .-]*?){11}" "id:500924,phase:2,deny,status:403,t:none,log"
	),
	match_log => {
		debug => [ qr/PCRE limits exceeded/, 1 ],
		-error => [ qr/Rule processing failed|exit signal/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"note=9" . ("-" x 1200) . "&cpf=01081751460",
	),
},
{
	type => "misc",
	comment => "PCRE limits in verifySSN: the next variable is still inspected",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecPcreMatchLimit 100
		SecPcreMatchLimitRecursion 100
		SecRule ARGS "\@verifySSN (?:\\\\d[ -]*?){9}" "id:500925,phase:2,deny,status:403,t:none,log"
	),
	match_log => {
		debug => [ qr/PCRE limits exceeded/, 1 ],
		-error => [ qr/Rule processing failed|exit signal/, 1 ],
	},
	match_response => {
		status => qr/^403$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"note=9" . ("-" x 1200) . "&ssn=212-45-6789",
	),
},
# Another regex error sets TX:MSC_PCRE_ERROR. PCRE2 10.47 and later fail this
# match with "disallowed use of \K in lookaround" (status 409); PCRE2 10.46
# and earlier and the legacy PCRE library report an empty match instead, which
# is not a card number (status 200). Only the 409 path tests the error: a
# failed rule without the flag gives 200 and no Luhn check, and fails. The
# error message ends with the error code: msc_regexec_ex() gives no text.
{
	type => "misc",
	comment => "Regex error in verifyCC: TX:MSC_PCRE_ERROR is set",
	conf => qq(
		SecRuleEngine On
		SecRequestBodyAccess On
		SecDebugLog $ENV{DEBUG_LOG}
		SecDebugLogLevel 9
		SecRule ARGS:card "\@verifyCC (?=(?1))4|(41\\\\K)" "id:500926,phase:2,deny,status:403,t:none,log"
		SecRule TX:MSC_PCRE_ERROR "!\@streq 0" "id:500927,phase:2,deny,status:409,t:none,log"
	),
	match_log => {
		debug => [ qr/Access denied with code 409 \(phase 2\)|CC# Luhn check failed at target offset 1/, 1 ],
		-debug => [ qr/regex execution failed \(-?\d+\):/, 1 ],
		-error => [ qr/exit signal/, 1 ],
	},
	match_response => {
		status => qr/^(200|409)$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/index.html",
		[
			"Content-Type" => "application/x-www-form-urlencoded",
		],
		"card=41",
	),
},
