### Empty
{
	type => "tfn",
	name => "cmdLine",
	input => "",
	output => "",
	ret => 1,
},

### Nothing
{
	type => "tfn",
	name => "cmdLine",
	input => "testcase",
	output => "testcase",
	ret => 1,
},

### Basics
{
	type => "tfn",
	name => "cmdLine",
	input => "C^at,  /E'tc'/Pa\\sswd",
	output => "cat/etc/passwd",
	ret => 1,
},
{
	type => "tfn",
	name => "cmdLine",
	input => "localhost;cat /etc/pa'ss'wd",
	output => "localhost cat/etc/passwd",
	ret => 1,
},

### A NUL byte does not end the input, and is kept as data
{
	type => "tfn",
	name => "cmdLine",
	input => "localhost\0;cat /etc/pa'ss'wd",
	output => "localhost\0 cat/etc/passwd",
	ret => 1,
},
{
	type => "tfn",
	name => "cmdLine",
	input => "\0\0x/..",
	output => "\0\0x/..",
	ret => 1,
},
{
	type => "tfn",
	name => "cmdLine",
	input => "TestCase\0",
	output => "testcase\0",
	ret => 1,
},
{
	type => "tfn",
	name => "cmdLine",
	input => "\0",
	output => "\0",
	ret => 1,
},
{
	type => "tfn",
	name => "cmdLine",
	input => "a;\0;b",
	output => "a \0 b",
	ret => 1,
},
{
	type => "tfn",
	name => "cmdLine",
	input => "cat /etc/pa\0ss'w'd",
	output => "cat/etc/pa\0sswd",
	ret => 1,
},
