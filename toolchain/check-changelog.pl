#!/usr/bin/perl
# Checks the lasting form of CHANGELOG.md: one title, a first section headed
# `## Unreleased`, subsections Changed/Added/Removed/Fixed in that order and at
# most once per section, no empty subsection, and breaking bullets first under
# Changed. Run from the engine root:
#   perl toolchain/check-changelog.pl
use strict;
use warnings;
use FindBin;

my $root = "$FindBin::Bin/..";
my $file = "$root/CHANGELOG.md";

my @failures;
sub fail { push @failures, $_[0] }

my @lines;
my $readable = 0;
if (open my $fh, '<', $file) {
    @lines = <$fh>;
    close $fh;
    chomp @lines;
    $readable = 1;
} else {
    fail("CHANGELOG.md cannot be read: $!");
}

if ($readable) {
    my @titles = grep { $lines[$_] =~ /^# / } 0 .. $#lines;
    fail("expected exactly one '# ' title, found " . scalar(@titles)) if @titles != 1;

    my @sections = grep { $lines[$_] =~ /^## / } 0 .. $#lines;
    if (!@sections) {
        fail("no '## ' section");
    } elsif ($lines[$sections[0]] ne '## Unreleased') {
        fail("the first '## ' heading must be '## Unreleased'");
    }

    my %order = (Changed => 1, Added => 2, Removed => 3, Fixed => 4);
    my ($section, $sub, $last, $bullets, $seenPlain, $subLine);
    my $close = sub {
        if (defined $sub && !$bullets) {
            fail("line $subLine: '### $sub' has no '- ' bullet");
        }
    };
    for my $i (0 .. $#lines) {
        my $l = $lines[$i];
        if ($l =~ /^## /) {
            $close->();
            ($section, $sub, $last, $bullets, $seenPlain) = ($l, undef, 0, 0, 0);
        } elsif ($l =~ /^### (.*)$/) {
            $close->();
            my $name = $1;
            ($sub, $subLine, $bullets, $seenPlain) = ($name, $i + 1, 0, 0);
            if (!exists $order{$name}) {
                fail("line " . ($i + 1) . ": '### $name' is not Changed, Added, Removed or Fixed");
            } elsif ($order{$name} <= $last) {
                fail("line " . ($i + 1) . ": '### $name' is repeated or out of order");
            } else {
                $last = $order{$name};
            }
        } elsif ($l =~ /^- /) {
            $bullets++;
            if (defined $sub && $sub eq 'Changed') {
                if ($l =~ /^- \*\*Breaking:\*\*/) {
                    fail("line " . ($i + 1) . ": breaking bullet after a non-breaking bullet") if $seenPlain;
                } else {
                    $seenPlain = 1;
                }
            }
        }
    }
    $close->();
}

if (@failures) {
    print STDERR "check-changelog: $_\n" for @failures;
    exit 1;
}
print "check-changelog: ok\n";
