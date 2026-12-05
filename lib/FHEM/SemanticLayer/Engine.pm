# SPDX-License-Identifier: GPL-2.0-or-later
package FHEM::SemanticLayer::Engine;
use strict;
use warnings;
use utf8;
use Exporter 'import';
use FHEM::SemanticLayer::Provider::Generic qw(io_relation);
use FHEM::SemanticLayer::Provider::EnOcean qw(enocean_point enocean_relations);
our @EXPORT_OK = qw(analyze_inventory);

# Opt-in profile for the inspected Matter fork revision; see docs/evidence.md.
my %matter = (
    temperature => ['temperature', '°C'],
    humidity    => ['relativeHumidity', '%'],
    pressure    => ['pressure', 'hPa'],
);

sub analyze_inventory {
    my ($input, %options) = @_;
    die "Expected jsonlist2 Results array\n"
        unless ref($input) eq 'HASH' && ref($input->{Results}) eq 'ARRAY';
    my $profile = $options{profile} // 'none';
    my %enabled;
    if ($profile ne 'none') {
        for my $item (split /,/, $profile, -1) {
            die "Unknown or duplicate profile: $item\n"
                unless ($item eq 'matter-fork' || $item eq 'enocean') && !$enabled{$item}++;
        }
        die "Empty profile\n" unless keys %enabled;
    }
    if (exists $input->{totalResultsReturned}) {
        die "Inconsistent result count\n" unless defined $input->{totalResultsReturned}
            && $input->{totalResultsReturned} =~ /\A[0-9]+\z/
            && $input->{totalResultsReturned} == @{$input->{Results}};
    }
    my @devices;
    my %seen;
    my %io_references;
    my %reading_names;
    my %counts = (devices => 0, readings => 0, classifiedReadings => 0,
                  unresolvedReadings => 0, devicesWithClassifiedReadings => 0);
    for my $device (@{$input->{Results}}) {
        die "Invalid device entry\n" unless ref($device) eq 'HASH'
            && defined $device->{Name} && !ref($device->{Name}) && length $device->{Name};
        my $name = $device->{Name};
        die "Duplicate device name\n" if $seen{$name}++;
        for my $key (qw(Internals Attributes Readings)) {
            die "Invalid $key in device $name\n" if exists $device->{$key} && ref($device->{$key}) ne 'HASH';
        }
        my $internals = $device->{Internals} // {};
        my $attributes = $device->{Attributes} // {};
        my $readings = $device->{Readings} // {};
        my $entry = {name => $name, attributes => {}, points => []};
        $entry->{type} = $internals->{TYPE} if defined $internals->{TYPE} && !ref($internals->{TYPE});
        for my $key (qw(room group alias subType model eep manufID gwCmd devMode temperatureRefDev setpointTempRefDev genericDeviceType disable)) {
            $entry->{attributes}{$key} = $attributes->{$key}
                if defined $attributes->{$key} && !ref($attributes->{$key});
        }
        $io_references{$name} = $internals;
        $reading_names{$name} = $readings;
        my $classified = 0;
        for my $reading (sort keys %$readings) {
            my $point = {reading => $reading, status => 'unresolved'};
            if ($enabled{'matter-fork'} && ($entry->{type} // '') eq 'MATTERDevice'
                    && exists $matter{$reading}) {
                my ($property, $unit) = @{$matter{$reading}};
                $point = {reading => $reading, status => 'partial', property => $property,
                          unit => $unit, role => 'measurement', source => 'matter-fork'};
            } elsif ($enabled{enocean}) {
                $point = enocean_point($entry, $reading) // $point;
            }
            ++$classified if $point->{status} eq 'partial';
            push @{$entry->{points}}, $point;
            ++$counts{readings};
        }
        ++$counts{devices};
        $counts{classifiedReadings} += $classified;
        ++$counts{devicesWithClassifiedReadings} if $classified;
        push @devices, $entry;
    }
    $counts{resolvedRelations} = 0;
    $counts{unresolvedRelations} = 0;
    for my $entry (@devices) {
        my $relation = io_relation($io_references{$entry->{name}}, \%seen);
        $entry->{relations} = $relation ? [$relation] : [];
        push @{$entry->{relations}}, enocean_relations($entry, \%reading_names) if $enabled{enocean};
        for my $relation (@{$entry->{relations}}) {
            ++$counts{$relation->{status} eq 'resolved' ? 'resolvedRelations' : 'unresolvedRelations'};
        }
    }
    $counts{unresolvedReadings} = $counts{readings} - $counts{classifiedReadings};
    return {schemaVersion => 1, profile => $profile, coverage => \%counts,
            devices => [sort { $a->{name} cmp $b->{name} } @devices]};
}
1;
