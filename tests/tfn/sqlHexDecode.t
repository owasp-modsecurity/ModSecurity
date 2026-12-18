### Empty
{
	type => "tfn",
	name => "sqlHexDecode",
	input => "",
	output => "",
	ret => 1,
},

### Nothing to decode
{
	type => "tfn",
	name => "sqlHexDecode",
	input => "TestCase 0x 0xzz 0xg1 x41 0x",
	output => "TestCase 0x 0xzz 0xg1 x41 0x",
	ret => 1,
},

### Literals
{
	type => "tfn",
	name => "sqlHexDecode",
	input => "a 0x414243 b 0X4142 c",
	output => "a ABC b AB c",
	ret => 1,
},

### A literal at the end of the value
{
	type => "tfn",
	name => "sqlHexDecode",
	input => "id=0x756e696f6e",
	output => "id=union",
	ret => 1,
},

### Literals written back to back
{
	type => "tfn",
	name => "sqlHexDecode",
	input => "0x41420x43440X45",
	output => "ABCDE",
	ret => 1,
},

### A NUL byte in the input does not end the value
{
	type => "tfn",
	name => "sqlHexDecode",
	input => "a\0 0x756e696f6e select",
	output => "a\0 union select",
	ret => 1,
},

### A decoded NUL byte does not end the value
{
	type => "tfn",
	name => "sqlHexDecode",
	input => "0x00 union select 0x4100",
	output => "\0 union select A\0",
	ret => 1,
},
{
	type => "tfn",
	name => "sqlHexDecode",
	input => "0x00",
	output => "\0",
	ret => 1,
},
