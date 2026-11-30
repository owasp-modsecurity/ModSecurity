{
   type => "op",
   name => "detectXSS",
   input => "",
   ret => 0
},
{
   type => "op",
   name => "detectXSS",
   input => "this is not an XSS",
   ret => 0
},
{
   type => "op",
   name => "detectXSS",
   input => "<a href=\"javascript:alert(1)\">)",
   ret => 1
},
{
   type => "op",
   name => "detectXSS",
   input => "<a href=\"ja\tvascript:alert(1)\">x</a>",
   ret => 1
},
{
   type => "op",
   name => "detectXSS",
   input => "<a href=\"ja&Tab;vascript:alert(1)\">x</a>",
   ret => 1
},
{
   type => "op",
   name => "detectXSS",
   input => "<a href=\"ja&#9;vascript:alert(1)\">x</a>",
   ret => 1
},
{
   type => "op",
   name => "detectXSS",
   input => "<a href=\"ja&#13;vascript:alert(1)\">x</a>",
   ret => 1
}
