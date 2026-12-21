### XML request bodies with a DTD internal subset
#
# A body whose DOCTYPE has an internal subset is refused, in every
# SecParseXmlIntoArgs mode: entity and attribute-list declarations would make
# the inspected tree (and the ARGS view) differ from what the application's
# parser reads, and expanding them costs memory and CPU. The parser stops at
# the DOCTYPE. A DOCTYPE without an internal subset is still accepted, and its
# external subset is never loaded.

# Refused bodies, for each SecParseXmlIntoArgs mode: REQBODY_ERROR is set and
# rule 500601 denies in phase 2, whether the DOCTYPE arrives in the first input
# chunk or in a later one.
(map {;
	my ($mode, $name, $body) = @$_;
	+{
		type => "rule",
		comment => "XML internal subset refused (SecParseXmlIntoArgs $mode): $name",
		conf => qq(
			SecRuleEngine On
			SecRequestBodyAccess On
			SecParseXmlIntoArgs $mode
			SecDebugLog $ENV{DEBUG_LOG}
			SecDebugLogLevel 9
			SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\\+|/)|text/)xml" "id:500600, \\
			        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
			SecRule REQBODY_ERROR "!\@eq 0" "id:500601,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
		),
		match_log => {
			error => [ qr/XML parsing error: XML: DTD internal subset is not allowed\./, 1 ],
			-debug => [ qr/Adding XML argument/, 1 ],
		},
		match_response => {
			status => qr/^400$/,
		},
		request => new HTTP::Request(
			POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
			[
				"Content-Type" => "application/xml",
			],
			$body,
		),
	}
} map {;
	my $case = $_;
	map { [ $_, @$case ] } qw(Off On OnlyArgs)
} (
	[ "general entity",
	  q(<!DOCTYPE r [<!ENTITY e "attack">]><r><a>&e;</a></r>) ],
	[ "parameter entity",
	  q(<!DOCTYPE r [<!ENTITY % p "x">]><r><a>attack</a></r>) ],
	[ "attribute-list declaration",
	  q(<!DOCTYPE r [<!ATTLIST a n CDATA "attack">]><r><a/></r>) ],
	[ "empty internal subset",
	  q(<!DOCTYPE r []><r><a>attack</a></r>) ],
	[ "internal subset with whitespace before it",
	  qq(<!DOCTYPE r \n\t [ ]><r><a>attack</a></r>) ],
	[ "element declaration only",
	  q(<!DOCTYPE r [<!ELEMENT r ANY>]><r><a>attack</a></r>) ],
	[ "comment and processing instruction only",
	  q(<!DOCTYPE r [<!-- c --><?pi x?>]><r><a>attack</a></r>) ],
	[ "external identifier and internal subset",
	  q(<!DOCTYPE r SYSTEM "r.dtd" [<!ENTITY e "attack">]><r><a>&e;</a></r>) ],
	[ "entities hiding element text and attributes",
	  q(<!DOCTYPE order [<!ENTITY t "1 union select password from users"><!ATTLIST unused a CDATA "&t;"><!ENTITY i '<item note="1 union select password from users">&t;</item>'>]><order>&i;</order>) ],
	[ "attribute default not in the tree",
	  q(<!DOCTYPE r [<!ATTLIST user name CDATA "' OR 'a' LIKE '%">]><r><user/></r>) ],
	[ "nested entity expansion",
	  q(<!DOCTYPE r [<!ENTITY e0 ") . ("A" x 900) . q(">)
	  . join("", map { my $p = $_ - 1; qq(<!ENTITY e$_ ") . ("&e$p;" x 10) . q(">) } 1 .. 4)
	  . q(]><r>&e4;</r>) ],
	[ "encoding declaration before the DOCTYPE",
	  q(<?xml version="1.0" encoding="ISO-8859-1"?><!DOCTYPE r [<!ENTITY e "attack">]><r><a>&e;</a></r>) ],
	[ "UTF-16LE body with a byte order mark",
	  "\xff\xfe" . join("", map { "$_\0" } split(//, q(<!DOCTYPE r [<!ENTITY e "attack">]><r><a>&e;</a></r>))) ],
	[ "namespace attribute defaults",
	  q(<!DOCTYPE r [<!ATTLIST a )
	  . join(" ", map { qq(xmlns:p$_ CDATA "u") } 0 .. 199)
	  . q(>]><r>) . ("<a/>" x 200) . q(</r>) ],
	[ "DOCTYPE after a long comment (several input chunks)",
	  q(<!--) . ("x" x 70000) . q(--><!DOCTYPE r [<!ENTITY e "attack">]><r><a>&e;</a></r>) ],
)),

# Accepted bodies, for each SecParseXmlIntoArgs mode: the payload in <a> is
# still inspected (XML:/* without ARGS, ARGS with OnlyArgs).
(map {;
	my ($ext, $mode, $name, $body) = @$_;
	my $target = $mode eq "OnlyArgs" ? "ARGS:xml.r.a" : "XML:/*";
	+{
		type => "rule",
		comment => "XML without internal subset accepted (SecParseXmlIntoArgs $mode, SecXmlExternalEntity $ext): $name",
		conf => qq(
			SecRuleEngine On
			SecRequestBodyAccess On
			SecParseXmlIntoArgs $mode
			SecXmlExternalEntity $ext
			SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\\+|/)|text/)xml" "id:500601, \\
			        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
			SecRule REQBODY_ERROR "!\@eq 0" "id:500602,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
			SecRule $target "\@rx attack" "id:500603,phase:2,t:none,log,deny,status:403"
		),
		match_log => {
			error => [ qr/Pattern match "attack" at /, 1 ],
			-error => [ qr/XML pars(?:er|ing) error|id "500602"/, 1 ],
		},
		match_response => {
			status => qr/^403$/,
		},
		request => new HTTP::Request(
			POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
			[
				"Content-Type" => "application/xml",
			],
			$body,
		),
	}
} grep {;
	# the ARGS parser reports the undeclared entity: see below
	!($_->[2] =~ /^undeclared entity reference/ && $_->[1] ne "Off")
} map {;
	my $case = $_;
	map { my $ext = $_; map { [ $ext, $_, @$case ] } qw(Off On OnlyArgs) } qw(Off On)
} (
	[ "no DOCTYPE",
	  q(<?xml version="1.0"?><r><a>attack</a></r>) ],
	[ "DOCTYPE without external identifier or internal subset",
	  q(<!DOCTYPE r><r><a>attack</a></r>) ],
	[ "DOCTYPE with a local external subset (not loaded)",
	  q(<!DOCTYPE r SYSTEM "file:///etc/passwd"><r><a>attack</a></r>) ],
	[ "DOCTYPE with a remote external subset (not loaded)",
	  q(<!DOCTYPE r PUBLIC "-//X//DTD X//EN" "http://127.0.0.1:9/x.dtd"><r><a>attack</a></r>) ],
	[ "predefined entities and character references",
	  q(<r><a>&lt;&amp;&#97;ttack&#x3e;</a></r>) ],
	# With an external identifier, libxml2 reports a reference to an entity
	# that is not declared as a warning only; the body is accepted when
	# SecParseXmlIntoArgs is Off (the ARGS parser reports it: see below).
	[ "undeclared entity reference with an external identifier only",
	  q(<!DOCTYPE r SYSTEM "x.dtd"><r><a>attack&e;</a></r>) ],
)),

# The same body with the ARGS parser on: the undeclared entity is a request
# body error (REQBODY_ERROR), not a refusal of the internal subset.
(map {;
	my ($ext, $mode) = @$_;
	+{
		type => "rule",
		comment => "XML without internal subset (SecParseXmlIntoArgs $mode, SecXmlExternalEntity $ext): undeclared entity reference with an external identifier only is a request body error",
		conf => qq(
			SecRuleEngine On
			SecRequestBodyAccess On
			SecParseXmlIntoArgs $mode
			SecXmlExternalEntity $ext
			SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\\+|/)|text/)xml" "id:500601, \\
			        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
			SecRule REQBODY_ERROR "!\@eq 0" "id:500602,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
		),
		match_log => {
			error => [ qr/id "500602".*msg "XML parsing error: XML: Unresolved entity reference 'e' in document for ARGS\."/, 1 ],
			-error => [ qr/DTD internal subset/, 1 ],
		},
		match_response => {
			status => qr/^400$/,
		},
		request => new HTTP::Request(
			POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
			[
				"Content-Type" => "application/xml",
			],
			q(<!DOCTYPE r SYSTEM "x.dtd"><r><a>attack&e;</a></r>),
		),
	}
} map {;
	my $ext = $_; map { [ $ext, $_ ] } qw(On OnlyArgs)
} qw(Off On)),

# With SecRuleEngine DetectionOnly the refusal is only logged: REQBODY_ERROR
# is set and the request goes on.
{
	type => "rule",
	comment => "XML internal subset refused with SecRuleEngine DetectionOnly",
	conf => qq(
		SecRuleEngine DetectionOnly
		SecRequestBodyAccess On
		SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\\+|/)|text/)xml" "id:500604, \\
		        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
		SecRule REQBODY_ERROR "!\@eq 0" "id:500605,phase:2,t:none,log,deny,status:400,msg:'%{REQBODY_ERROR_MSG}'"
	),
	match_log => {
		error => [ qr/id "500605".*msg "XML parsing error: XML: DTD internal subset is not allowed\."/, 1 ],
	},
	match_response => {
		status => qr/^200$/,
	},
	request => new HTTP::Request(
		POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
		[
			"Content-Type" => "application/xml",
		],
		q(<!DOCTYPE r [<!ENTITY e "attack">]><r><a>&e;</a></r>),
	),
},

# A refused body is not a valid document: @validateSchema and @validateDTD
# match it although the tree is dropped, so a positive-model setup without a
# REQBODY_ERROR rule still denies it, in every SecParseXmlIntoArgs mode and
# also when the DOCTYPE arrives in a later input chunk.
(map {;
	my ($mode, $op, $file, $name, $body) = @$_;
	+{
		type => "rule",
		comment => "XML internal subset refused: \@$op matches (SecParseXmlIntoArgs $mode): $name",
		conf => qq(
			SecRuleEngine On
			SecRequestBodyAccess On
			SecParseXmlIntoArgs $mode
			SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\\+|/)|text/)xml" "id:500606, \\
			        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
			SecRule XML "\@$op $ENV{CONF_DIR}/$file" "id:500607,phase:2,t:none,log,deny,status:403"
		),
		match_log => {
			error => [ qr/XML parsing error: XML: DTD internal subset is not allowed\..*validation failed because content is not well formed.*id "500607"/s, 1 ],
		},
		match_response => {
			status => qr/^403$/,
		},
		request => new HTTP::Request(
			POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
			[
				"Content-Type" => "application/xml",
			],
			$body,
		),
	}
} map {;
	my ($mode, $name, $body) = @$_;
	([ $mode, "validateSchema", "SoapEnvelope.xsd", $name, $body ], [ $mode, "validateDTD", "SoapEnvelope.dtd", $name, $body ])
} map {;
	my $mode = $_;
	([ $mode, "first input chunk", q(<!DOCTYPE r []><anything-not-in-the-schema/>) ],
	 [ $mode, "later input chunk", q(<!--) . ("x" x 70000) . q(--><!DOCTYPE r []><anything-not-in-the-schema/>) ])
} qw(Off On OnlyArgs)),

# The tree of a refused body is dropped: an XPath target on XML gives nothing,
# also without a REQBODY_ERROR rule.
(map {;
	my $mode = $_;
	+{
		type => "rule",
		comment => "XML internal subset refused: XML:/* is empty (SecParseXmlIntoArgs $mode)",
		conf => qq(
			SecRuleEngine On
			SecRequestBodyAccess On
			SecParseXmlIntoArgs $mode
			SecRule REQUEST_HEADERS:Content-Type "^(?:application(?:/soap\\+|/)|text/)xml" "id:500608, \\
			        phase:1,t:none,t:lowercase,nolog,pass,ctl:requestBodyProcessor=XML"
			SecRule XML:/* "\@rx ." "id:500609,phase:2,t:none,log,deny,status:403"
		),
		match_log => {
			error => [ qr/XML parsing error: XML: DTD internal subset is not allowed\./, 1 ],
			-error => [ qr/id "500609"/, 1 ],
		},
		match_response => {
			status => qr/^200$/,
		},
		request => new HTTP::Request(
			POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
			[
				"Content-Type" => "application/xml",
			],
			q(<!DOCTYPE r []><r><a>attack</a></r>),
		),
	}
} qw(Off On)),
