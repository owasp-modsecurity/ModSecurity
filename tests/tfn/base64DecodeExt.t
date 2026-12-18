### Empty
{
    "output" => "",
    "input" => "",
    "name" => "base64DecodeExt",
    "type" => "tfn",
    "ret" => 0
},

### Well-formed input
{
    "output" => "TestCase",
    "input" => "VGVzdENhc2U=",
    "name" => "base64DecodeExt",
    "type" => "tfn",
    "ret" => 1
},
{
    "output" => "TestCase1",
    "input" => "VGVzdENhc2Ux",
    "name" => "base64DecodeExt",
    "type" => "tfn",
    "ret" => 1
},
{
    "output" => "TestCase12",
    "input" => "VGVzdENhc2UxMg==",
    "name" => "base64DecodeExt",
    "type" => "tfn",
    "ret" => 1
},
{
    "output" => "Test\0Case",
    "input" => "VGVzdABDYXNl",
    "name" => "base64DecodeExt",
    "type" => "tfn",
    "ret" => 1
},

### A stray "=" is skipped like any other byte outside the alphabet
{
    "output" => "w0sU\x85\xb1\x95\xc9\xd0\xa0\xc4\xa4",
    "input" => "dzBzV==YWxlcnQoMSk=",
    "name" => "base64DecodeExt",
    "type" => "tfn",
    "ret" => 1
},
{
    "output" => "<script>alert(1)</script>",
    "input" => "P=HNjcmlwdD5hbGVydCgxKTwvc2NyaXB0Pg==",
    "name" => "base64DecodeExt",
    "type" => "tfn",
    "ret" => 1
},
{
    "output" => "<script>",
    "input" => "PHNjc=mlwdD4=",
    "name" => "base64DecodeExt",
    "type" => "tfn",
    "ret" => 1
},
{
    "output" => "<script>alert(1)</script>xx",
    "input" => "PHNjcmlwdD5hbGVydCgxKTwvc2NyaXB0Pnh4Q=",
    "name" => "base64DecodeExt",
    "type" => "tfn",
    "ret" => 1
},

### A padded group followed by more digits is decoded as one stream
{
    "output" => "<script>\x18[\x19\\\x9d\n\x0cJO\x0b\xdc\xd8\xdc\x9a\\\x1d\x0f",
    "input" => "PHNjcmlwdD4=YWxlcnQoMSk8L3NjcmlwdD4=",
    "name" => "base64DecodeExt",
    "type" => "tfn",
    "ret" => 1
},

### A lone trailing digit gives no byte
{
    "output" => "ABC",
    "input" => "QUJDQ",
    "name" => "base64DecodeExt",
    "type" => "tfn",
    "ret" => 1
},
{
    "output" => "TestCase1",
    "input" => "VGVzdENhc2Ux9",
    "name" => "base64DecodeExt",
    "type" => "tfn",
    "ret" => 1
},

### NUL does not end decoding
{
    "output" => "Test",
    "input" => "VGVz\0dA==",
    "name" => "base64DecodeExt",
    "type" => "tfn",
    "ret" => 1
},
{
    "output" => "Test",
    "input" => "\0VGVzdA==",
    "name" => "base64DecodeExt",
    "type" => "tfn",
    "ret" => 1
},

### "-" and "_" are not digits of the standard alphabet and are skipped
{
    "output" => "<script>alert(1)</script>",
    "input" => "-PHNjcmlwdD5hbGVydCgxKTwvc2NyaXB0Pg==",
    "name" => "base64DecodeExt",
    "type" => "tfn",
    "ret" => 1
},
{
    "output" => "<script>alert(1)</script>",
    "input" => "_PHNjcmlwdD5hbGVydCgxKTwvc2NyaXB0Pg==",
    "name" => "base64DecodeExt",
    "type" => "tfn",
    "ret" => 1
},
{
    "output" => "ABC<script>",
    "input" => "QUJD-PHNjcmlwdD4=",
    "name" => "base64DecodeExt",
    "type" => "tfn",
    "ret" => 1
},
{
    "output" => ">>\x0f\xcf",
    "input" => "Pj4-Pz8_",
    "name" => "base64DecodeExt",
    "type" => "tfn",
    "ret" => 1
},

### Nothing but bytes outside the alphabet
{
    "output" => "",
    "input" => "=-_.",
    "name" => "base64DecodeExt",
    "type" => "tfn",
    "ret" => 0
}
