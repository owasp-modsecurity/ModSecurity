# Tests for setvar values containing backslashes
{
	type => "action",
	comment => "preserve unescaped backslashes in setvar values",
	conf => qq(
		SecRuleEngine On
		SecContentInjection On
		SecAction "phase:1,setvar:'tx.test=C:\\temp\\file.txt',id:500900"
		SecAction "phase:2,append:'PATH: \%{tx.test}',id:500901"
	),
	match_response => {
		status => qr/^200$/,
		content => qr/PATH: C:\\temp\\file\.txt$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},

{
	type => "action",
	comment => "preserve escaped backslash behavior in setvar values",
	conf => qq(
		SecRuleEngine On
		SecContentInjection On
		SecAction "phase:1,setvar:'tx.test=C:\\\\temp',id:500902"
		SecAction "phase:2,append:'PATH: \%{tx.test}',id:500903"
	),
	match_response => {
		status => qr/^200$/,
		content => qr/PATH: C:\\temp$/,
	},
	request => new HTTP::Request(
		GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
	),
},
