#!/usr/bin/perl
# Checks coverage/rules.json against the public entry points in CraneQ/**/*.lean.
# Every public entry point (a top-level `def name (ctx : Context) ...`) needs exactly
# one record. Records for removed entry points fail. Run from the engine root:
#   perl toolchain/check-coverage.pl
use strict;
use warnings;
use File::Find;
use FindBin;
use JSON::PP;

my $root = "$FindBin::Bin/..";
my $record = "$root/coverage/rules.json";

my @failures;
sub fail { push @failures, $_[0] }

# Discover public entry points from source.
my %found;
my @leanFiles;
find({ wanted => sub { push @leanFiles, $File::Find::name if /\.lean\z/ }, no_chdir => 1 },
     "$root/CraneQ");
for my $file (sort @leanFiles) {
    open my $fh, '<', $file or die "cannot read $file: $!";
    my $namespace;
    while (my $line = <$fh>) {
        if ($line =~ /^namespace\s+(\S+)/) {
            $namespace = $1;
        } elsif ($line =~ /^def\s+(\w+)\s+\(ctx\s*:\s*Context\)/) {
            my $name = defined $namespace ? "$namespace.$1" : $1;
            $found{$name}++;
        }
    }
    close $fh;
}
die "no public entry points found under CraneQ/\n" unless %found;

# Load the record.
open my $in, '<', $record or die "cannot read $record: $!";
my $json = do { local $/; <$in> };
close $in;
my $doc = eval { JSON::PP->new->decode($json) };
die "coverage/rules.json is not valid JSON: $@" if $@;

my %count;
my $hex40 = qr/\A[0-9a-f]{40}\z/;
my $nonEmpty = qr/\S/;

for my $entry (@{ $doc->{entries} || [] }) {
    my $name = $entry->{entryPoint};
    if (!defined $name || $name !~ $nonEmpty) {
        fail("entry without entryPoint");
        next;
    }
    $count{$name}++;

    my $primary = $entry->{sources}{primary} || {};
    fail("$name: primary source revision is not a 40-hex commit")
        unless defined $primary->{revision} && $primary->{revision} =~ $hex40;
    for my $field (qw(manifest artifact citation)) {
        fail("$name: primary source $field is empty")
            unless defined $primary->{$field} && $primary->{$field} =~ $nonEmpty;
    }

    my $period = $entry->{period} || {};
    fail("$name: period must be calendarYear with an integer year")
        unless ref $period eq 'HASH' && defined $period->{calendarYear}
            && $period->{calendarYear} =~ /\A\d{4}\z/;

    # Native compiler result: pending, or a passed receipt naming its engine revision.
    # Public coverage records must omit build job identifiers.
    my $native = $entry->{nativeCheck} || {};
    my $nstatus = $native->{status} // '';
    fail("$name: nativeCheck must not carry a jobId")
        if exists $native->{jobId};
    if ($nstatus eq 'pending') {
        # No receipt fields may be filled in while pending.
        fail("$name: nativeCheck is pending but names a revision")
            if defined $native->{engineRevision};
    } elsif ($nstatus eq 'passed') {
        fail("$name: nativeCheck passed without a 40-hex engineRevision")
            unless defined $native->{engineRevision} && $native->{engineRevision} =~ $hex40;
    } else {
        fail("$name: nativeCheck.status must be pending or passed");
    }

    # Reproduction record: pending, or passed with the same revision as nativeCheck.
    # It carries no names; role is a role label only.
    my $repro = $entry->{reproduction};
    if (ref $repro ne 'HASH') {
        fail("$name: reproduction record is missing");
    } else {
        for my $k (sort keys %$repro) {
            fail("$name: reproduction has unexpected field $k")
                unless grep { $_ eq $k } qw(status engineRevision role date);
        }
        my $pstatus = $repro->{status} // '';
        if ($pstatus eq 'pending') {
            fail("$name: reproduction is pending but names a revision, role or date")
                if defined $repro->{engineRevision} || defined $repro->{role} || defined $repro->{date};
        } elsif ($pstatus eq 'passed') {
            if (!defined $repro->{engineRevision} || $repro->{engineRevision} !~ $hex40) {
                fail("$name: reproduction passed without a 40-hex engineRevision");
            } elsif (!defined $native->{engineRevision}
                     || $repro->{engineRevision} ne $native->{engineRevision}) {
                fail("$name: reproduction engineRevision differs from nativeCheck");
            }
            fail("$name: reproduction passed without a role")
                unless defined $repro->{role} && $repro->{role} =~ $nonEmpty;
            fail("$name: reproduction passed without a YYYY-MM-DD date")
                unless defined $repro->{date} && $repro->{date} =~ /\A\d{4}-\d{2}-\d{2}\z/;
        } else {
            fail("$name: reproduction.status must be pending or passed");
        }
    }

    # Domain review: separate from the native result.
    my $review = $entry->{domainReview} || {};
    my $rstatus = $review->{status} // '';
    if ($rstatus eq 'pending') {
        fail("$name: domainReview is pending but names a reviewer or date")
            if defined $review->{reviewer} || defined $review->{date};
    } elsif ($rstatus eq 'approved') {
        fail("$name: domainReview approved without a reviewer")
            unless defined $review->{reviewer} && $review->{reviewer} =~ $nonEmpty;
        fail("$name: domainReview approved without a YYYY-MM-DD date")
            unless defined $review->{date} && $review->{date} =~ /\A\d{4}-\d{2}-\d{2}\z/;
    } else {
        fail("$name: domainReview.status must be pending or approved");
    }
}

for my $name (sort keys %found) {
    my $n = $count{$name} // 0;
    fail("$name: public entry point has no coverage entry") if $n == 0;
    fail("$name: public entry point has $n coverage entries, want exactly one") if $n > 1;
}
for my $name (sort keys %count) {
    fail("$name: coverage entry has no matching public entry point") unless $found{$name};
}

if (@failures) {
    print STDERR "coverage check failed:\n";
    print STDERR "  $_\n" for @failures;
    exit 1;
}
printf "coverage check passed: %d entry points, one record each\n", scalar keys %found;
