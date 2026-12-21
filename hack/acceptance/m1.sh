#!/bin/sh
# M1 gate (host/pod-safe static witness contract verification using core Perl JSON::PP):
# checks graphula.witness/v1 schema, 8 rule dispatch arms, per-line stdout.flush inside runLoop,
# lakefile CraneQWitnessTests and craneq-witness targets, positive bounded maxHeartbeats section
# (with zero unbounded overrides), and RFC 8259 validity of positive JSON object literals in
# CraneQWitnessTests.lean.
set -eu

cd "$(dirname "$0")/../.."

perl -Mstrict -Mwarnings -MJSON::PP -e '
sub slurp {
    my ($p) = @_;
    open my $fh, "<", $p or die "cannot read $p: $!\n";
    local $/;
    my $s = <$fh>;
    close $fh;
    return $s;
}

# Strip Lean line comments (-- ...) and nested block comments (/- ... -/) while lexing
# string literals ("..."), interpolated strings (s!"...{...}..."), and Lean char literals.
# When $mask is true, literal contents are masked while preserving exact line breaks.
sub lex_lean {
    my ($src, $mask) = @_;
    my $out = "";
    my $len = length($src);
    my $i = 0;
    my $depth = 0;
    my $in_str = 0; # 0 = code, 1 = plain string, 2 = interpolated string
    my @interp_braces;
    while ($i < $len) {
        my $c = substr($src, $i, 1);
        my $two = ($i + 1 < $len) ? substr($src, $i, 2) : "";
        if ($depth > 0) {
            if ($two eq "/-") { $depth++; $i += 2; next; }
            if ($two eq "-/") { $depth--; $i += 2; next; }
            $out .= "\n" if $c eq "\n";
            $i++;
            next;
        }
        if ($in_str) {
            if ($c eq "\\" && $i + 1 < $len) {
                my $nextc = substr($src, $i + 1, 1);
                if ($mask) { $out .= "\n" if $nextc eq "\n"; }
                else { $out .= substr($src, $i, 2); }
                $i += 2;
                next;
            }
            if ($in_str == 2 && $c eq "{") {
                push @interp_braces, 0;
                $in_str = 0;
                $out .= "{";
                $i++;
                next;
            }
            if ($c eq "\"") {
                $in_str = 0;
                $out .= "\"";
                $i++;
                next;
            }
            if ($mask) { $out .= "\n" if $c eq "\n"; }
            else { $out .= $c; }
            $i++;
            next;
        }
        if (@interp_braces) {
            if ($c eq "{") {
                $interp_braces[-1]++;
                $out .= "{";
                $i++;
                next;
            }
            if ($c eq "}") {
                if ($interp_braces[-1] > 0) {
                    $interp_braces[-1]--;
                } else {
                    pop @interp_braces;
                    $in_str = 2;
                }
                $out .= "}";
                $i++;
                next;
            }
        }
        if ($two eq "--") {
            while ($i < $len && substr($src, $i, 1) ne "\n") { $i++; }
            next;
        }
        if ($two eq "/-") { $depth = 1; $i += 2; next; }
        if (($two eq "s!" || $two eq "f!" || $two eq "m!") && $i + 2 < $len && substr($src, $i + 2, 1) eq "\"") {
            my $prev = ($i > 0) ? substr($src, $i - 1, 1) : "";
            if ($prev !~ /[A-Za-z0-9_?!\x27]/) {
                $in_str = 2;
                $out .= substr($src, $i, 3);
                $i += 3;
                next;
            }
        }
        if ($c eq "\"") {
            $in_str = 1;
            $out .= "\"";
            $i++;
            next;
        }
        if ($c eq "\x27") {
            my $prev = ($i > 0) ? substr($src, $i - 1, 1) : "";
            if ($prev !~ /[A-Za-z0-9_?!\x27]/) {
                my $rest = substr($src, $i);
                if ($rest =~ /\A(\x27(?:\\(?:[\\\x27"ntr]|x[0-9A-Fa-f]{2}|u[0-9A-Fa-f]{4})|[^\x27\\\r\n])\x27)/) {
                    $out .= $mask ? "\x27\x27" : $1;
                    $i += length($1);
                    next;
                }
            }
        }
        $out .= $c;
        $i++;
    }
    return $out;
}

sub strip_toml_comments {
    my ($src) = @_;
    my $out = "";
    my $len = length($src);
    my $i = 0;
    my $in_dq = 0;
    my $in_sq = 0;
    while ($i < $len) {
        my $c = substr($src, $i, 1);
        if ($in_dq) {
            if ($c eq "\\" && $i + 1 < $len) {
                $out .= substr($src, $i, 2);
                $i += 2;
                next;
            }
            $in_dq = 0 if $c eq "\"";
            $out .= $c;
            $i++;
            next;
        }
        if ($in_sq) {
            $in_sq = 0 if $c eq "\x27";
            $out .= $c;
            $i++;
            next;
        }
        if ($c eq "#") {
            while ($i < $len && substr($src, $i, 1) ne "\n") { $i++; }
            next;
        }
        $in_dq = 1 if $c eq "\"";
        $in_sq = 1 if $c eq "\x27";
        $out .= $c;
        $i++;
    }
    return $out;
}

my $witness_raw = slurp("CraneQ/Witness.lean");
my $witness = lex_lean($witness_raw, 0);
my $witness_masked = lex_lean($witness_raw, 1);
die "missing witnessSchemaV1 definition\n"
    unless $witness =~ /\bdef\s+witnessSchemaV1\s*:\s*String\s*:=\s*"graphula\.witness\/v1"/;

my @rules = qw(
    us.irc.section7703.evaluate2024
    us.irc.section63.basic2024
    us.irc.section63.standard2024
    us.irc.section1001.realized2024
    us.irc.property_basis.realized2024
    us.irc.property_basis.adjusted_gain2024
    us.irc.property_basis.adjusted_loss2024
    us.forms.form8949.column_h2024
);
for my $r (@rules) {
    my $qr = quotemeta($r);
    die "missing canonical rule dispatch arm: $r\n"
        unless $witness =~ /\|\s*"$qr"\s*=>/;
}

my $cli_masked = lex_lean(slurp("CraneQWitness.lean"), 1);
die "missing runLoop per-line stdout.putStrLn out followed by stdout.flush in CraneQWitness.lean\n"
    unless $cli_masked =~ /\bdef\s+runLoop\b.*?stdout\.putStrLn\s+out\s*\n\s*stdout\.flush\b/s;
my $flushes = () = ($cli_masked =~ /\bstdout\.flush\b/g);
die "expected >= 3 live stdout.flush calls in CraneQWitness.lean, got $flushes\n"
    unless $flushes >= 3;

my $lake = strip_toml_comments(slurp("lakefile.toml"));
my ($default_targets) = ($lake =~ /^defaultTargets\s*=\s*\[([^\]]*)\]/ms)
    or die "missing defaultTargets in lakefile.toml\n";
for my $t (qq{"CraneQWitnessTests"}, qq{"craneq-witness"}) {
    die "missing $t in lakefile.toml defaultTargets\n"
        unless index($default_targets, $t) >= 0;
}
my @sections = split /^(?=\[)/m, $lake;
my $has_witness_tests_lib = grep {
    /\A\[\[lean_lib\]\]\s*$/m && /^\s*name\s*=\s*"CraneQWitnessTests"\s*$/m
} @sections;
die "missing [[lean_lib]] CraneQWitnessTests target in lakefile.toml\n"
    unless $has_witness_tests_lib;
my $has_witness_exe = grep {
    /\A\[\[lean_exe\]\]\s*$/m
        && /^\s*name\s*=\s*"craneq-witness"\s*$/m
        && /^\s*root\s*=\s*"CraneQWitness"\s*$/m
} @sections;
die "missing [[lean_exe]] craneq-witness target in lakefile.toml\n"
    unless $has_witness_exe;

my $core_tests_masked = lex_lean(slurp("CraneQTests.lean"), 1);
my $witness_tests_raw = slurp("CraneQWitnessTests.lean");
my $witness_tests = lex_lean($witness_tests_raw, 0);
my $witness_tests_masked = lex_lean($witness_tests_raw, 1);
for my $pair (
    ["CraneQ/Witness.lean", $witness_masked],
    ["CraneQWitness.lean", $cli_masked],
    ["CraneQTests.lean", $core_tests_masked],
    ["CraneQWitnessTests.lean", $witness_tests_masked],
) {
    my ($fname, $src) = @$pair;
    while ($src =~ /\bset_option\s+maxHeartbeats\s+(\S+)/g) {
        my $val = $1;
        die "unbounded or non-positive set_option maxHeartbeats $val is forbidden in $fname\n"
            unless $val =~ /\A[1-9][0-9]*\z/;
    }
}
my @hb_opts = ($witness_tests_masked =~ /\bset_option\s+maxHeartbeats\s+(\S+)/g);
die "missing positive bounded maxHeartbeats section in CraneQWitnessTests.lean (0 is unbounded)\n"
    unless @hb_opts >= 1;
my $scoped_tests = $witness_tests_masked;
$scoped_tests =~ s/^\s*section\b[^\n]*\n.*?\n\s*end\s*$//gms;
die "unscoped file-global set_option maxHeartbeats is forbidden in CraneQWitnessTests.lean\n"
    if $scoped_tests =~ /\bset_option\s+maxHeartbeats\b/;
die "missing closed section around set_option maxHeartbeats in CraneQWitnessTests.lean\n"
    unless $witness_tests_masked =~ /^\s*section\b[^\n]*\n(?:\s*\n)*\s*set_option\s+maxHeartbeats\s+([1-9][0-9]*)\s*\n.*?\n\s*end\s*$/ms;

my $json = JSON::PP->new->utf8(0);
my @blocks = ($witness_tests =~ /\bexample\s*:.*?=\s*rfl\b/gs);
my $checked_lits = 0;
for my $blk (@blocks) {
    # Allow intentionally malformed JSON inside negative parser tests asserting .error.
    next if $blk =~ /=\s*\.error\b/;
    while ($blk =~ /"(\s*\{(?:[^"\\]|\\.)*)"/g) {
        my $raw = $1;
        $checked_lits++;
        my $decoded = eval { $json->allow_nonref->decode(qq{"$raw"}) };
        die "positive JSON literal #$checked_lits failed unescape: $@\n" if $@;
        my $obj = eval { $json->allow_nonref(0)->decode($decoded) };
        die "positive JSON literal #$checked_lits is not valid RFC 8259 JSON: $@ ($decoded)\n" if $@;
        die "positive JSON literal #$checked_lits missing schema key\n"
            unless ref($obj) eq "HASH" && exists $obj->{schema};
    }
}
die "expected >= 3 positive JSON witness literals in CraneQWitnessTests.lean, got $checked_lits\n"
    unless $checked_lits >= 3;

printf "[m1] static witness contract verified (%d dispatch arms, live flush, bounded maxHeartbeats, %d positive JSON literals)\n",
    scalar(@rules), $checked_lits;
'

echo "M1 static: pass (pod compile pending M2)"
