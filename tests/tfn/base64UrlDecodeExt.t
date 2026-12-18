### Empty
{
    "output" => "",
    "input" => "",
    "name" => "base64UrlDecodeExt",
    "type" => "tfn",
    "ret" => 0
},

### URL-safe digits "-" and "_" (RFC 4648, section 5)
{
    "output" => "{\"p\":\"xx~\",\"alg\":\"none\",\"typ\":\"JWT\"}",
    "input" => "eyJwIjoieHh-IiwiYWxnIjoibm9uZSIsInR5cCI6IkpXVCJ9",
    "name" => "base64UrlDecodeExt",
    "type" => "tfn",
    "ret" => 1
},
{
    "output" => "{\"p\":\"xx?\",\"alg\":\"none\",\"typ\":\"JWT\"}",
    "input" => "eyJwIjoieHg_IiwiYWxnIjoibm9uZSIsInR5cCI6IkpXVCJ9",
    "name" => "base64UrlDecodeExt",
    "type" => "tfn",
    "ret" => 1
},
{
    "output" => ">>>???",
    "input" => "Pj4-Pz8_",
    "name" => "base64UrlDecodeExt",
    "type" => "tfn",
    "ret" => 1
},

### "+" and "/" keep their standard meaning
{
    "output" => "{\"p\":\"xx~\",\"alg\":\"none\",\"typ\":\"JWT\"}",
    "input" => "eyJwIjoieHh+IiwiYWxnIjoibm9uZSIsInR5cCI6IkpXVCJ9",
    "name" => "base64UrlDecodeExt",
    "type" => "tfn",
    "ret" => 1
},
{
    "output" => ">>>???",
    "input" => "Pj4+Pz8/",
    "name" => "base64UrlDecodeExt",
    "type" => "tfn",
    "ret" => 1
},

### A stray "=" and NUL are skipped, as in base64DecodeExt
{
    "output" => "<script>",
    "input" => "P=HNjcmlwdD4=",
    "name" => "base64UrlDecodeExt",
    "type" => "tfn",
    "ret" => 1
},
{
    "output" => "Test",
    "input" => "VGVz\0dA",
    "name" => "base64UrlDecodeExt",
    "type" => "tfn",
    "ret" => 1
}
