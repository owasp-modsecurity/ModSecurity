### More capture groups than ovector holds (the regex result is 0): the
### whole match is still verified.
{
	type => "op",
	name => "verifySSN",
	param => '(\d{3}-\d{2}-\d{4})()()()()()()()()()()()()()()()',
	input => "212-45-6789",
	ret => 1,
},
{
	type => "op",
	name => "verifySSN",
	param => '(\d{3}-\d{2}-\d{4})()()()()()()()()()()()()()()()',
	input => "123-45-6789",
	ret => 0,
},
