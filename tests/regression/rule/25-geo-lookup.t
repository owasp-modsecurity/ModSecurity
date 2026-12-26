{
    type => "rule",
    comment => "Geo lookup rejects hostnames and accepts numeric IPv4 addresses",
    conf => sub {
        require File::Temp;
        my ($db, $path) = File::Temp::tempfile(UNLINK => 1);
        binmode $db;
        # One trie node maps both branches to country code US, followed by
        # the legacy country database footer.
        print {$db} pack("C*", 225, 255, 255, 225, 255, 255, 255, 255, 255, 1)
            or die "Cannot write GeoIP test database: $!";
        close $db or die "Cannot close GeoIP test database: $!";
        return qq(
            SecRuleEngine On
            SecDebugLog $ENV{DEBUG_LOG}
            SecDebugLogLevel 4
            SecGeoLookupDb "$path"
            SecRule ARGS:host "\@geoLookup" "id:500101,phase:2,deny,status:418,t:none"
            SecRule ARGS:ip "\@geoLookup" "id:500102,phase:2,deny,status:403,t:none"
        );
    },
    match_log => {
        debug => [ qr/Geo lookup requires a numeric IPv4 address\./, 1 ],
    },
    match_response => {
        status => qr/^403$/,
    },
    request => new HTTP::Request(
        GET => "http://$ENV{SERVER_NAME}:$ENV{SERVER_PORT}/test.txt?host=localhost&ip=192.0.2.1",
    ),
},
