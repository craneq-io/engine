#!/usr/bin/env perl
# Report which SourceRefs.lean entry points are affected by a change in craneq-io/tax-sources.
#
#   perl toolchain/source-impact.pl --git-dir DIR --old REV --new REV --source-refs toolchain/SourceRefs.lean
#   perl toolchain/source-impact.pl --git-dir DIR --old REV --new REV --rows ROWS.tsv
#   perl toolchain/source-impact.pl --self-test
#
# DIR is a local tax-sources git directory that holds both revisions. --source-refs runs the file
# with `lake env lean --run` (after lake build); --rows reads output already emitted that way.
# Rows that were cut mid-line are rejected, but a --rows file that lost whole lines cannot be
# detected: the report then covers only the rows it was given.
# Each cited manifest path and artifact name is looked up at both revisions. The revision pinned
# in the SourceRef is not used.
#
# Standard output has one tab-separated line per affected entry point, sorted:
#   ENTRY, then one or more of
#   manifest=PATH old=SHA256 new=SHA256                (digest of the manifest file)
#   artifact=PATH#NAME old=SHA256 new=SHA256           (digest the manifest records for the artifact)
# A count goes to standard error. Exit status is 0 for a complete report (no lines means nothing
# cited differs), 1 when any reference cannot be compared (nothing is printed on standard output),
# and 2 for a usage error.
#
# Rows and manifests must be UTF-8. Names are compared character for character, without Unicode
# normalization.
#
# The script's own git commands only read DIR, with transports disabled so that they fetch nothing.
# That does not extend to --source-refs: it executes the given Lean file through lake, which can
# do whatever your account can. --self-test writes a temporary directory and removes it.
# Uses only core Perl modules.
use strict;
use warnings;
use Digest::SHA qw(sha256_hex);
use Encode qw(decode encode);
use File::Spec;
use File::Temp qw(tempdir);
use FindBin;
use Getopt::Long;
use JSON::PP;

my @COLUMNS = qw(entry scope role revision manifest artifact citation);
my @ID_KEYS = qw(granule_id file url);
my $USAGE = "usage: source-impact.pl --git-dir DIR --old REV --new REV "
    . "(--source-refs FILE.lean | --rows ROWS.tsv)\n       source-impact.pl --self-test\n";

sub fail_exit {
    my ($message) = @_;
    print STDERR "source impact: $message\n";
    exit 1;
}

# Run a command without a shell. Return (succeeded, standard output).
sub capture {
    my (@command) = @_;
    open(my $fh, '-|', @command) or fail_exit("cannot run $command[0]: $!");
    binmode $fh;
    local $/;
    my $out = <$fh>;
    my $ok = close $fh;
    return ($ok, defined $out ? $out : '');
}

# Text is held as characters: decoded strictly on the way in, encoded again for git and output.
# Return undef for bytes that are not UTF-8.
sub from_utf8 {
    my ($bytes) = @_;
    return eval { decode('UTF-8', $bytes, Encode::FB_CROAK) };
}

sub to_utf8 {
    my ($text) = @_;
    return encode('UTF-8', $text);
}

sub parse_rows {
    my ($bytes, $label) = @_;
    my $text = from_utf8($bytes);
    fail_exit("$label: not valid UTF-8") unless defined $text;
    fail_exit("$label: no reference rows") if $text !~ /\S/;
    fail_exit("$label: last line is not terminated; the input may be truncated") unless $text =~ /\n\z/;
    my @rows;
    my $number = 0;
    for my $line (split /\n/, $text) {
        $number++;
        next if $line eq '';
        # Tab separates fields. A NUL would cut a path short when it is passed to git.
        fail_exit("$label:$number: control character in a field") if $line =~ /(?!\t)\p{Cc}/;
        my @fields = split /\t/, $line, -1;
        fail_exit(sprintf('%s:%d: expected %d fields, found %d', $label, $number, scalar @COLUMNS, scalar @fields))
            unless @fields == @COLUMNS;
        my %row;
        @row{@COLUMNS} = @fields;
        for my $column (qw(entry manifest artifact)) {
            fail_exit("$label:$number: empty $column") if $row{$column} eq '';
        }
        fail_exit("$label:$number: role is not primary or supporting")
            unless $row{role} =~ /\A(?:primary|supporting)\z/;
        fail_exit("$label:$number: revision is not a 40-hex commit")
            unless $row{revision} =~ /\A[0-9a-f]{40}\z/;
        push @rows, \%row;
    }
    return @rows;
}

sub read_rows {
    my ($path) = @_;
    open(my $fh, '<', $path) or fail_exit("cannot read $path: $!");
    binmode $fh;
    local $/;
    my $text = <$fh>;
    close $fh;
    return parse_rows(defined $text ? $text : '', $path);
}

sub emit_rows {
    my ($source) = @_;
    fail_exit("cannot read $source") unless -f $source && -r _;
    my $path = File::Spec->rel2abs($source);
    chdir "$FindBin::Bin/.." or fail_exit("cannot enter the engine root: $!");
    my ($ok, $out) = capture('lake', 'env', 'lean', '--run', $path);
    fail_exit("lake env lean --run $source failed (run lake build first)") unless $ok;
    return parse_rows($out, "output of $source");
}

sub resolve_commit {
    my ($git_dir, $label, $revision) = @_;
    fail_exit("$label revision is empty or holds a control character")
        if $revision eq '' || $revision =~ /[\x00-\x1f\x7f]/;
    my ($ok, $out) = capture('git', '--git-dir', $git_dir, 'rev-parse', '--verify', '--quiet',
        '--end-of-options', "$revision^{commit}");
    chomp $out;
    fail_exit("$label revision '$revision' is not a commit in $git_dir")
        unless $ok && $out =~ /\A[0-9a-f]{40,64}\z/;
    return $out;
}

# Return the bytes of the file at a path, or undef when the commit has no file there.
# Any other git problem is fatal, so an unreadable object is never taken for an absent one.
sub read_blob {
    my ($git_dir, $commit, $path) = @_;
    my $name = to_utf8($path);
    # precomposeunicode would let git on macOS rewrite a decomposed name before looking it up.
    my ($listed, $entry) = capture('git', '-c', 'core.precomposeunicode=false', '--git-dir', $git_dir,
        'ls-tree', '-z', '--full-tree', $commit, '--', $name);
    fail_exit("git ls-tree failed for $commit:$name") unless $listed;
    # Take only the one entry with exactly this name: "dir/" would otherwise list the directory.
    return undef unless $entry =~ /\A\d+ blob ([0-9a-f]+)\t([^\0]*)\0\z/ && $2 eq $name;
    my ($read, $content) = capture('git', '--git-dir', $git_dir, 'cat-file', 'blob', $1);
    fail_exit("git cannot read $commit:$name") unless $read;
    return $content;
}

# Collect the sha256 values of every object that names the artifact under an ID key.
# Same matching rule as check-source-refs.pl.
sub digests_naming {
    my ($node, $artifact, $found) = @_;
    if (ref $node eq 'HASH') {
        if (exists $node->{sha256} && grep { defined $node->{$_} && $node->{$_} eq $artifact } @ID_KEYS) {
            push @$found, $node->{sha256};
        }
        digests_naming($_, $artifact, $found) for values %$node;
    } elsif (ref $node eq 'ARRAY') {
        digests_naming($_, $artifact, $found) for @$node;
    }
    return $found;
}

# Return (sha256, undef), or (undef, reason).
sub artifact_digest {
    my ($document, $artifact) = @_;
    my %seen;
    my @digests = grep { !$seen{$_}++ } map { defined $_ ? $_ : '' } @{ digests_naming($document, $artifact, []) };
    return (undef, 'manifest does not name the artifact with a sha256') unless @digests;
    return (undef, 'manifest gives conflicting sha256 values for the artifact') if @digests > 1;
    return (undef, 'sha256 is not 64 lowercase hex characters') unless $digests[0] =~ /\A[0-9a-f]{64}\z/;
    return ($digests[0], undef);
}

sub report {
    my ($git_dir, $old, $new, @rows) = @_;
    my %commit = (old => resolve_commit($git_dir, 'old', $old), new => resolve_commit($git_dir, 'new', $new));

    my (%manifests, %changes, %entries, %failures);
    for my $row (@rows) {
        my ($entry, $path, $artifact) = @$row{qw(entry manifest artifact)};
        $entries{$entry} = 1;

        my $manifest = $manifests{$path} ||= do {
            my %both;
            for my $side (qw(old new)) {
                my $content = read_blob($git_dir, $commit{$side}, $path);
                if (!defined $content) {
                    $both{$side} = { reason => 'manifest not found' };
                    next;
                }
                my $text = from_utf8($content);
                if (!defined $text) {
                    $both{$side} = { reason => 'manifest is not valid UTF-8' };
                    next;
                }
                my $document;
                if (eval { $document = JSON::PP->new->decode($text); 1 }) {
                    $both{$side} = { sha256 => sha256_hex($content), document => $document };
                } else {
                    $both{$side} = { reason => 'manifest is not a JSON document' };
                }
            }
            \%both;
        };

        my %digest;
        for my $side (qw(old new)) {
            my $reason = $manifest->{$side}{reason};
            ($digest{$side}, $reason) = artifact_digest($manifest->{$side}{document}, $artifact)
                unless defined $reason;
            $failures{"FAIL entry=$entry side=$side revision=$commit{$side} "
                . "manifest=$path artifact=$artifact: $reason"} = 1 if defined $reason;
        }
        next unless defined $digest{old} && defined $digest{new};

        my ($before, $after) = ($manifest->{old}{sha256}, $manifest->{new}{sha256});
        $changes{$entry}{"manifest=$path old=$before new=$after"} = 1 if $before ne $after;
        $changes{$entry}{"artifact=$path#$artifact old=$digest{old} new=$digest{new}"} = 1
            if $digest{old} ne $digest{new};
    }

    if (%failures) {
        print STDERR to_utf8($_), "\n" for sort keys %failures;
        fail_exit(sprintf('%d reference(s) cannot be compared; no report', scalar keys %failures));
    }

    # Manifest fields sort after artifact fields; print the manifest first.
    for my $entry (sort keys %changes) {
        my @fields = sort { ($b =~ /\Amanifest=/) <=> ($a =~ /\Amanifest=/) || $a cmp $b } keys %{ $changes{$entry} };
        print to_utf8(join("\t", $entry, @fields)), "\n";
    }
    printf STDERR "source impact: %d of %d entry points affected, old=%s new=%s\n",
        scalar keys %changes, scalar keys %entries, @commit{qw(old new)};
    return 0;
}

sub write_file {
    my ($path, $content) = @_;
    open(my $fh, '>', $path) or fail_exit("cannot write $path: $!");
    binmode $fh;
    print {$fh} $content;
    close $fh or fail_exit("cannot write $path: $!");
    return $path;
}

sub slurp {
    my ($path) = @_;
    open(my $fh, '<', $path) or fail_exit("cannot read $path: $!");
    binmode $fh;
    local $/;
    my $content = <$fh>;
    return defined $content ? $content : '';
}

# Build a bare repository with one branch per snapshot of { path => content }.
sub synthetic_repository {
    my ($dir, %snapshots) = @_;
    my $git_dir = "$dir/synthetic.git";
    my ($made) = capture('git', 'init', '-q', '--bare', $git_dir);
    fail_exit('self-test: git init failed') unless $made;
    open(my $import, '|-', 'git', '--git-dir', $git_dir, 'fast-import', '--quiet')
        or fail_exit("self-test: cannot run git fast-import: $!");
    binmode $import;
    for my $branch (sort keys %snapshots) {
        print {$import} "commit refs/heads/$branch\ncommitter Self Test <self-test\@invalid> 0 +0000\ndata 0\n";
        for my $path (sort keys %{ $snapshots{$branch} }) {
            my $content = $snapshots{$branch}{$path};
            printf {$import} "M 100644 inline %s\ndata %d\n%s\n", $path, length $content, $content;
        }
    }
    close $import or fail_exit('self-test: git fast-import failed');
    return $git_dir;
}

sub self_test {
    my $dir = tempdir('source-impact.XXXXXX', TMPDIR => 1, CLEANUP => 1);
    my ($one, $two, $three) = map { $_ x 64 } qw(1 2 3);
    my $manifest = sub {
        return JSON::PP->new->utf8->canonical->encode({ sources => [ map { { file => $_->[0], sha256 => $_->[1] } } @_ ] });
    };
    my %base = (
        'shared.json' => $manifest->([ 'a.pdf', $one ], [ 'b.pdf', $one ]),
        'other.json'  => $manifest->([ 'c.pdf', $one ]),
        'dir/in.json' => $manifest->([ 'c.pdf', $one ]),
    );
    # A non-ASCII name next to its mis-decoded twin (its UTF-8 bytes read as Latin-1).
    my ($cafe, $twin, $accented) = ("caf\x{e9}.pdf", "caf\x{c3}\x{a9}.pdf", to_utf8("m\x{e9}.json"));
    my $accent_old = $manifest->([ $cafe, $one ], [ $twin, $three ]);
    my $accent_new = $manifest->([ $cafe, $two ], [ $twin, $three ]);
    my $edited = $manifest->([ 'a.pdf', $two ], [ 'b.pdf', $one ]);
    my $git_dir = synthetic_repository($dir,
        base     => \%base,
        edited   => { %base, 'shared.json' => $edited },
        accent   => { $accented => $accent_old },
        accented => { $accented => $accent_new },
        latin1   => { %base, 'shared.json' => qq({"note":"\xff","sources":[]}) },
        removed  => { 'other.json' => $base{'other.json'} },
        renamed  => { %base, 'shared.json' => $manifest->([ 'a.pdf', $one ], [ 'z.pdf', $one ]) },
        broken   => { %base, 'shared.json' => '{ not json' },
        conflict => { %base, 'shared.json' => $manifest->([ 'a.pdf', $one ], [ 'a.pdf', $three ], [ 'b.pdf', $one ]) },
    );

    my $row = sub {
        my ($entry, $role, $path, $artifact) = @_;
        return join("\t", $entry, 'scope', $role, '0' x 40, $path, $artifact, 'self-test') . "\n";
    };
    # Two entry points cite shared.json (one only through the unchanged artifact) and one does not.
    my $rows = write_file("$dir/rows.tsv",
        $row->('Test.usesB', 'primary', 'shared.json', 'b.pdf')
        . $row->('Test.other', 'primary', 'other.json', 'c.pdf')
        . $row->('Test.usesA', 'primary', 'other.json', 'c.pdf')
        . $row->('Test.usesA', 'supporting', 'shared.json', 'a.pdf'));
    my $short = write_file("$dir/short.tsv", "Test.usesA\tscope\tprimary\n");
    my $empty = write_file("$dir/empty.tsv", '');
    my $cut = write_file("$dir/cut.tsv", substr(slurp($rows), 0, -1));

    my $accent_rows = write_file("$dir/accent.tsv",
        to_utf8($row->('Test.accent', 'primary', "m\x{e9}.json", $cafe)));
    # Each of these is one bad row.
    my $bad = sub {
        my ($name, $entry, $path, $artifact) = @_;
        return write_file("$dir/$name.tsv", $row->($entry, 'primary', $path, $artifact));
    };
    my $nul = $bad->('nul', 'Test.nul', "other.json\0.nothing", 'c.pdf');
    my $escape = $bad->('escape', "Test.\e[2J", 'other.json', 'c.pdf');
    my $not_utf8 = $bad->('not-utf8', "Test.\xff", 'other.json', 'c.pdf');
    my $slash = $bad->('slash', 'Test.slash', 'dir/', 'c.pdf');

    my $script = File::Spec->rel2abs("$FindBin::Bin/$FindBin::Script");
    my $run = sub {
        my ($old, $new, $input, $repository) = @_;
        my $pid = fork();
        fail_exit("self-test: cannot fork: $!") unless defined $pid;
        if (!$pid) {
            chdir $git_dir or exit 3;
            open(STDOUT, '>', "$dir/out") or exit 3;
            open(STDERR, '>', "$dir/err") or exit 3;
            exec($^X, $script, '--git-dir', defined $repository ? $repository : $git_dir,
                '--old', $old, '--new', $new, '--rows', defined $input ? $input : $rows) or exit 3;
        }
        waitpid($pid, 0);
        return ($? >> 8, slurp("$dir/out"), slurp("$dir/err"));
    };

    my @problems;
    my $manifest_change = 'manifest=shared.json old=' . sha256_hex($base{'shared.json'}) . ' new=' . sha256_hex($edited);
    my $expected = "Test.usesA\t$manifest_change\tartifact=shared.json#a.pdf old=$one new=$two\n"
        . "Test.usesB\t$manifest_change\n";
    for my $attempt (1, 2) {
        my ($status, $out, $err) = $run->('base', 'edited');
        push @problems, "changed manifest, run $attempt: exit $status\n$out$err"
            unless $status == 0 && $out eq $expected;
    }
    my ($status, $out, $err) = $run->('base', 'base');
    push @problems, "unchanged: exit $status\n$out$err"
        unless $status == 0 && $out eq '' && $err =~ /0 of 3 entry points affected/;

    ($status, $out, $err) = $run->('accent', 'accented', $accent_rows);
    my $path = to_utf8("m\x{e9}.json");
    my $accent_expected = "Test.accent\tmanifest=$path old=" . sha256_hex($accent_old)
        . ' new=' . sha256_hex($accent_new)
        . "\tartifact=$path#" . to_utf8($cafe) . " old=$one new=$two\n";
    push @problems, "non-ASCII names: exit $status\n$out$err"
        unless $status == 0 && $out eq $accent_expected;

    my @must_fail = (
        [ 'missing old revision', 'nowhere', 'base', undef, qr/old revision 'nowhere' is not a commit/ ],
        [ 'missing new revision', 'base', '0' x 40, undef, qr/new revision '0{40}' is not a commit/ ],
        [ 'manifest only in old', 'base', 'removed', undef, qr/side=new .*shared\.json .*manifest not found/ ],
        [ 'manifest only in new', 'removed', 'base', undef, qr/side=old .*shared\.json .*manifest not found/ ],
        [ 'artifact only in old', 'base', 'renamed', undef, qr/side=new .*b\.pdf: manifest does not name/ ],
        [ 'artifact only in new', 'renamed', 'base', undef, qr/side=old .*b\.pdf: manifest does not name/ ],
        [ 'manifest not JSON', 'base', 'broken', undef, qr/not a JSON document/ ],
        [ 'conflicting digests', 'base', 'conflict', undef, qr/conflicting sha256/ ],
        [ 'short row', 'base', 'edited', $short, qr/expected 7 fields, found 3/ ],
        [ 'empty rows', 'base', 'edited', $empty, qr/no reference rows/ ],
        [ 'truncated rows', 'base', 'edited', $cut, qr/not terminated/ ],
        [ 'rows not UTF-8', 'base', 'edited', $not_utf8, qr/not valid UTF-8/ ],
        [ 'manifest not UTF-8', 'base', 'latin1', undef, qr/manifest is not valid UTF-8/ ],
        [ 'NUL in manifest path', 'base', 'edited', $nul, qr/control character/ ],
        [ 'escape in entry name', 'base', 'edited', $escape, qr/control character/ ],
        [ 'directory as manifest', 'base', 'edited', $slash, qr/manifest not found/ ],
        [ 'empty revision', '', 'base', undef, qr/old revision is empty/ ],
        [ 'negated revision', '^base', 'edited', undef, qr/old revision '\^base' is not a commit/ ],
        [ 'empty git directory', 'base', 'edited', undef, qr/--git-dir is empty/, '' ],
    );
    for my $case (@must_fail) {
        my ($name, $old, $new, $input, $message, $repository) = @$case;
        my ($status, $out, $err) = $run->($old, $new, $input, $repository);
        push @problems, "$name: exit $status\n$out$err" unless $status == 1 && $out eq '' && $err =~ $message;
    }

    if (@problems) {
        print STDERR "self-test: $_\n" for @problems;
        return 1;
    }
    print "self-test: a changed manifest named exactly its citing entry points, twice with identical output\n";
    printf "self-test: unchanged revisions reported nothing; %d failure cases were rejected\n", scalar @must_fail;
    return 0;
}

sub main {
    my ($git_dir, $old, $new, $source, $rows_path, $self);
    my $parsed = GetOptions('git-dir=s' => \$git_dir, 'old=s' => \$old, 'new=s' => \$new,
        'source-refs=s' => \$source, 'rows=s' => \$rows_path, 'self-test' => \$self);
    my $inputs = grep { defined } $git_dir, $old, $new, $source, $rows_path;
    unless ($parsed && !@ARGV
        && ($self ? !$inputs : $inputs == 4 && defined $git_dir && defined $old && defined $new)) {
        print STDERR $USAGE;
        return 2;
    }

    # No transports and no lazy fetch from a partial clone; ignore replace refs.
    local $ENV{GIT_ALLOW_PROTOCOL} = '';
    local $ENV{GIT_NO_LAZY_FETCH} = 1;
    local $ENV{GIT_NO_REPLACE_OBJECTS} = 1;
    local $ENV{GIT_LITERAL_PATHSPECS} = 1;

    return self_test() if $self;

    # rel2abs would turn an empty name into the current directory.
    fail_exit('--git-dir is empty') if $git_dir eq '';
    # emit_rows changes directory, so fix the git directory first.
    $git_dir = File::Spec->rel2abs($git_dir);
    my @rows = defined $rows_path ? read_rows($rows_path) : emit_rows($source);
    return report($git_dir, $old, $new, @rows);
}

exit main();
