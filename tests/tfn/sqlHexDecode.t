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

### Literals written back to back: the run of digits is read greedily, as a
### SQL lexer does, so the 0 of the next literal is a digit of this one
{
	type => "tfn",
	name => "sqlHexDecode",
	input => "0x41420x43440X45",
	output => "\x04\x14 x4344E",
	ret => 1,
},
{
	type => "tfn",
	name => "sqlHexDecode",
	input => "0x4142,0x4344",
	output => "AB,CD",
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

### An odd number of digits has an implied leading 0
{
	type => "tfn",
	name => "sqlHexDecode",
	input => "0x093c62 x",
	output => "\x09<b x",
	ret => 1,
},
{
	type => "tfn",
	name => "sqlHexDecode",
	input => "0x93c62 x",
	output => "\x09<b x",
	ret => 1,
},
{
	type => "tfn",
	name => "sqlHexDecode",
	input => "0xa3c7363726970743e",
	output => "\x0a<script>",
	ret => 1,
},
{
	type => "tfn",
	name => "sqlHexDecode",
	input => "a 0x9 0XA3c z 0x414",
	output => "a \x09 \x0a< z \x04\x14",
	ret => 1,
},
{
	type => "tfn",
	name => "sqlHexDecode",
	input => "0x0 0x03c",
	output => "\0 \0<",
	ret => 1,
},

### A one-digit literal at the end of the value
{
	type => "tfn",
	name => "sqlHexDecode",
	input => "a0x9",
	output => "a\x09",
	ret => 1,
},
