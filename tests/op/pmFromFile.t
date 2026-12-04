### No Match
{
	type => "op",
	name => "pmFromFile",
	param => "op/pmFromFile-01.dat",
	input => "xxxyyyzzz",
	ret => 0,
},

### Multiple
{
	type => "op",
	name => "pmFromFile",
	param => "op/pmFromFile-01.dat",
	input => "defxxxyyy",
	ret => 1,
},
{
	type => "op",
	name => "pmFromFile",
	param => "op/pmFromFile-01.dat",
	input => "xxxdefyyy",
	ret => 1,
},
{
	type => "op",
	name => "pmFromFile",
	param => "op/pmFromFile-01.dat",
	input => "xxxyyydef",
	ret => 1,
},
{
	type => "op",
	name => "pmFromFile",
	param => "op/pmFromFile-01.dat",
	input => "xxx yyy zzz",
	ret => 1,
},
{
	type => "op",
	name => "pmFromFile",
	param => "op/pmFromFile-01.dat",
	input => "xxx yyy",
	ret => 0,
},

### Phrase that starts inside the prefix of a longer phrase (fail links)
{
	type => "op",
	name => "pmFromFile",
	param => "op/pmFromFile-02.dat",
	input => "Mozilla/5.0 (compatible; ant-html)",
	ret => 1,
},
### Controls: these also pass without the fix
{
	type => "op",
	name => "pmFromFile",
	param => "op/pmFromFile-02.dat",
	input => "ant-html",
	ret => 1,
},
{
	type => "op",
	name => "pmFromFile",
	param => "op/pmFromFile-02.dat",
	input => "Mozilla/5.0 (compatible; Nikto/2.5)",
	ret => 1,
},
{
	type => "op",
	name => "pmFromFile",
	param => "op/pmFromFile-02.dat",
	input => "Mozilla/5.0 (compatible; other)",
	ret => 0,
},
