#!/bin/sh
# M0 gate (host/pod-safe, core Perl only — zero Python or host Lean):
# runs toolchain/check-coverage.pl and verifies hosted-CI hygiene, toolchain pins, charter,
# lakefile, strict CraneQ/Init-only imports, and absence of sorry/axiom/unsafe escapes.
set -eu

cd "$(dirname "$0")/../.."

for forbidden in .github/workflows .github/actions .gitlab-ci.yml .circleci .travis.yml azure-pipelines.yml Jenkinsfile .buildkite; do
  if [ -e "$forbidden" ] || [ -L "$forbidden" ]; then
    echo "FAIL: forbidden hosted CI path exists: $forbidden (AGENTS.md)" >&2
    exit 1
  fi
done

perl toolchain/check-coverage.pl

perl -Mstrict -Mwarnings -MFile::Find -e '
sub slurp {
    my ($p) = @_;
    open my $fh, "<", $p or die "cannot read $p: $!\n";
    local $/;
    my $s = <$fh>;
    close $fh;
    return $s;
}

# Single-pass Lean lexer: strip -- and nested /- ... -/ comments, and mask string/char
# literal contents (while keeping code inside s!"..." / f!"..." / m!"..." interpolation
# holes visible) with exact newline preservation so line numbers never drift.
sub strip_and_mask_lean {
    my ($src) = @_;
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
                $out .= "\n" if $nextc eq "\n";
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
            $out .= "\n" if $c eq "\n";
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
                    $out .= "\x27\x27";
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

die "missing CHARTER.md\n" unless -f "CHARTER.md";
my $tc = slurp("lean-toolchain");
$tc =~ s/^\s+|\s+$//g;
die "unexpected lean-toolchain: $tc\n" unless $tc eq "leanprover/lean4:v4.35.0";

my @locks = grep { /\S/ } split /\r?\n/, slurp("toolchain/sources.lock");
die "expected 5 locked toolchain archives, got " . scalar(@locks) . "\n" unless @locks == 5;
for my $ln (@locks) {
    my @p = split /\s+/, $ln;
    die "malformed sources.lock row: $ln\n" unless @p == 3 && $p[1] =~ /\A[0-9a-f]{64}\z/;
}

my $lake = strip_toml_comments(slurp("lakefile.toml"));
die "forbidden external [[require]] dependency in lakefile.toml\n"
    if $lake =~ /^\s*\[\[?require\]?\]/m;
my ($default_targets) = ($lake =~ /^defaultTargets\s*=\s*\[([^\]]*)\]/ms)
    or die "missing defaultTargets in lakefile.toml\n";
my @sections = split /^(?=\[)/m, $lake;
for my $t ("CraneQ", "CraneQTests") {
    die "missing \"$t\" in lakefile.toml defaultTargets\n"
        unless index($default_targets, qq{"$t"}) >= 0;
    my $has_lib = grep {
        /\A\[\[lean_lib\]\]\s*$/m && /^\s*name\s*=\s*"\Q$t\E"\s*$/m
    } @sections;
    die "missing [[lean_lib]] $t target in lakefile.toml\n"
        unless $has_lib;
}

my @lean_files;
find({
    wanted => sub {
        if ($File::Find::name =~ m{(?:\A|/)\.(?:git|lake|native-build\.[^/]+)(?:/|\z)}) {
            $File::Find::prune = 1;
            return;
        }
        push @lean_files, $File::Find::name if /\.lean\z/;
    },
    no_chdir => 1,
}, ".");
@lean_files = sort @lean_files;
die "expected >= 8 Lean files, got " . scalar(@lean_files) . "\n" unless @lean_files >= 8;

for my $lf (@lean_files) {
    my $masked = strip_and_mask_lean(slurp($lf));
    my $lineno = 0;
    for my $line (split /\r?\n/, $masked) {
        $lineno++;
        if ($line =~ /\bimport\b/) {
            if ($line =~ /^\s*(?:(?:module|prelude|public|private|meta)\s+)*import\s+(?:all\s+)?([A-Za-z0-9_.]+)\s*$/) {
                my $mod = $1;
                if ($mod =~ /\AInit(?:\.|\z)/) {
                    next;
                }
                if ($mod =~ /\ACraneQ(?:\.[A-Za-z0-9_]+)*\z/) {
                    my $rel = $mod;
                    $rel =~ s{\.}{/}g;
                    $rel .= ".lean";
                    die "$lf:$lineno imports missing module $mod ($rel)\n" unless -f $rel;
                } else {
                    die "$lf:$lineno imports forbidden external module $mod (zero external Lean deps)\n";
                }
            } else {
                die "$lf:$lineno malformed or unsupported import statement: $line\n";
            }
        }
        if ($line =~ /\b(sorry|sorryAx|axiom|native_decide|ofReduceBool|ofReduceNat|trustCompiler|unsafe|admit|implemented_by|extern)\b/) {
            die "$lf:$lineno contains forbidden formal escape token: $1\n";
        }
    }
}

printf "[m0] structure verified (%d Lean files, 5 locked archives, CraneQ/Init imports only, zero sorry/axiom)\n", scalar(@lean_files);
'

echo "M0: met"
