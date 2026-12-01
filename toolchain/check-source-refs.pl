#!/usr/bin/env perl
# Resolve each SourceRef from toolchain/SourceRefs.lean against craneq-io/tax-sources.
#
# Run as `perl toolchain/check-source-refs.pl --git-dir DIR --readme README.md ROWS.tsv`.
# DIR is a bare repository that already holds the pinned revisions. The check fails when a
# manifest is missing at its revision, when no object in it names the artifact with a SHA-256,
# or when the README's tax-sources links disagree with the revisions the code cites.
# `--self-test` instead checks that deliberately broken references are reported.
#
# Perl with core modules only: the native pod already runs Perl for toolchain/check-coverage.pl,
# and /usr/bin/python3 is an Apple stub until Command Line Tools are installed.
use strict;
use warnings;
use Getopt::Long;
use IPC::Open3;
use JSON::PP;
use Symbol qw(gensym);

my @COLUMNS = qw(entry scope role revision manifest artifact citation);
my @ID_KEYS = qw(granule_id file url);

# Control, wrong manifest path, wrong artifact name. The control must resolve; the others must not.
my $SELF_TEST_REVISION = '29c82c2a6699dc098388d4b09aff661f254caaa5';
my @SELF_TEST_ROWS = (
    { entry => 'SelfTest.control', scope => 'self-test', role => 'primary',
      revision => $SELF_TEST_REVISION, manifest => 'manifests/usc/26/7703/2024.json',
      artifact => 'USCODE-2024-title26-subtitleF-chap79-sec7703', citation => 'self-test' },
    { entry => 'SelfTest.wrongManifestPath', scope => 'self-test', role => 'primary',
      revision => $SELF_TEST_REVISION, manifest => 'manifests/usc/26/7703/2099.json',
      artifact => 'USCODE-2024-title26-subtitleF-chap79-sec7703', citation => 'self-test' },
    { entry => 'SelfTest.wrongArtifact', scope => 'self-test', role => 'primary',
      revision => $SELF_TEST_REVISION, manifest => 'manifests/usc/26/7703/2024.json',
      artifact => 'USCODE-2024-title26-subtitleF-chap79-sec7704', citation => 'self-test' },
);

sub fail_exit {
    my ($message) = @_;
    print STDERR "$message\n";
    exit 1;
}

sub read_rows {
    my ($path) = @_;
    open(my $fh, '<', $path) or fail_exit("cannot read $path: $!");
    my @rows;
    my $number = 0;
    while (my $line = <$fh>) {
        $number++;
        $line =~ s/\n\z//;
        next if $line eq '';
        # A negative limit keeps empty trailing fields, so a short row is still caught.
        my @fields = split /\t/, $line, -1;
        if (@fields != @COLUMNS) {
            fail_exit(sprintf('%s:%d: expected %d fields, found %d', $path, $number, scalar @COLUMNS, scalar @fields));
        }
        my %row;
        @row{@COLUMNS} = @fields;
        push @rows, \%row;
    }
    close $fh;
    return @rows;
}

# Collect the sha256 values of every object that names the artifact under an ID key.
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

# Return (content, undef) for the object at a path, or (undef, reason) when git cannot show it.
sub git_show {
    my ($spec, $git_dir) = @_;
    my $err = gensym;
    my $pid = open3(my $in, my $out, $err, 'git', '--git-dir', $git_dir, 'show', $spec);
    close $in;
    local $/;
    my $content = <$out>;
    my $stderr = <$err>;
    waitpid($pid, 0);
    return $? == 0 ? $content : undef;
}

# Return (sha256, undef) when the reference resolves, else (undef, reason).
sub resolve {
    my ($row, $git_dir) = @_;
    my $content = git_show("$row->{revision}:$row->{manifest}", $git_dir);
    return (undef, 'manifest not found at this revision') unless defined $content;
    my $document;
    my $parsed = eval { $document = JSON::PP->new->utf8->decode($content); 1 };
    return (undef, 'manifest is not a JSON document') unless $parsed;
    my %seen;
    my @digests = sort grep { !$seen{$_}++ } @{ digests_naming($document, $row->{artifact}, []) };
    return (undef, 'manifest does not name the artifact with a sha256') unless @digests;
    return (undef, 'manifest gives conflicting sha256 values for the artifact') if @digests > 1;
    return (undef, 'sha256 is not 64 lowercase hex characters') unless $digests[0] =~ /\A[0-9a-f]{64}\z/;
    return ($digests[0], undef);
}

sub readme_revisions {
    my ($path) = @_;
    open(my $fh, '<', $path) or fail_exit("cannot read $path: $!");
    local $/;
    my $text = <$fh>;
    close $fh;
    my %linked;
    while ($text =~ m{craneq-io/tax-sources/(?:blob|tree)/([0-9a-f]{40})}g) {
        $linked{$1} = 1;
    }
    return \%linked;
}

sub self_test {
    my ($git_dir) = @_;
    my @failed;
    for my $row (@SELF_TEST_ROWS) {
        my ($digest, $reason) = resolve($row, $git_dir);
        if ($row->{entry} eq 'SelfTest.control') {
            if (defined $reason) {
                print STDERR "self-test: control failed to resolve: $reason\n";
                return 1;
            }
        } elsif (defined $reason) {
            push @failed, $row->{entry};
            print "self-test: detected entry=$row->{entry} revision=$row->{revision} "
                . "manifest=$row->{manifest}: $reason\n";
        } else {
            print STDERR "self-test: broken reference resolved: $row->{entry}\n";
            return 1;
        }
    }
    return 1 unless @failed == 2;
    print "self-test: control resolved and both broken references were reported\n";
    return 0;
}

sub sort_key_cmp {
    return $a->{entry} cmp $b->{entry}
        || $a->{role} cmp $b->{role}
        || $a->{revision} cmp $b->{revision}
        || $a->{manifest} cmp $b->{manifest}
        || $a->{artifact} cmp $b->{artifact};
}

sub main {
    my ($git_dir, $readme, $self);
    GetOptions('git-dir=s' => \$git_dir, 'readme=s' => \$readme, 'self-test' => \$self)
        or exit 2;
    my $rows_path = shift @ARGV;
    fail_exit('usage: check-source-refs.pl --git-dir DIR [--readme README] [--self-test] ROWS.tsv')
        unless defined $git_dir && defined $rows_path;

    return self_test($git_dir) if $self;

    my @rows = read_rows($rows_path);
    my @failures;
    my @resolved;
    for my $row (@rows) {
        my ($digest, $reason) = resolve($row, $git_dir);
        if (defined $reason) {
            push @failures, "FAIL entry=$row->{entry} revision=$row->{revision} "
                . "manifest=$row->{manifest} artifact=$row->{artifact}: $reason";
        } else {
            push @resolved, { %$row, sha256 => $digest };
        }
    }

    if (defined $readme) {
        my %cited = map { $_->{revision} => 1 } @rows;
        my $linked = readme_revisions($readme);
        for my $revision (sort grep { !$linked->{$_} } keys %cited) {
            push @failures, "FAIL README does not link tax-sources at cited revision $revision";
        }
        for my $revision (sort grep { !$cited{$_} } keys %$linked) {
            push @failures, "FAIL README links tax-sources at revision $revision, which no SourceRef cites";
        }
    }

    if (@failures) {
        print STDERR "$_\n" for @failures;
        printf STDERR "source refs: %d failure(s) across %d reference(s)\n", scalar @failures, scalar @rows;
        return 1;
    }

    print join("\t", qw(entry role revision manifest artifact sha256)), "\n";
    for my $row (sort sort_key_cmp @resolved) {
        print join("\t", @$row{qw(entry role revision manifest artifact sha256)}), "\n";
    }
    return 0;
}

exit main();
