### Empty
{
	type => "tfn",
	name => "base64Decode",
	input => "",
	output => "",
	ret => 0,
},

### Test values with varying lengths to check padding
{
	type => "tfn",
	name => "base64Decode",
	input => "VGVzdENhc2U=",
	output => "TestCase",
	ret => 1,
},
{
	type => "tfn",
	name => "base64Decode",
	input => "VGVzdENhc2Ux",
	output => "TestCase1",
	ret => 1,
},
{
	type => "tfn",
	name => "base64Decode",
	input => "VGVzdENhc2UxMg==",
	output => "TestCase12",
	ret => 1,
},


### Check with a NUL
{
	type => "tfn",
	name => "base64Decode",
	input => "VGVzdABDYXNl",
	output => "Test\0Case",
	ret => 1,
},

### A padded group, NUL and another padded group: one stream of digits
{
	type => "tfn",
	name => "base64Decode",
	input => "VGVzdENhc2U=\0VGVzdENhc2U=",
	output => "TestCase\x15\x19\x5c\xdd\x10\xd8\x5c\xd9",
	ret => 1,
},

### Bytes outside the alphabet are skipped
{
	type => "tfn",
	name => "base64Decode",
	input => "VGVz.dA==",
	output => "Test",
	ret => 1,
},
{
	type => "tfn",
	name => "base64Decode",
	input => "VGVz dA==",
	output => "Test",
	ret => 1,
},
{
	type => "tfn",
	name => "base64Decode",
	input => "VGVz=dA==",
	output => "Test",
	ret => 1,
},
{
	type => "tfn",
	name => "base64Decode",
	input => ".VGVzdA==",
	output => "Test",
	ret => 1,
},

### Missing or short padding
{
	type => "tfn",
	name => "base64Decode",
	input => "VGVzdA",
	output => "Test",
	ret => 1,
},
{
	type => "tfn",
	name => "base64Decode",
	input => "VGVzdA=",
	output => "Test",
	ret => 1,
},

### NUL does not end decoding
{
	type => "tfn",
	name => "base64Decode",
	input => "VGVz\0dA==",
	output => "Test",
	ret => 1,
},
{
	type => "tfn",
	name => "base64Decode",
	input => "\0VGVzdA==",
	output => "Test",
	ret => 1,
},

### "-" and "_" are not digits of the standard alphabet and are skipped
{
	type => "tfn",
	name => "base64Decode",
	input => "Pj4-Pz8_",
	output => ">>\x0f\xcf",
	ret => 1,
},

### A leading "-" or "_" is skipped, so standard Base64 behind it is decoded
{
	type => "tfn",
	name => "base64Decode",
	input => "-PHNjcmlwdD4=",
	output => "<script>",
	ret => 1,
},
{
	type => "tfn",
	name => "base64Decode",
	input => "_PHNjcmlwdD4=",
	output => "<script>",
	ret => 1,
},
### A lone trailing digit gives no byte
{
	type => "tfn",
	name => "base64Decode",
	input => "VGVz=Q",
	output => "Tes",
	ret => 1,
},
