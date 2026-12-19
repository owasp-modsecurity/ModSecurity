#!/usr/bin/env perl
#
# Evaluates a tests/regression/<type>/*.t file the same way
# run-regression-tests.pl does (same %ENV setup, same "@C = ( ... )" eval
# trick) and dumps the resulting list of test hashes as JSON on stdout.
#
# This is a one-time/dev-time migration tool: it lets Perl itself evaluate
# the file (resolving $ENV{...} interpolation, qr// objects, HTTP::Request
# objects, and conf=>sub{} coderefs exactly the way the real Perl harness
# does) instead of a hand-rolled Python parser re-implementing Perl syntax.
#
# Usage: perl dump_regression_fixtures.pl path/to/file.t

use strict;
use warnings;
use JSON::PP;
use MIME::Base64 qw(encode_base64);
use File::Basename qw(basename dirname);
use File::Spec::Functions qw(rel2abs);
use HTTP::Request;
use File::Find qw(find);
use File::Temp qw(tempdir);
use re 'regexp_pattern';

my $SCRIPT_DIR = File::Spec->rel2abs(dirname(__FILE__));
my $REG_DIR = "$SCRIPT_DIR/regression";
my $SROOT_DIR = "$REG_DIR/server_root";
my $DATA_DIR = "$SROOT_DIR/data";
my $TEMP_DIR = "$SROOT_DIR/tmp";
my $UPLOAD_DIR = "$SROOT_DIR/upload";
my $CONF_DIR = "$SROOT_DIR/conf";
my $FILES_DIR = "$SROOT_DIR/logs";
# run-regression-tests.pl (generated from run-regression-tests.pl.in by
# ./configure) already has $HTTPD/$MODULES_DIR resolved for this platform.
# This script is a plain .pl (not autoconf-substituted), so it reads those
# two values out of the generated file rather than duplicating configure
# logic.
my ($HTTPD, $MODULES_DIR);
my $runner = "$SCRIPT_DIR/run-regression-tests.pl";
if (-e $runner) {
    open(my $rfh, "<", $runner) or die "Failed to open $runner: $!\n";
    local $/;
    my $content = <$rfh>;
    close $rfh;
    ($HTTPD) = $content =~ /^\s*my\s+\$HTTPD\s*=\s*q\(([^)]*)\)/m;
    ($MODULES_DIR) = $content =~ /^\s*my\s+\$MODULES_DIR\s*=\s*q\(([^)]*)\)/m;
}
$HTTPD ||= "/usr/local/apache2/bin/httpd";
$MODULES_DIR ||= "/usr/local/apache2/modules";

my $httpd_root = `$HTTPD -V 2>/dev/null`;
(my $server_root = $httpd_root) =~ s/.*-D HTTPD_ROOT="([^"]*)".*/$1/sm;

# Same %ENV keys as run-regression-tests.pl, so conf/request strings that
# interpolate $ENV{...} evaluate identically here and at real test-run time.
# These are real, absolute, this-machine paths - needed as-is so that
# conf=>sub{} coderefs (e.g. config/00-load-modsec.t opens a real file via
# $ENV{DIST_ROOT}) work correctly during eval. Every one of them gets
# replaced by a portable placeholder token in the final JSON output (see
# %PLACEHOLDER_FOR below) so the checked-in fixtures don't hard-code this
# machine's paths - the Python harness substitutes its own local paths back
# in before starting Apache.
%ENV = (
    %ENV,
    SERVER_ROOT => $server_root,
    SERVER_PORT => 8088,
    SERVER_NAME => "localhost",
    TEST_SERVER_ROOT => $SROOT_DIR,
    DATA_DIR => $DATA_DIR,
    TEMP_DIR => $TEMP_DIR,
    UPLOAD_DIR => $UPLOAD_DIR,
    CONF_DIR => $CONF_DIR,
    MODULES_DIR => $MODULES_DIR,
    LOGS_DIR => $FILES_DIR,
    SCRIPT_DIR => $SCRIPT_DIR,
    REGRESSION_DIR => $REG_DIR,
    DIST_ROOT => File::Spec->rel2abs(dirname("$SCRIPT_DIR/../..")),
    AUDIT_LOG => "$FILES_DIR/modsec_audit.log",
    DEBUG_LOG => "$FILES_DIR/modsec_debug.log",
    ERROR_LOG => "$FILES_DIR/error.log",
    HTTPD_CONF => "$CONF_DIR/httpd.conf",
    HTDOCS => "$SROOT_DIR/htdocs",
    USER_AGENT => "ModSecurity Regression Tests/1.2.3",
    RUNASUSER => $ENV{USER} || $ENV{LOGNAME} || $ENV{USERNAME} || 'unknown',
);

my $PLATFORM = "apache";

# Same helper the .t files themselves call (e.g. inside conf=>sub{}); a
# faithful stand-in for run-regression-tests.pl's own copy.
sub normalize_raw_request_data {
    my $r = $_[0];
    $r =~ s/^[ \t]*\x0d?\x0a//s;
    my($indention) = ($r =~ m/^([ \t]*)/s);
    $r =~ s/^$indention//mg;
    $r =~ s/(\x0d?\x0a)[ \t]+$/$1/s;
    $r =~ s/^\x0a/\x0d\x0a/mg;
    $r =~ s/([^\x0d])\x0a/$1\x0d\x0a/mg;
    return $r;
}

# Minimal stand-in for run-regression-tests.pl's encode_chunked(), used by
# config/10-request-directives.t to build raw chunked-transfer-encoding
# request bodies. Kept here so `conf=>sub{}`/`request` strings that call it
# evaluate identically to the real harness.
sub encode_chunked {
    my ($data, $chunk_size) = @_;
    $chunk_size ||= length($data) || 1;
    my $out = "";
    while (length($data)) {
        my $chunk = substr($data, 0, $chunk_size, "");
        $out .= sprintf("%x\x0d\x0a%s\x0d\x0a", length($chunk), $chunk);
    }
    $out .= "0\x0d\x0a\x0d\x0a";
    return $out;
}

my $fn = shift or die "Usage: $0 <file.t>\n";

open(my $fh, "<", $fn) or die "Failed to open $fn: $!\n";
my @data = <$fh>;
close $fh;

# run-regression-tests.pl sets $HAVE_YAJL from configure, and .t files use it
# in a "skip" key. Evaluate the file once with and once without yajl, so a
# skip that depends on the build is recorded as such instead of baked in.
our $HAVE_YAJL;
sub eval_tests {
    local $HAVE_YAJL = shift;
    my @C;
    no strict;
    my $edata = '@C = (' . join("", @data) . ')';
    eval $edata;
    die "Failed to eval $fn: $@" if $@;
    return @C;
}
my @C = eval_tests(1);
my @C_without_yajl = eval_tests(0);
die "$fn: yajl decides which tests exist, the skip reasons cannot be matched up\n"
    unless @C == @C_without_yajl;

# conf coderefs that write a file the conf then names (an IP list, a CGI),
# and most prerun coderefs, which write the pages a test requests or reset a
# directory, only touch the directories below. Run such a coderef against
# empty scratch copies of them and record what it left there, so the Python
# harness can recreate it before the test. Returns the coderef's result
# (scratch paths in a string result put back as placeholders) and the
# recorded {dirs, files}; dies if the coderef died.
my @SETUP_DIRS = qw(HTDOCS TEMP_DIR DATA_DIR UPLOAD_DIR);
sub run_captured {
    my ($code) = @_;
    my $root = tempdir(CLEANUP => 1);
    my %dir = map { $_ => "$root/$_" } @SETUP_DIRS;
    mkdir $_ or die "mkdir $_: $!\n" for values %dir;
    local @ENV{@SETUP_DIRS} = @dir{@SETUP_DIRS};
    my $result = eval { $code->() };
    die $@ if $@;
    my (@dirs, @files);
    for my $key (@SETUP_DIRS) {
        find({ no_chdir => 1, wanted => sub {
            return if $_ eq $dir{$key};
            (my $path = $_) =~ s/^\Q$dir{$key}\E/##${key}##/;
            if (-d $_) {
                push @dirs, $path;
                return;
            }
            open(my $fh, "<:raw", $_) or die "Failed to read $_: $!\n";
            local $/;
            # only whether it is executable (a CGI), not this machine's umask
            push @files, [$path, encode_base64(scalar(<$fh>) // '', ''), -x $_ ? 0755 : 0644];
            close $fh;
        } }, $dir{$key});
    }
    if (defined $result and !ref $result) {
        $result =~ s/\Q$dir{$_}\E/##${_}##/g for @SETUP_DIRS;
    }
    return ($result, { dirs => [sort @dirs], files => [sort { $a->[0] cmp $b->[0] } @files] });
}

sub add_setup {
    my ($entry, $setup) = @_;
    return unless @{ $setup->{dirs} } or @{ $setup->{files} };
    my $all = $entry->{setup} ||= { dirs => [], files => [] };
    push @{ $all->{dirs} }, @{ $setup->{dirs} };
    push @{ $all->{files} }, @{ $setup->{files} };
}

sub resolve_platform {
    my ($val) = @_;
    return $val unless ref($val) eq 'HASH';
    # Distinguish a real platform-dispatch hash ({apache=>..., nginx=>...})
    # from an ordinary nested hash (e.g. a per-key match spec) by checking
    # for known platform names.
    for my $p ($PLATFORM, qw(apache nginx iis)) {
        return $val->{$p} if exists $val->{$p};
    }
    return $val;
}

# Turns a Regexp ref OR a plain scalar into a serialized pattern. The Perl
# harness's match_log()/match_response() do `$buf =~ m/$re/`, and Perl
# matches a plain string the same way it matches a qr// there - some .t
# files rely on that and just write a literal string instead of qr/.../.
sub serialize_pattern {
    my ($val) = @_;
    if (ref($val) eq 'Regexp') {
        my ($pattern, $flags) = regexp_pattern($val);
        return { __regex__ => 1, pattern => $pattern, flags => $flags };
    }
    elsif (ref($val) eq 'CODE') {
        return { __unsupported_coderef__ => 1 };
    }
    else {
        return { __regex__ => 1, pattern => $val, flags => '' };
    }
}

# One match_log/match_response/match_file value, after platform-dispatch
# resolution: either a bare pattern (match_response), or [pattern, timeout,
# graph?] (match_log/match_file) where only the first element is a pattern.
sub serialize_match_entry {
    my ($val) = @_;
    if (ref($val) eq 'ARRAY') {
        my @out = @$val;
        $out[0] = serialize_pattern(resolve_platform($out[0]));
        return \@out;
    }
    else {
        return serialize_pattern($val);
    }
}

sub serialize_match_spec {
    my ($spec) = @_;
    return undef unless defined $spec;
    my %out;
    for my $key (keys %$spec) {
        $out{$key} = serialize_match_entry(resolve_platform($spec->{$key}));
    }
    return \%out;
}

sub serialize_request {
    my ($req) = @_;
    return undef unless defined $req;
    if (ref($req) eq 'CODE') {
        $req = eval { &$req };
        die "request coderef failed: $@" if $@;
    }
    if (ref($req) eq 'HTTP::Request') {
        my @headers;
        $req->headers->scan(sub { push @headers, [$_[0], $_[1]] });
        return {
            __type__ => 'http_request',
            method => $req->method,
            uri => $req->uri->as_string,
            headers => \@headers,
            content => encode_base64($req->content // '', ''),
        };
    }
    elsif (ref($req) eq '') {
        # Raw request text (do_raw_request in run-regression-tests.pl),
        # e.g. deliberately malformed or chunked-encoded requests.
        return { __type__ => 'raw', data => encode_base64($req, '') };
    }
    else {
        die "Unsupported request value of type " . ref($req);
    }
}

my @out;
for my $i (0 .. $#C) {
    my %h = %{ $C[$i] || {} };
    my %entry;

    $entry{type} = $h{type} if exists $h{type};
    $entry{comment} = $h{comment} if exists $h{comment};

    # "skip" holds the reason, or a false value to run the test.
    if ($h{skip}) {
        $entry{skip} = $h{skip};
    }
    elsif (my $reason = ($C_without_yajl[$i] || {})->{skip}) {
        $entry{skip_without_yajl} = $reason;
    }

    if (exists $h{conf}) {
        my $conf = $h{conf};
        if (ref($conf) eq 'CODE') {
            my $setup;
            ($conf, $setup) = eval { run_captured($conf) };
            die "conf coderef failed in $fn: $@" if $@;
            add_setup(\%entry, $setup);
        }
        $entry{conf} = $conf;
    }

    if (exists $h{request}) {
        $entry{request} = serialize_request($h{request});
    }

    for my $key (qw(match_log match_response match_file)) {
        next unless exists $h{$key};
        $entry{$key} = serialize_match_spec($h{$key});
    }

    # A prerun returns 0 on success; one that fails here (e.g. it needs the
    # running server) stays unsupported.
    if (ref($h{prerun}) eq 'CODE') {
        my ($rc, $setup) = eval { run_captured($h{prerun}) };
        if (!$@ and !$rc) {
            add_setup(\%entry, $setup);
            delete $h{prerun};
        }
    }

    for my $key (qw(test prerun)) {
        next unless exists $h{$key} and ref($h{$key}) eq 'CODE';
        $entry{unsupported} = $key;
        print STDERR "WARNING: $fn: dropping unsupported '$key' coderef "
            . "(comment: " . ($h{comment} // '?') . ") - needs manual follow-up\n";
    }

    push @out, \%entry;
}

my $json = JSON::PP->new->canonical->utf8->encode(\@out);

# Swap this machine's real absolute paths for portable placeholder tokens
# (regression_fixtures.py substitutes its own local paths back in before
# starting Apache). Longest values first, so a shorter path that's a prefix
# of a longer one (e.g. SCRIPT_DIR is a prefix of DEBUG_LOG) doesn't get
# substituted first and break the longer match.
my @path_keys = qw(
    DEBUG_LOG AUDIT_LOG ERROR_LOG HTTPD_CONF
    DATA_DIR TEMP_DIR UPLOAD_DIR CONF_DIR LOGS_DIR HTDOCS
    TEST_SERVER_ROOT REGRESSION_DIR SCRIPT_DIR DIST_ROOT
    SERVER_ROOT MODULES_DIR RUNASUSER
);
for my $key (sort { length($ENV{$b}) <=> length($ENV{$a}) } @path_keys) {
    my $value = $ENV{$key};
    next unless defined $value and length $value;
    # Plain printable text, not a control character: JSON forbids raw control
    # bytes inside string literals, and this way the substitution can operate
    # on the already-serialized JSON text without worrying about escaping.
    my $placeholder = "##${key}##";
    $json =~ s/\Q$value\E/$placeholder/g;
}

print $json;
