#!/bin/sh
# CraneQ engine local / container-pod proof gate (core Perl only — zero Python or host Lean).
# Runs static structural, coverage, ledger, DCO, and guard self-test checks without installing
# Lean (AGENTS.md); executes native Darwin arm64 Lean compilation only when CRANEQ_POD_GATE=1.
set -eu

cd "$(dirname "$0")/.."

echo "==> [ci] 1. workflow hygiene (no hosted CI workflows or runners)"
for forbidden in .github/workflows .github/actions .gitlab-ci.yml .circleci .travis.yml azure-pipelines.yml Jenkinsfile .buildkite; do
  if [ -e "$forbidden" ] || [ -L "$forbidden" ]; then
    echo "FAIL: forbidden hosted CI path exists: $forbidden (AGENTS.md)" >&2
    exit 1
  fi
done

echo "==> [ci] 2. shell and Perl syntax checks"
for script in toolchain/native-check.sh toolchain/check-source-refs.sh hack/ci.sh hack/acceptance/*.sh; do
  sh -n "$script"
done
perl -c toolchain/check-coverage.pl
perl -c toolchain/check-source-refs.pl
if [ -f hack/test-gates.pl ]; then
  perl -c hack/test-gates.pl
fi

echo "==> [ci] 3. phases ledger consistency and acceptance manifest dispatch"
perl -Mstrict -Mwarnings -MJSON::PP -MIPC::Open3 -MSymbol=gensym -e '
sub slurp {
    my ($p) = @_;
    open my $fh, "<", $p or die "cannot read $p: $!\n";
    local $/;
    my $s = <$fh>;
    close $fh;
    return $s;
}

if (-f "docs/PHASES.md") {
    my $md = slurp("docs/PHASES.md");
    my ($yaml) = ($md =~ /```yaml\r?\n(.*?)\r?\n```/s)
        or die "FAIL: docs/PHASES.md missing ```yaml block\n";
    my ($cur) = ($yaml =~ /^current_phase:\s*(\S+)/m)
        or die "FAIL: docs/PHASES.md missing current_phase\n";
    my %status;
    my %deps;
    my $pid;
    for my $line (split /\r?\n/, $yaml) {
        if ($line =~ /^  - id:\s*(\S+)/) {
            $pid = $1;
        } elsif (defined $pid && $line =~ /^    status:\s*(\S+)/) {
            $status{$pid} = $1;
        } elsif (defined $pid && $line =~ /^    depends_on:\s*\[([^\]]*)\]/) {
            my @d = grep { length } map { s/^\s+|\s+$//gr } split /,/, $1;
            $deps{$pid} = \@d;
        }
    }
    die "FAIL: docs/PHASES.md current_phase $cur not found in phases\n" unless exists $status{$cur};
    for my $dep (@{ $deps{$cur} || [] }) {
        my $st = $status{$dep} // "missing";
        die "FAIL: docs/PHASES.md current_phase $cur depends on $dep which has status=$st (must be done)\n"
            unless $st eq "done";
    }
    print "  [ledger] docs/PHASES.md consistent (current_phase=$cur, dependencies done)\n";
}

sub exit_code {
    my ($status) = @_;
    return ($status & 127) ? (128 + ($status & 127)) : ($status >> 8);
}

my $doc = JSON::PP->new->decode(slurp("hack/acceptance/phases.json"));
my $pod_gate = ($ENV{CRANEQ_POD_GATE} // "0") eq "1";
my @gates = @{ $doc->{gates} || [] };
die "FAIL: hack/acceptance/phases.json defines no gates\n" unless @gates;
for my $entry (@gates) {
    my $phase    = $entry->{phase};
    my $gate     = $entry->{gate};
    die "FAIL: invalid acceptance gate path for $phase: $gate\n"
        unless defined $gate && $gate =~ m{\Ahack/acceptance/[A-Za-z0-9._-]+\.sh\z};
    die "FAIL: missing acceptance gate script for $phase: $gate\n"
        unless -f $gate;
    my $skeleton = $entry->{skeleton} ? 1 : 0;
    my $manual   = $entry->{manual}   ? 1 : 0;

    if ($skeleton && !$pod_gate) {
        local $ENV{CRANEQ_POD_GATE} = "0";
        my $err = gensym;
        my $pid = open3(my $in, my $out, $err, "sh", $gate);
        close $in;
        local $/;
        my $stdout = <$out> // "";
        my $stderr = <$err> // "";
        close $out;
        close $err;
        waitpid($pid, 0);
        my $rc = $?;
        my $combined = $stdout . $stderr;
        if ($rc == 0) {
            die "FAIL: skeleton gate $phase ($gate) unexpectedly passed\n";
        }
        if ($combined !~ /CRANEQ-SKELETON:/) {
            die "FAIL: skeleton gate $phase ($gate) failed without CRANEQ-SKELETON marker (exit " . exit_code($rc) . "): $combined\n";
        }
        my $kind = $manual ? "manual pod skeleton" : "skeleton";
        print "  [$phase] $kind stays red ($gate)\n";
        next;
    }
    if ($manual && !$pod_gate) {
        print "  [$phase] manual pod gate ($gate) -> pending pod (set CRANEQ_POD_GATE=1 to run)\n";
        next;
    }
    print "  [$phase] running $gate...\n";
    my $rc = system("sh", $gate);
    if ($rc != 0) {
        die "FAIL: gate $phase ($gate) exited " . exit_code($rc) . "\n";
    }
    print "  [$phase] PASS ($gate)\n";
}
'

echo "==> [ci] 4. DCO sign-off check on branch commits"
perl -Mstrict -Mwarnings -e '
sub git_ok {
    my (@args) = @_;
    open my $olderr, ">&", \*STDERR;
    open my $oldout, ">&", \*STDOUT;
    open STDOUT, ">", "/dev/null";
    open STDERR, ">", "/dev/null";
    my $rc = system("git", @args);
    open STDOUT, ">&", $oldout;
    open STDERR, ">&", $olderr;
    return $rc == 0;
}

my $base = $ENV{CRANEQ_DCO_BASE};
if (!defined $base || $base eq "") {
    for my $cand ("origin/main", "main") {
        if (git_ok("rev-parse", "--verify", "--quiet", "$cand^{commit}")) {
            $base = $cand;
            last;
        }
    }
}
die "FAIL: cannot resolve DCO base ref (expected origin/main, main, or CRANEQ_DCO_BASE)\n"
    unless defined $base && $base ne "";

my $fmt = "%H%x00%an <%ae>%x00%(trailers:key=Signed-off-by,valueonly=true,separator=%x1f)%x1e";
open my $pipe, "-|", "git", "log", "--no-merges", "--format=$fmt", "$base..HEAD"
    or die "FAIL: git log failed: $!\n";
local $/;
my $raw = <$pipe> // "";
close $pipe or die "FAIL: git log exited non-zero\n";

my @bad;
my $checked = 0;
for my $rec (split /\x1e/, $raw) {
    $rec =~ s/\A\n+//;
    next unless length $rec;
    my @parts = split /\x00/, $rec, -1;
    if (@parts != 3) {
        push @bad, "malformed git log record";
        next;
    }
    my ($sha, $author, $raw_trailers) = @parts;
    $checked++;
    my @trailers = grep { length } map { s/^\s+|\s+$//gr } split /\x1f/, $raw_trailers;
    my $matched = grep { $_ eq $author } @trailers;
    if (!$matched) {
        push @bad, sprintf("%s author=<%s> signed-off-by=[%s]", substr($sha, 0, 12), $author, join(", ", @trailers));
    }
}
if (@bad) {
    die "FAIL: commits missing author-matching Signed-off-by trailer ($base..HEAD):\n  " . join("\n  ", @bad) . "\n";
}
print "  all $checked branch commit(s) in $base..HEAD carry author-matching Signed-off-by trailer\n";
'

if [ "${CRANEQ_CI_SKIP_SELF_TEST:-0}" != "1" ] && [ -f hack/test-gates.pl ]; then
  echo "==> [ci] 5. gate negative self-tests (hack/test-gates.pl)"
  perl hack/test-gates.pl
fi

echo "==> [ci] GREEN"
