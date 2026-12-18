### Multipart parser: nested multipart parts (GHSA-f2wv-xwh6-49f2)

# nested multipart/mixed part is a strict error
{
    type => "misc",
    comment => "multipart parser: nested multipart/mixed part is a strict error (1/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\): name "upload"/, 1 ],
        error => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\).*failed strict validation: .*IP 1, IH 0, FL 0/s, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
        normalize_raw_request_data(
            q(
                --0000
                Content-Disposition: form-data; name="upload"
                Content-Type: multipart/mixed; boundary=inner-boundary
                
                --inner-boundary
                Content-Disposition: attachment; filename="shell.php"
                
                UPLOAD-CONTROL
                --inner-boundary--
                --0000--
            ),
        ),
    ),
},

# nested part, media type in upper case after extra whitespace
{
    type => "misc",
    comment => "multipart parser: nested part, media type in upper case after extra whitespace (2/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Warning: nested multipart part not inspected/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"\r\n" .
            "Content-Type: \x0cMULTIPART/Alternative; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# nested part inside a file part (outer filename present)
{
    type => "misc",
    comment => "multipart parser: nested part inside a file part (outer filename present) (3/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\)/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
        normalize_raw_request_data(
            q(
                --0000
                Content-Disposition: form-data; name="upload"; filename="outer.txt"
                Content-Type: multipart/mixed; boundary=inner-boundary
                
                --inner-boundary
                Content-Disposition: attachment; filename="shell.php"
                
                UPLOAD-CONTROL
                --inner-boundary--
                --0000--
            ),
        ),
    ),
},

# control: ordinary file part with a data line starting with --
{
    type => "misc",
    comment => "multipart parser: control: ordinary file part with a data line starting with -- (4/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        -debug => [ qr/nested multipart/, 1 ],
        -error => [ qr/failed strict validation/, 1 ],
    },
    match_response => {
        status => qr/^200$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
        normalize_raw_request_data(
            q(
                --0000
                Content-Disposition: form-data; name="upload"; filename="notes.txt"
                Content-Type: text/plain
                
                first line
                --not-a-boundary
                last line
                --0000--
            ),
        ),
    ),
},

# control: media type that only contains the word multipart
{
    type => "misc",
    comment => "multipart parser: control: media type that only contains the word multipart (5/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        -debug => [ qr/nested multipart/, 1 ],
        -error => [ qr/failed strict validation/, 1 ],
    },
    match_response => {
        status => qr/^200$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
        normalize_raw_request_data(
            q(
                --0000
                Content-Disposition: form-data; name="upload"; filename="data.bin"
                Content-Type: application/x-multipart
                
                UPLOAD-CONTROL
                --0000--
            ),
        ),
    ),
},

# vertical tab before the media type
{
    type => "misc",
    comment => "multipart parser: vertical tab before the media type (6/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\)/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"\r\n" .
            "Content-Type:\x0bmultipart/mixed; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# lone CR before the media type
{
    type => "misc",
    comment => "multipart parser: lone CR before the media type (7/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\)/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"\r\n" .
            "Content-Type: \rmultipart/mixed; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# lower-case header name
{
    type => "misc",
    comment => "multipart parser: lower-case header name (8/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\)/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"\r\n" .
            "content-type: multipart/mixed; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# folded header value
{
    type => "misc",
    comment => "multipart parser: folded header value (9/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\)/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"\r\n" .
            "Content-Type:\r\n" .
            " multipart/mixed; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# control: empty Content-Type value
{
    type => "misc",
    comment => "multipart parser: control: empty Content-Type value (10/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        -debug => [ qr/nested multipart/, 1 ],
        -error => [ qr/failed strict validation/, 1 ],
    },
    match_response => {
        status => qr/^200$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"\r\n" .
            "Content-Type:\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--0000--\r\n",
    ),
},

# two nested parts write one error-log line
{
    type => "misc",
    comment => "multipart parser: two nested parts write one error-log line (11/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        error => [ qr/nested multipart body is not inspected\): name "a"/, 1 ],
        -error => [ qr/nested multipart body is not inspected\): name "b"/, 1 ],
        debug => [ qr/\[4\] Multipart: Invalid part \(nested multipart body is not inspected\): name "b"/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"a\"\r\n" .
            "Content-Type: multipart/mixed; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"b\"\r\n" .
            "Content-Type: multipart/mixed; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# saved web page (multipart/related file part) is rejected too
{
    type => "misc",
    comment => "multipart parser: saved web page (multipart/related file part) is rejected too (12/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\): name "upload"/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
        normalize_raw_request_data(
            q(
                --0000
                Content-Disposition: form-data; name="upload"; filename="page.mht"
                Content-Type: multipart/related; boundary=inner-boundary; type="text/html"
                
                --inner-boundary
                Content-Type: text/html
                Content-Location: https://example.com/
                
                <html><body>saved page</body></html>
                --inner-boundary--
                --0000--
            ),
        ),
    ),
},

# multipart/related part without a filename
{
    type => "misc",
    comment => "multipart parser: multipart/related part without a filename (13/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\)/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
        normalize_raw_request_data(
            q(
                --0000
                Content-Disposition: form-data; name="upload"
                Content-Type: multipart/related; boundary=inner-boundary
                
                --inner-boundary
                Content-Disposition: attachment; filename="shell.php"
                
                UPLOAD-CONTROL
                --inner-boundary--
                --0000--
            ),
        ),
    ),
},

# nested Multipart/Mixed part with a filename, mixed case
{
    type => "misc",
    comment => "multipart parser: nested Multipart/Mixed part with a filename, mixed case (14/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\)/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
        normalize_raw_request_data(
            q(
                --0000
                Content-Disposition: form-data; name="upload"; filename="outer.txt"
                Content-Type: Multipart/Mixed; boundary=inner-boundary
                
                --inner-boundary
                Content-Disposition: attachment; filename="shell.php"
                
                UPLOAD-CONTROL
                --inner-boundary--
                --0000--
            ),
        ),
    ),
},

# multipart/related file part archive.mht with a nested shell.php
{
    type => "misc",
    comment => "multipart parser: multipart/related file part archive.mht with a nested shell.php (15/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\): name "upload"/, 1 ],
        error => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\).*failed strict validation: .*IP 1, IH 0, FL 0/s, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"; filename=\"archive.mht\"\r\n" .
            "Content-Type: multipart/related; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: form-data; name=\"file\"; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# multipart/alternative file part
{
    type => "misc",
    comment => "multipart parser: multipart/alternative file part (16/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\): name "upload"/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"; filename=\"outer.txt\"\r\n" .
            "Content-Type: multipart/alternative; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# multipart/related part with only filename*
{
    type => "misc",
    comment => "multipart parser: multipart/related part with only filename* (17/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\): name "upload"/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"; filename*=UTF-8''page.mht\r\n" .
            "Content-Type: multipart/related; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# multipart/mixed part with only filename*
{
    type => "misc",
    comment => "multipart parser: multipart/mixed part with only filename* (18/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\): name "upload"/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"; filename*=UTF-8''outer.txt\r\n" .
            "Content-Type: multipart/mixed; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# multipart/related part with an empty filename
{
    type => "misc",
    comment => "multipart parser: multipart/related part with an empty filename (19/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\): name "upload"/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"; filename=\"\"\r\n" .
            "Content-Type: multipart/related; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# no-break space (U+00A0) before the media type of a field part
{
    type => "misc",
    comment => "multipart parser: no-break space (U+00A0) before the media type of a field part (20/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\): name "upload"/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"\r\n" .
            "Content-Type: \xc2\xa0multipart/mixed; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# no-break space (U+00A0) before the media type of a file part
{
    type => "misc",
    comment => "multipart parser: no-break space (U+00A0) before the media type of a file part (21/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\): name "upload"/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"; filename=\"outer.txt\"\r\n" .
            "Content-Type: \xc2\xa0multipart/related; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# ideographic space (U+3000) before the media type of a field part
{
    type => "misc",
    comment => "multipart parser: ideographic space (U+3000) before the media type of a field part (22/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\): name "upload"/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"\r\n" .
            "Content-Type: \xe3\x80\x80multipart/mixed; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# ideographic space (U+3000) before the media type of a file part
{
    type => "misc",
    comment => "multipart parser: ideographic space (U+3000) before the media type of a file part (23/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\): name "upload"/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"; filename=\"outer.txt\"\r\n" .
            "Content-Type: \xe3\x80\x80multipart/related; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# ASCII and Unicode white space mixed before the media type
{
    type => "misc",
    comment => "multipart parser: ASCII and Unicode white space mixed before the media type (24/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\): name "upload"/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"\r\n" .
            "Content-Type: \x0b\xe2\x80\x83\x0c\xc2\xa0 \xe3\x80\x80multipart/mixed; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# next line (U+0085) before the media type
{
    type => "misc",
    comment => "multipart parser: next line (U+0085) before the media type (25/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\): name "upload"/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"\r\n" .
            "Content-Type: \xc2\x85multipart/mixed; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# non-ASCII letter (U+00E9) before the media type
{
    type => "misc",
    comment => "multipart parser: non-ASCII letter (U+00E9) before the media type (26/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\): name "upload"/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"\r\n" .
            "Content-Type: \xc3\xa9multipart/mixed; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# lone byte 0xA0 before the media type
{
    type => "misc",
    comment => "multipart parser: lone byte 0xA0 before the media type (27/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\): name "upload"/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"\r\n" .
            "Content-Type: \xa0multipart/mixed; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# lone byte 0x85 before the media type
{
    type => "misc",
    comment => "multipart parser: lone byte 0x85 before the media type (28/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\): name "upload"/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"\r\n" .
            "Content-Type: \x85multipart/mixed; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# bare multipart media type with parameters
{
    type => "misc",
    comment => "multipart parser: bare multipart media type with parameters (29/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\): name "upload"/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"\r\n" .
            "Content-Type: multipart; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# bare multipart media type without parameters
{
    type => "misc",
    comment => "multipart parser: bare multipart media type without parameters (30/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\): name "upload"/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"\r\n" .
            "Content-Type: multipart\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# bare MultiPart media type followed by a no-break space
{
    type => "misc",
    comment => "multipart parser: bare MultiPart media type followed by a no-break space (31/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\): name "upload"/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"\r\n" .
            "Content-Type: MultiPart\xc2\xa0; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# bare multipart media type followed by a tab
{
    type => "misc",
    comment => "multipart parser: bare multipart media type followed by a tab (32/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        debug => [ qr/Multipart: Invalid part \(nested multipart body is not inspected\): name "upload"/, 1 ],
    },
    match_response => {
        status => qr/^400$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"; filename=\"outer.txt\"\r\n" .
            "Content-Type: multipart\t; boundary=inner-boundary\r\n" .
            "\r\n" .
            "--inner-boundary\r\n" .
            "Content-Disposition: attachment; filename=\"shell.php\"\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--inner-boundary--\r\n" .
            "--0000--\r\n",
    ),
},

# control: multipartx/mixed is not a multipart media type
{
    type => "misc",
    comment => "multipart parser: control: multipartx/mixed is not a multipart media type (33/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        -debug => [ qr/nested multipart/, 1 ],
        -error => [ qr/failed strict validation/, 1 ],
    },
    match_response => {
        status => qr/^200$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"\r\n" .
            "Content-Type: multipartx/mixed; boundary=inner-boundary\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--0000--\r\n",
    ),
},

# control: multipartfoo is not a multipart media type
{
    type => "misc",
    comment => "multipart parser: control: multipartfoo is not a multipart media type (34/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        -debug => [ qr/nested multipart/, 1 ],
        -error => [ qr/failed strict validation/, 1 ],
    },
    match_response => {
        status => qr/^200$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"\r\n" .
            "Content-Type: multipartfoo\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--0000--\r\n",
    ),
},

# control: multipart-x is not a multipart media type
{
    type => "misc",
    comment => "multipart parser: control: multipart-x is not a multipart media type (35/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        -debug => [ qr/nested multipart/, 1 ],
        -error => [ qr/failed strict validation/, 1 ],
    },
    match_response => {
        status => qr/^200$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"; filename=\"data.bin\"\r\n" .
            "Content-Type: multipart-x\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--0000--\r\n",
    ),
},

# control: non-ASCII bytes before text/plain
{
    type => "misc",
    comment => "multipart parser: control: non-ASCII bytes before text/plain (36/36)",
    conf => qq(
        SecRuleEngine On
        SecDebugLog $ENV{DEBUG_LOG}
        SecDebugLogLevel 9
        SecRequestBodyAccess On
        SecRule MULTIPART_STRICT_ERROR "!\@eq 0" "id:200003,phase:2,t:none,log,deny,status:400,msg:'Multipart request body failed strict validation: RE %{REQBODY_ERROR}, BQ %{MULTIPART_BOUNDARY_QUOTED}, BW %{MULTIPART_BOUNDARY_WHITESPACE}, DB %{MULTIPART_DATA_BEFORE}, DA %{MULTIPART_DATA_AFTER}, DH %{MULTIPART_DUPLICATE_PART_HEADER}, HF %{MULTIPART_HEADER_FOLDING}, LF %{MULTIPART_LF_LINE}, SM %{MULTIPART_MISSING_SEMICOLON}, IQ %{MULTIPART_INVALID_QUOTING}, IP %{MULTIPART_INVALID_PART}, IH %{MULTIPART_INVALID_HEADER_FOLDING}, FL %{MULTIPART_FILE_LIMIT_EXCEEDED}'"
    ),
    match_log => {
        -debug => [ qr/nested multipart/, 1 ],
        -error => [ qr/failed strict validation/, 1 ],
    },
    match_response => {
        status => qr/^200$/,
    },
    request => new HTTP::Request(
        POST => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt",
        [
            "Content-Type" => q(multipart/form-data; boundary=0000),
        ],
            "--0000\r\n" .
            "Content-Disposition: form-data; name=\"upload\"; filename=\"notes.txt\"\r\n" .
            "Content-Type: \xc2\xa0text/plain\r\n" .
            "\r\n" .
            "UPLOAD-CONTROL\r\n" .
            "--0000--\r\n",
    ),
},
