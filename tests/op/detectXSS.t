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
},
{
   type => "op",
   name => "detectXSS",
   input => "<a href=\"ja&NewLine;vascript:alert(1)\">x</a>",
   ret => 1
},
{
   type => "op",
   name => "detectXSS",
   input => "<a href=\"ja\rvascript:alert(1)\">x</a>",
   ret => 1
},
{
   type => "op",
   name => "detectXSS",
   input => "<a href=\"ja&#x09;vascript:alert(1)\">x</a>",
   ret => 1
},
{
   type => "op",
   name => "detectXSS",
   input => "<a href=\"ja&#x0D;vascript:alert(1)\">x</a>",
   ret => 1
},
{
   type => "op",
   name => "detectXSS",
   input => "<form action=\"ja&Tab;vascript:alert(1)\">",
   ret => 1
},
{
   type => "op",
   name => "detectXSS",
   input => "<button formaction=\"ja&#9;vascript:alert(1)\">x</button>",
   ret => 1
},
{
   type => "op",
   name => "detectXSS",
   input => "<a href=\"vb&#9;script:msgbox(1)\">x</a>",
   ret => 1
},
{
   type => "op",
   name => "detectXSS",
   input => "<a href=\"da&Tab;ta:text/html,<script>alert(1)</script>\">x</a>",
   ret => 1
},
{
   type => "op",
   name => "detectXSS",
   input => "<a href=\"view&#9;-source:javascript:alert(1)\">x</a>",
   ret => 1
},
{
   type => "op",
   name => "detectXSS",
   input => "<a href=\"ja&tab;vascript:alert(1)\">x</a>",
   ret => 0
},
{
   type => "op",
   name => "detectXSS",
   input => "<a href=\"&#330;avascript:alert(1)\">x</a>",
   ret => 0
}
