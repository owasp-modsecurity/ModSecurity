### Multipart parser: nested multipart parts (GHSA-f2wv-xwh6-49f2)

# nested multipart/mixed part is a strict error
{
    type => "misc",
    comment => "multipart parser: nested multipart/mixed part is a strict error (1/14)",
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
    comment => "multipart parser: nested part, media type in upper case after extra whitespace (2/14)",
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
        normalize_raw_request_data(
            q(
                --0000
                Content-Disposition: form-data; name="upload"
                Content-Type:   MULTIPART/Alternative; boundary=inner-boundary
                
                --inner-boundary
                Content-Disposition: attachment; filename="shell.php"
                
                UPLOAD-CONTROL
                --inner-boundary--
                --0000--
            ),
        ),
    ),
},

# nested part inside a file part (outer filename present)
{
    type => "misc",
    comment => "multipart parser: nested part inside a file part (outer filename present) (3/14)",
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
    comment => "multipart parser: control: ordinary file part with a data line starting with -- (4/14)",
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
    comment => "multipart parser: control: media type that only contains the word multipart (5/14)",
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
    comment => "multipart parser: vertical tab before the media type (6/14)",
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
    comment => "multipart parser: lone CR before the media type (7/14)",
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
    comment => "multipart parser: lower-case header name (8/14)",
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
    comment => "multipart parser: folded header value (9/14)",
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
    comment => "multipart parser: control: empty Content-Type value (10/14)",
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
    comment => "multipart parser: two nested parts write one error-log line (11/14)",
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

# control: saved web page (multipart/related) uploaded as a file
{
    type => "misc",
    comment => "multipart parser: control: saved web page (multipart/related) uploaded as a file (12/14)",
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
    comment => "multipart parser: multipart/related part without a filename (13/14)",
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
    comment => "multipart parser: nested Multipart/Mixed part with a filename, mixed case (14/14)",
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
