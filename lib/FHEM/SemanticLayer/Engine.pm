# SPDX-License-Identifier: GPL-2.0-or-later
package FHEM::SemanticLayer::Engine;
use strict;
use warnings;
use utf8;
use Exporter 'import';
use FHEM::SemanticLayer::Provider::Generic qw(io_relation);
use FHEM::SemanticLayer::Provider::EnOcean qw(enocean_point enocean_relations);
use FHEM::SemanticLayer::Provider::Matter qw(matter_point);
use FHEM::SemanticLayer::Provider::BDKM qw(bdkm_points);
use FHEM::SemanticLayer::Provider::DOIF qw(doif_metadata);
our @EXPORT_OK = qw(analyze_inventory metadata_attributes search_inventory);

sub metadata_attributes {
    return qw(room group alias subType model eep manufID gwCmd devMode temperatureRefDev setpointTempRefDev genericDeviceType disable);
}

sub analyze_inventory {
    my ($input, %options) = @_;
    die "Expected jsonlist2 Results array\n"
        unless ref($input) eq 'HASH' && ref($input->{Results}) eq 'ARRAY';
    my $profile = $options{profile} // 'none';
    my %enabled;
    if ($profile ne 'none') {
        for my $item (split /,/, $profile, -1) {
            die "Unknown or duplicate profile: $item\n"
                unless ($item eq 'matter-fork' || $item eq 'enocean' || $item eq 'bdkm' || $item eq 'doif') && !$enabled{$item}++;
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
        for my $key (metadata_attributes()) {
            $entry->{attributes}{$key} = $attributes->{$key}
                if defined $attributes->{$key} && !ref($attributes->{$key});
        }
        # Runtime mapping and unit metadata are input-only.
        my $bdkm = $enabled{bdkm} ? bdkm_points($internals, $readings) : {};
        $io_references{$name} = $internals;
        $reading_names{$name} = $readings;
        my $classified = 0;
        for my $reading (sort keys %$readings) {
            next if ($entry->{type} // '') eq 'MATTERDevice' && $reading eq '.matterReadingSources';
            my $point = {reading => $reading, status => 'unresolved'};
            if ($enabled{'matter-fork'} && ($entry->{type} // '') eq 'MATTERDevice') {
                $point = matter_point($entry, $reading, $readings) // $point;
            } elsif ($enabled{bdkm} && ($entry->{type} // '') eq 'BDKM') {
                $point = $bdkm->{$reading} // $point;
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
        if ($enabled{doif} && ($entry->{type} // '') eq 'DOIF') {
            my ($relations, $hints) = doif_metadata($entry, $io_references{$entry->{name}},
                                                   \%reading_names, \%io_references);
            push @{$entry->{relations}}, @$relations;
            $entry->{referenceHints} = $hints;
        }
        for my $relation (@{$entry->{relations}}) {
            ++$counts{$relation->{status} eq 'resolved' ? 'resolvedRelations' : 'unresolvedRelations'};
        }
    }
    $counts{unresolvedReadings} = $counts{readings} - $counts{classifiedReadings};
    return {schemaVersion => 1, profile => $profile, coverage => \%counts,
            devices => [sort { $a->{name} cmp $b->{name} } @devices]};
}
# Exact semantic selectors, not a second natural-language search engine.
# Return only matched points with device identity and context.
sub search_inventory {
    my ($inventory, $filters) = @_;
    my %allowed = map { $_ => 1 } qw(property subject role type room offset limit);
    die "Unknown search filter\n" if grep { !$allowed{$_} } keys %$filters;
    die "Search requires property, subject or role\n"
        unless grep { exists $filters->{$_} } qw(property subject role);
    for my $key (qw(property subject role type room)) {
        next unless exists $filters->{$key};
        die "Invalid search filter\n" unless defined($filters->{$key})
            && !ref($filters->{$key}) && length($filters->{$key}) && length($filters->{$key}) <= 128;
    }
    my $offset = $filters->{offset} // 0;
    my $limit = $filters->{limit} // 25;
    die "Invalid search offset or limit\n"
        unless $offset =~ /\A[0-9]{1,9}\z/ && $limit =~ /\A[0-9]{1,2}\z/
            && $limit >= 1 && $limit <= 50;
    my @matches;
    my $total = 0;
    for my $device (@{$inventory->{devices}}) {
        next if exists($filters->{type}) && ($device->{type} // '') ne $filters->{type};
        if (exists $filters->{room}) {
            next unless grep { $_ eq $filters->{room} }
                map { s/^\s+|\s+$//gr } split /,/, ($device->{attributes}{room} // '');
        }
        for my $point (@{$device->{points}}) {
            next unless $point->{status} eq 'partial';
            next if grep { exists($filters->{$_}) && ($point->{$_} // '') ne $filters->{$_} }
                qw(property subject role);
            if ($total >= $offset && @matches < $limit) {
                push @matches, {device => $device->{name}, type => $device->{type},
                    attributes => $device->{attributes}, point => $point};
            }
            ++$total;
        }
    }
    my $response = {schemaVersion => $inventory->{schemaVersion}, profile => $inventory->{profile},
        totalMatches => $total, offset => 0+$offset, limit => 0+$limit,
        returned => scalar(@matches), matches => \@matches};
    $response->{nextOffset} = $offset + @matches if $offset + @matches < $total;
    return $response;
}
1;
