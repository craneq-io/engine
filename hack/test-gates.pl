#!/usr/bin/env perl
# Negative and positive self-tests for CraneQ engine gates (core Perl only — zero Python).
use strict;
use warnings;
use Cwd qw(abs_path);
use File::Basename qw(dirname);
use File::Copy qw(copy);
use File::Path qw(make_path);
use File::Temp qw(tempdir);
use IPC::Open3;
use Symbol qw(gensym);

my $repo_root = abs_path(dirname($0) . "/..");
my $tests_run = 0;

sub write_file {
    my ($path, $content) = @_;
    make_path(dirname($path));
    open my $fh, ">", $path or die "cannot write $path: $!\n";
    print {$fh} $content;
    close $fh;
}

sub slurp {
    my ($path) = @_;
    open my $fh, "<", $path or die "cannot read $path: $!\n";
    local $/;
    my $s = <$fh>;
    close $fh;
    return $s;
}

sub run_cmd {
    my ($cwd, $env_extra, @cmd) = @_;
    local %ENV = %ENV;
    $ENV{GIT_CONFIG_GLOBAL}    = "/dev/null";
    $ENV{GIT_CONFIG_SYSTEM}    = "/dev/null";
    $ENV{GIT_AUTHOR_NAME}      = "veronaimars";
    $ENV{GIT_AUTHOR_EMAIL}     = "veronaimars\@users.noreply.github.com";
    $ENV{GIT_COMMITTER_NAME}   = "veronaimars";
    $ENV{GIT_COMMITTER_EMAIL}  = "veronaimars\@users.noreply.github.com";
    $ENV{CRANEQ_CI_SKIP_SELF_TEST} = "1";
    for my $k (keys %{ $env_extra || {} }) {
        if (defined $env_extra->{$k}) { $ENV{$k} = $env_extra->{$k}; }
        else { delete $ENV{$k}; }
    }
    my $err = gensym;
    my $orig = abs_path(".");
    chdir $cwd or die "chdir $cwd failed: $!\n";
    my $pid = open3(my $in, my $out, $err, @cmd);
    close $in;
    local $/;
    my $stdout = <$out> // "";
    my $stderr = <$err> // "";
    close $out;
    close $err;
    waitpid($pid, 0);
    my $rc = ($? & 127) ? (128 + ($? & 127)) : ($? >> 8);
    chdir $orig or die "chdir $orig failed: $!\n";
    return ($rc, $stdout, $stderr);
}

sub assert_fails {
    my ($label, $rc, $combined, $want_re) = @_;
    $tests_run++;
    die "FAIL [$label]: expected non-zero exit, got 0\nOUTPUT:\n$combined\n" if $rc == 0;
    if (defined $want_re && $combined !~ $want_re) {
        die "FAIL [$label]: output did not match $want_re\nOUTPUT:\n$combined\n";
    }
}

sub assert_passes {
    my ($label, $rc, $combined) = @_;
    $tests_run++;
    die "FAIL [$label]: expected exit 0, got $rc\nOUTPUT:\n$combined\n" if $rc != 0;
}

sub make_tmp {
    return tempdir(DIR => ($ENV{TMPDIR} || "/tmp"), CLEANUP => 1);
}

sub copy_tree_fixture {
    my ($dst) = @_;
    for my $rel (qw(
        CHARTER.md
        lean-toolchain
        lakefile.toml
        CraneQ.lean
        CraneQTests.lean
        CraneQWitnessTests.lean
        CraneQWitness.lean
        CraneQ/Framework.lean
        CraneQ/Witness.lean
        CraneQ/US/Forms/Form8949.lean
        CraneQ/US/IRC/PropertyBasis.lean
        CraneQ/US/IRC/Section63.lean
        CraneQ/US/IRC/Section1001.lean
        CraneQ/US/IRC/Section7703.lean
        coverage/rules.json
        toolchain/SourceRefs.lean
        toolchain/check-coverage.pl
        toolchain/check-source-refs.pl
        toolchain/check-source-refs.sh
        toolchain/native-check.sh
        toolchain/sources.lock
        hack/ci.sh
        hack/acceptance/phases.json
        hack/acceptance/m0.sh
        hack/acceptance/m1.sh
        hack/acceptance/m2.sh
    )) {
        my $src = "$repo_root/$rel";
        my $target = "$dst/$rel";
        make_path(dirname($target));
        copy($src, $target) or die "copy $src -> $target failed: $!\n";
    }
}

sub init_git_fixture {
    my ($dst) = @_;
    my ($rc, $o, $e);
    ($rc, $o, $e) = run_cmd($dst, {}, "git", "init", "-b", "main");
    die "git init failed: $o$e" if $rc != 0;
    ($rc, $o, $e) = run_cmd($dst, {}, "git", "add", ".");
    die "git add failed: $o$e" if $rc != 0;
    ($rc, $o, $e) = run_cmd($dst, {}, "git", "commit", "-s", "-m", "chore: initial fixture");
    die "git commit failed: $o$e" if $rc != 0;
    ($rc, $o, $e) = run_cmd($dst, {}, "git", "checkout", "-b", "feat/test");
    die "git checkout failed: $o$e" if $rc != 0;
}

# 1. Clean baseline passes hack/ci.sh and proves M2 skeleton stays red.
{
    my $tmp = make_tmp();
    copy_tree_fixture($tmp);
    init_git_fixture($tmp);
    my ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/ci.sh");
    assert_passes("clean fixture", $rc, "$o$e");
    die "FAIL [clean fixture]: expected red skeleton notice\n$o$e"
        unless $o =~ /\[M2\] manual pod skeleton stays red/;
}

# 2. Hosted-CI hygiene rejects dir, symlink, and .gitlab-ci.yml (both hack/ci.sh and m0.sh).
for my $case (qw(dir symlink gitlab)) {
    my $tmp = make_tmp();
    copy_tree_fixture($tmp);
    init_git_fixture($tmp);
    if ($case eq "dir") {
        make_path("$tmp/.github/workflows");
    } elsif ($case eq "symlink") {
        make_path("$tmp/.github");
        symlink("nonexistent", "$tmp/.github/workflows") or die "symlink failed: $!\n";
    } else {
        write_file("$tmp/.gitlab-ci.yml", "stages: [test]\n");
    }
    my ($rc1, $o1, $e1) = run_cmd($tmp, {}, "sh", "hack/ci.sh");
    assert_fails("ci hosted-ci $case", $rc1, "$o1$e1", qr/forbidden hosted CI path/);
    my ($rc2, $o2, $e2) = run_cmd($tmp, {}, "sh", "hack/acceptance/m0.sh");
    assert_fails("m0 hosted-ci $case", $rc2, "$o2$e2", qr/forbidden hosted CI path/);
}

# 3. m0.sh import and formal-escape guards (including inside char-literal-heavy parseStringAux).
{
    my @m0_bad = (
        ["commented broken import", "import CraneQ.DoesNotExist -- trailing comment\n", qr/imports missing module/],
        ["public broken import",    "public import CraneQ.DoesNotExist\n",             qr/imports missing module/],
        ["import all external",     "import all Mathlib.Data.Rat.Basic\n",             qr/forbidden external module/],
        ["module import external",  "module import Mathlib.Data.Rat.Basic\n",          qr/forbidden external module/],
        ["prelude import external", "prelude import Mathlib.Data.Rat.Basic\n",         qr/forbidden external module/],
        ["external Mathlib import", "import Mathlib.Data.Rat.Basic\n",                 qr/forbidden external module/],
        ["bare sorry token",        "def bad : Nat := sorry\n",                        qr/forbidden formal escape token: sorry/],
        ["bare sorryAx token",      "def bad : Nat := sorryAx Nat\n",                  qr/forbidden formal escape token: sorryAx/],
        ["bare axiom token",        "axiom bad : True\n",                              qr/forbidden formal escape token: axiom/],
        ["ofReduceBool token",      "theorem bad : true = false := Lean.ofReduceBool true false rfl\n", qr/forbidden formal escape token: ofReduceBool/],
        ["implemented_by attr",     "\@[implemented_by evil]\ndef good : Nat := 1\n",  qr/forbidden formal escape token: implemented_by/],
        ["extern attr",             "\@[extern \"c_evil\"]\nopaque evil : Nat -> Nat\n", qr/forbidden formal escape token: extern/],
        ["interpolated sorry",      "def bad : String := s!\"x {sorry} y\"\n",         qr/forbidden formal escape token: sorry/],
        ["format interp sorry",     "def bad : Std.Format := f!\"x {sorry} y\"\n",     qr/forbidden formal escape token: sorry/],
    );
    for my $item (@m0_bad) {
        my ($name, $snippet, $re) = @$item;
        my $tmp = make_tmp();
        copy_tree_fixture($tmp);
        write_file("$tmp/CraneQ/Witness.lean", slurp("$tmp/CraneQ/Witness.lean") . "\n$snippet");
        my ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/acceptance/m0.sh");
        assert_fails("m0 $name", $rc, "$o$e", $re);
    }

    # External [[require]] dependency in lakefile.toml must fail m0.sh.
    {
        my $tmp = make_tmp();
        copy_tree_fixture($tmp);
        write_file(
            "$tmp/lakefile.toml",
            slurp("$tmp/lakefile.toml") . "\n[[require]]\nname = \"mathlib\"\ngit = \"https://example.invalid/mathlib\"\n"
        );
        my ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/acceptance/m0.sh");
        assert_fails("m0 external [[require]] in lakefile.toml", $rc, "$o$e", qr/forbidden external \[\[require\]\]/);
    }

    # Inject sorry directly inside parseStringAux after char literal '"' (lines 523-564).
    my $tmp_in_parse = make_tmp();
    copy_tree_fixture($tmp_in_parse);
    my $ws = slurp("$tmp_in_parse/CraneQ/Witness.lean");
    $ws =~ s/(\|\s*'"'\s*=>[^\n]*\n)/$1      | 'x' => sorry\n/
        or die "fixture anchor not found in Witness.lean\n";
    write_file("$tmp_in_parse/CraneQ/Witness.lean", $ws);
    my ($rc_p, $o_p, $e_p) = run_cmd($tmp_in_parse, {}, "sh", "hack/acceptance/m0.sh");
    assert_fails("m0 sorry inside parseStringAux after char literal", $rc_p, "$o_p$e_p", qr/forbidden formal escape token: sorry/);

    # Error string containing "unsafe" inside parseStringAux and comment/string "sorry" must pass.
    my $tmp = make_tmp();
    copy_tree_fixture($tmp);
    my $ws2 = slurp("$tmp/CraneQ/Witness.lean");
    $ws2 =~ s/invalid escape sequence in JSON string/unsafe escape sequence in JSON string/
        or die "error-string anchor not found in Witness.lean\n";
    write_file(
        "$tmp/CraneQ/Witness.lean",
        $ws2 . "\n-- sorry in comment\ndef msgNote : String := \"sorry\"\ndef interpNote : String := s!\"sorry\"\n"
    );
    my ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/acceptance/m0.sh");
    assert_passes("m0 unsafe/sorry inside string or comment allowed", $rc, "$o$e");
}

# 4. m1.sh witness contract guards (and allowing valid negative .error JSON tests).
{
    # 4a. Unbounded maxHeartbeats 0 fails (replacement, appended override, and CraneQTests.lean).
    my $tmp = make_tmp();
    copy_tree_fixture($tmp);
    my $t = slurp("$tmp/CraneQWitnessTests.lean");
    $t =~ s/set_option maxHeartbeats 4000000/set_option maxHeartbeats 0/;
    write_file("$tmp/CraneQWitnessTests.lean", $t);
    my ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/acceptance/m1.sh");
    assert_fails("m1 unbounded maxHeartbeats 0", $rc, "$o$e", qr/maxHeartbeats 0 is forbidden/);

    $tmp = make_tmp();
    copy_tree_fixture($tmp);
    $t = slurp("$tmp/CraneQWitnessTests.lean");
    $t =~ s/set_option maxHeartbeats 4000000/set_option maxHeartbeats 4000000\nset_option maxHeartbeats 0/;
    write_file("$tmp/CraneQWitnessTests.lean", $t);
    ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/acceptance/m1.sh");
    assert_fails("m1 maxHeartbeats 0 override after 4000000", $rc, "$o$e", qr/maxHeartbeats 0 is forbidden/);

    $tmp = make_tmp();
    copy_tree_fixture($tmp);
    write_file("$tmp/CraneQTests.lean", slurp("$tmp/CraneQTests.lean") . "\nset_option maxHeartbeats 0\n");
    ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/acceptance/m1.sh");
    assert_fails("m1 unbounded maxHeartbeats 0 in CraneQTests", $rc, "$o$e", qr/maxHeartbeats 0 is forbidden/);

    $tmp = make_tmp();
    copy_tree_fixture($tmp);
    write_file("$tmp/CraneQTests.lean", slurp("$tmp/CraneQTests.lean") . "\nset_option maxHeartbeats 0x0\n");
    ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/acceptance/m1.sh");
    assert_fails("m1 hex zero maxHeartbeats 0x0 in CraneQTests", $rc, "$o$e", qr/maxHeartbeats 0x0 is forbidden/);

    $tmp = make_tmp();
    copy_tree_fixture($tmp);
    write_file(
        "$tmp/CraneQWitnessTests.lean",
        "private def label : String := \"section 63\"\nset_option maxHeartbeats 4000000\n"
            . slurp("$tmp/CraneQWitnessTests.lean")
    );
    ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/acceptance/m1.sh");
    assert_fails("m1 unscoped file-global maxHeartbeats after section string", $rc, "$o$e", qr/unscoped file-global set_option maxHeartbeats/);

    # 4b. Commented-out stdout.flush fails (including block comment preceded by '"' char literal).
    $tmp = make_tmp();
    copy_tree_fixture($tmp);
    my $cli = slurp("$tmp/CraneQWitness.lean");
    $cli =~ s/stdout\.flush/-- stdout.flush/g;
    write_file("$tmp/CraneQWitness.lean", $cli);
    ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/acceptance/m1.sh");
    assert_fails("m1 commented stdout.flush", $rc, "$o$e", qr/stdout\.flush/);

    $tmp = make_tmp();
    copy_tree_fixture($tmp);
    write_file(
        "$tmp/CraneQWitness.lean",
        "private def dq : Char := '\"'\n/-\n" . slurp("$tmp/CraneQWitness.lean") . "\n-/\n"
    );
    ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/acceptance/m1.sh");
    assert_fails("m1 char literal before block-commented runLoop", $rc, "$o$e", qr/stdout\.flush/);

    # 4c. Missing rule dispatch arm or missing CraneQWitnessTests target fails.
    $tmp = make_tmp();
    copy_tree_fixture($tmp);
    my $w = slurp("$tmp/CraneQ/Witness.lean");
    $w =~ s/\|\s*"us\.forms\.form8949\.column_h2024"\s*=>/-- | "us.forms.form8949.column_h2024" =>/;
    write_file("$tmp/CraneQ/Witness.lean", $w);
    ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/acceptance/m1.sh");
    assert_fails("m1 commented rule dispatch arm", $rc, "$o$e", qr/missing canonical rule dispatch arm/);

    $tmp = make_tmp();
    copy_tree_fixture($tmp);
    my $lake = slurp("$tmp/lakefile.toml");
    $lake =~ s/, "CraneQWitnessTests"//;
    write_file("$tmp/lakefile.toml", $lake);
    ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/acceptance/m1.sh");
    assert_fails("m1 missing CraneQWitnessTests in defaultTargets", $rc, "$o$e", qr/CraneQWitnessTests/);

    # 4d. Malformed positive JSON with leading space or unquoted key fails.
    $tmp = make_tmp();
    copy_tree_fixture($tmp);
    write_file(
        "$tmp/CraneQWitnessTests.lean",
        slurp("$tmp/CraneQWitnessTests.lean") . "\nexample : processLine \"{ \\\"schema\\\": broken }\" = .ok \"\" := rfl\n"
    );
    ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/acceptance/m1.sh");
    assert_fails("m1 malformed positive JSON with space", $rc, "$o$e", qr/not valid RFC 8259 JSON/);

    $tmp = make_tmp();
    copy_tree_fixture($tmp);
    write_file(
        "$tmp/CraneQWitnessTests.lean",
        slurp("$tmp/CraneQWitnessTests.lean") . "\nexample : processLine \"{ schema: broken }\" = .ok \"\" := rfl\n"
    );
    ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/acceptance/m1.sh");
    assert_fails("m1 malformed positive JSON unquoted key", $rc, "$o$e", qr/not valid RFC 8259 JSON/);

    # 4e. Valid negative malformed-JSON parser test (.error) passes m1.sh.
    $tmp = make_tmp();
    copy_tree_fixture($tmp);
    write_file(
        "$tmp/CraneQWitnessTests.lean",
        slurp("$tmp/CraneQWitnessTests.lean") . "\nexample : decodeRequest \"{\\\"schema\\\":\\\"graphula.witness/v1\\\",}\" = .error \"trailing comma\" := rfl\n"
    );
    ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/acceptance/m1.sh");
    assert_passes("m1 allows negative malformed-JSON test", $rc, "$o$e");
}

# 5. m2.sh fails fast without CRANEQ_WITNESS_BIN, rejects non-compliant stubs, passes compliant stub.
{
    my $tmp = make_tmp();
    copy_tree_fixture($tmp);

    my ($rc0, $o0, $e0) = run_cmd(
        $tmp,
        { CRANEQ_POD_GATE => "1", CRANEQ_WITNESS_BIN => undef },
        "sh", "hack/acceptance/m2.sh"
    );
    assert_fails("m2 fails fast when CRANEQ_WITNESS_BIN unset", $rc0, "$o0$e0", qr/requires CRANEQ_WITNESS_BIN/);

    my $bad_bin = "$tmp/bad-witness";
    write_file($bad_bin, "#!/bin/sh\nprintf '{\"schema\":\"graphula.witness/v1\",\"id\":\"m2\",\"rule\":\"us.irc.section1001.realized2024\",\"unit\":\"usd_cents\",\"source_revision\":\"31ccc78a86544a02bb2db88c53459c819f6e75af\",\"outcome\":{\"status\":\"determined\",\"value\":\"-1\"}}\\n'\nexit 0\n");
    chmod 0755, $bad_bin;
    my ($rc1, $o1, $e1) = run_cmd(
        $tmp,
        { CRANEQ_POD_GATE => "1", CRANEQ_M2_WITNESS_ONLY => "1", CRANEQ_WITNESS_BIN => $bad_bin },
        "sh", "hack/acceptance/m2.sh"
    );
    assert_fails("m2 bad stub exits 0 on float", $rc1, "$o1$e1", qr/float-rejection probe must exit 1/);

    my $good_bin = "$tmp/good-witness";
    write_file($good_bin, <<'SH');
#!/bin/sh
if [ "$#" -gt 0 ]; then
  exit 2
fi
line=$(cat)
case "$line" in
  *1.5*) echo "error: float" >&2; exit 1 ;;
  *) printf '{"schema":"graphula.witness/v1","id":"m2","rule":"us.irc.section1001.realized2024","unit":"usd_cents","source_revision":"31ccc78a86544a02bb2db88c53459c819f6e75af","outcome":{"status":"determined","value":"-1"}}\n'; exit 0 ;;
esac
SH
    chmod 0755, $good_bin;
    my ($rc2, $o2, $e2) = run_cmd(
        $tmp,
        { CRANEQ_POD_GATE => "1", CRANEQ_M2_WITNESS_ONLY => "1", CRANEQ_WITNESS_BIN => $good_bin },
        "sh", "hack/acceptance/m2.sh"
    );
    assert_passes("m2 compliant witness stub", $rc2, "$o2$e2");
}

# 6. hack/ci.sh fails on syntax error in non-first script, empty gates, skeleton/PHASES/DCO defects.
{
    # 6.0. Syntax error in toolchain/check-source-refs.sh (second sh -n target) fails.
    my $tmp = make_tmp();
    copy_tree_fixture($tmp);
    write_file("$tmp/toolchain/check-source-refs.sh", slurp("$tmp/toolchain/check-source-refs.sh") . "\nif then fi\n");
    init_git_fixture($tmp);
    my ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/ci.sh");
    assert_fails("ci sh -n catches syntax error in check-source-refs.sh", $rc, "$o$e", qr/syntax error/i);

    # 6.0b. Empty gates array in phases.json fails.
    $tmp = make_tmp();
    copy_tree_fixture($tmp);
    write_file("$tmp/hack/acceptance/phases.json", "{\"schema\":\"phases-manifest/v1\",\"gates\":[]}\n");
    init_git_fixture($tmp);
    ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/ci.sh");
    assert_fails("ci empty gates array", $rc, "$o$e", qr/defines no gates/);

    # 6a. Skeleton exiting 0, failing without CRANEQ-SKELETON marker, or missing from disk fails.
    $tmp = make_tmp();
    copy_tree_fixture($tmp);
    write_file("$tmp/hack/acceptance/m2.sh", "#!/bin/sh\nexit 0\n");
    init_git_fixture($tmp);
    ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/ci.sh");
    assert_fails("ci passing skeleton", $rc, "$o$e", qr/skeleton gate M2/);

    $tmp = make_tmp();
    copy_tree_fixture($tmp);
    write_file("$tmp/hack/acceptance/m2.sh", "#!/bin/sh\necho unexpected crash >&2\nexit 1\n");
    init_git_fixture($tmp);
    ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/ci.sh");
    assert_fails("ci unmarked skeleton failure", $rc, "$o$e", qr/without CRANEQ-SKELETON marker/);

    $tmp = make_tmp();
    copy_tree_fixture($tmp);
    unlink "$tmp/hack/acceptance/m2.sh" or die "unlink m2.sh failed: $!\n";
    init_git_fixture($tmp);
    ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/ci.sh");
    assert_fails("ci missing skeleton gate script", $rc, "$o$e", qr/missing acceptance gate script/);

    # 6b. Optional docs/PHASES.md ledger validation (matching real phases/v1 nested subphases).
    my $phases_valid = <<'MD';
```yaml
schema: phases/v1
current_phase: M1
phases:
  - id: M0
    status: done
    depends_on: []
    subphases:
      - id: M0.1
        status: done
  - id: M1
    status: in_progress
    depends_on: [M0]
    subphases:
      - id: M1.1
        status: in_progress
  - id: M2
    status: todo
    depends_on: [M1]
```
MD
    $tmp = make_tmp();
    copy_tree_fixture($tmp);
    write_file("$tmp/docs/PHASES.md", $phases_valid);
    init_git_fixture($tmp);
    ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/ci.sh");
    assert_passes("ci consistent PHASES current_phase", $rc, "$o$e");

    $tmp = make_tmp();
    copy_tree_fixture($tmp);
    (my $phases_bad = $phases_valid) =~ s/current_phase: M1/current_phase: M2/;
    write_file("$tmp/docs/PHASES.md", $phases_bad);
    init_git_fixture($tmp);
    ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/ci.sh");
    assert_fails("ci inconsistent PHASES current_phase", $rc, "$o$e", qr/depends on M1 which has status=in_progress/);

    # 6c. DCO rejects missing, empty, wrong-author, and origin/main-only unsigned commits.
    my @dco_cases = (
        ["missing",      "feat: unsigned"],
        ["empty",        "feat: empty\n\nSigned-off-by:"],
        ["wrong_author", "feat: wrong\n\nSigned-off-by: Other <other\@example.com>"],
    );
    for my $c (@dco_cases) {
        my ($label, $msg) = @$c;
        my $tdir = make_tmp();
        copy_tree_fixture($tdir);
        init_git_fixture($tdir);
        write_file("$tdir/README.note", "$label\n");
        run_cmd($tdir, {}, "git", "add", "README.note");
        run_cmd($tdir, {}, "git", "commit", "-m", $msg);
        my ($rcd, $od, $ed) = run_cmd($tdir, {}, "sh", "hack/ci.sh");
        assert_fails("ci dco $label", $rcd, "$od$ed", qr/author-matching Signed-off-by/);
    }

    # origin/main only (no local main branch).
    $tmp = make_tmp();
    copy_tree_fixture($tmp);
    init_git_fixture($tmp);
    my (undef, $main_sha) = run_cmd($tmp, {}, "git", "rev-parse", "main");
    chomp $main_sha;
    run_cmd($tmp, {}, "git", "update-ref", "refs/remotes/origin/main", $main_sha);
    run_cmd($tmp, {}, "git", "branch", "-D", "main");
    write_file("$tmp/README.note", "unsigned\n");
    run_cmd($tmp, {}, "git", "add", "README.note");
    run_cmd($tmp, {}, "git", "commit", "-m", "feat: unsigned with origin/main only");
    ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/ci.sh");
    assert_fails("ci dco origin/main fallback", $rc, "$o$e", qr/author-matching Signed-off-by/);

    # origin/main preferred over local main when both exist.
    $tmp = make_tmp();
    copy_tree_fixture($tmp);
    init_git_fixture($tmp);
    my (undef, $base_sha) = run_cmd($tmp, {}, "git", "rev-parse", "main");
    chomp $base_sha;
    run_cmd($tmp, {}, "git", "update-ref", "refs/remotes/origin/main", $base_sha);
    write_file("$tmp/README.note", "unsigned-ahead\n");
    run_cmd($tmp, {}, "git", "add", "README.note");
    run_cmd($tmp, {}, "git", "commit", "-m", "feat: unsigned commit shadowed by local main");
    my (undef, $head_sha) = run_cmd($tmp, {}, "git", "rev-parse", "HEAD");
    chomp $head_sha;
    run_cmd($tmp, {}, "git", "update-ref", "refs/heads/main", $head_sha);
    ($rc, $o, $e) = run_cmd($tmp, {}, "sh", "hack/ci.sh");
    assert_fails("ci dco prefers origin/main over local main", $rc, "$o$e", qr/author-matching Signed-off-by/);
}

print "[test-gates] all $tests_run gate self-test assertions passed\n";
