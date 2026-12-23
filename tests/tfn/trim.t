### Empty
{
	type => "tfn",
	name => "trim",
	input => "",
	output => "",
	ret => 0,
},

### Nothing
{
	type => "tfn",
	name => "trim",
	input => "TestCase",
	output => "TestCase",
	ret => 0,
},
{
	type => "tfn",
	name => "trim",
	input => "Test\0Case",
	output => "Test\0Case",
	ret => 0,
},

### Basics
{
	type => "tfn",
	name => "trim",
	input => "    TestCase",
	output => "TestCase",
	ret => 1,
},
{
	type => "tfn",
	name => "trim",
	input => "TestCase    ",
	output => "TestCase",
	ret => 1,
},
{
	type => "tfn",
	name => "trim",
	input => "    TestCase    ",
	output => "TestCase",
	ret => 1,
},
{
	type => "tfn",
	name => "trim",
	input => "    Test   Case    ",
	output => "Test   Case",
	ret => 1,
},
{
	type => "tfn",
	name => "trim",
	input => "    Test \0 Case    ",
	output => "Test \0 Case",
	ret => 1,
},
{
	type => "tfn",
	name => "trim",
	input => " 	   Test \0 Case 	  	   \r\n  ",
	output => "Test \0 Case",
	ret => 1,
},

### Whitespace only
{
	type => "tfn",
	name => "trim",
	input => " \t\r\n ",
	output => "",
	ret => 1,
},

### NUL bytes at the output boundaries
{
	type => "tfn",
	name => "trim",
	input => "\t\0TestCase\0\r\n",
	output => "\0TestCase\0",
	ret => 1,
},
