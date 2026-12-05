# SPDX-License-Identifier: GPL-2.0-or-later
package FHEM::SemanticLayer::Adapter;
use strict;
use warnings;
use Exporter 'import';
use FHEM::SemanticLayer::Engine qw(metadata_attributes);
our @EXPORT_OK = qw(build_snapshot);

# Called in the FHEMWEB child. Copy only metadata consumed by the engine.
# No FHEM callbacks, values, timestamps, arbitrary hash references or DEF.
sub build_snapshot {
    my ($defs, $attr, $names) = @_;
    my @results;
    for my $name (@$names) {
        my $h = $defs->{$name};
        my $type = $h->{TYPE} // '';
        my %internals = map { $_ => '' } grep { defined($h->{$_}) && !ref($h->{$_}) } keys %$h;
        $internals{TYPE} = $type;
        delete $internals{IODev};
        my $io = $h->{IODev};
        $internals{IODev} = $io->{NAME}
            if ref($io) eq 'HASH' && defined($io->{NAME}) && !ref($io->{NAME});
        my $a = $attr->{$name} // {};
        my %attributes = map { $_ => $a->{$_} }
            grep { defined($a->{$_}) && !ref($a->{$_}) } metadata_attributes();
        my $r = $h->{READINGS} // {};
        my %readings = map { $_ => {} } grep { !/^\./ } keys %$r;
        if ($type eq 'MATTERDevice') {
            my $source = $r->{'.matterReadingSources'};
            $readings{'.matterReadingSources'} = {Value => $source->{VAL}}
                if ref($source) eq 'HASH' && defined($source->{VAL}) && !ref($source->{VAL});
        } elsif ($type eq 'BDKM') {
            if (ref($h->{REALTOUSER}) eq 'HASH') {
                $internals{REALTOUSER} = {%{$h->{REALTOUSER}}};
            }
            if (ref($h->{IDS}) eq 'HASH') {
                my %ids;
                for my $id (keys %{$h->{IDS}}) {
                    my $meta = $h->{IDS}{$id};
                    next unless ref($meta) eq 'HASH';
                    $ids{$id} = {};
                    $ids{$id}{UNIT} = $meta->{UNIT}
                        if defined($meta->{UNIT}) && !ref($meta->{UNIT});
                }
                $internals{IDS} = \%ids;
            }
        } elsif ($type eq 'DOIF') {
            for my $key (qw(readings internals trigger)) {
                my $map = $h->{$key};
                $internals{$key} = {all => $map->{all}}
                    if ref($map) eq 'HASH' && defined($map->{all}) && !ref($map->{all});
            }
        }
        push @results, {Name => $name, Internals => \%internals,
            Attributes => \%attributes, Readings => \%readings};
    }
    return {Results => \@results, totalResultsReturned => scalar @results};
}
1;
