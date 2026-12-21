### More capture groups than ovector holds (the regex result is 0): the
### whole match is still verified.
{
	type => "op",
	name => "verifyCPF",
	param => '(\d{11})()()()()()()()()()()()()()()()',
	input => "01081751460",
	ret => 1,
},
{
	type => "op",
	name => "verifyCPF",
	param => '(\d{11})()()()()()()()()()()()()()()()',
	input => "01081751461",
	ret => 0,
},
