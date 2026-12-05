#!/usr/bin/env perl
# SPDX-License-Identifier: GPL-2.0-or-later
use strict;
use warnings;
use FindBin;
use lib "$FindBin::Bin/../lib";
use Getopt::Long qw(GetOptions);
use JSON::PP;
use FHEM::SemanticLayer::Engine qw(analyze_inventory);

my $profile = 'none';
GetOptions('profile=s' => \$profile) or die "Invalid option\n";
@ARGV == 1 or die "Usage: perl tools/analyze.pl [--profile matter-fork,enocean,bdkm,doif] snapshot.json\n";
open my $fh, '<:raw', $ARGV[0] or die "Cannot read input: $!\n";
my $raw = do { local $/; <$fh> };
close $fh or die "Cannot close input: $!\n";
my $json = JSON::PP->new->utf8->canonical->pretty;
my $result = analyze_inventory($json->decode($raw), profile => $profile);
binmode STDOUT, ':raw';
print $json->encode($result);
