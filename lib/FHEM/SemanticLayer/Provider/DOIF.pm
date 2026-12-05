# SPDX-License-Identifier: GPL-2.0-or-later
package FHEM::SemanticLayer::Provider::DOIF;
use strict;
use warnings;
use Exporter 'import';
our @EXPORT_OK = qw(doif_metadata);

sub doif_metadata {
    my ($entry, $internals, $reading_names, $all_internals) = @_;
    my (@relations, @hints);
    return (\@relations, \@hints) unless ($entry->{type} // '') eq 'DOIF';

    # The current module's parsed condition-reference lists. These do not
    # enumerate all Perl, regex, timer or non-triggering dependencies.
    for my $spec (['readings','doifConditionReading','reading'],
                  ['internals','doifConditionInternal','internal'],
                  ['trigger','doifConditionDevice','device']) {
        my ($key,$type,$kind) = @$spec;
        my $map = $internals->{$key};
        next unless ref($map) eq 'HASH' && defined($map->{all}) && !ref($map->{all});
        my %seen;
        for my $item (split /\s+/, $map->{all}) {
            next unless length($item) && !$seen{$item}++;
            my ($target,$field) = split /:/, $item, 2;
            next unless defined($target) && length($target);
            next if $kind eq 'device' ? defined($field) : (!defined($field) || !length($field));
            my $r = {type=>$type, target=>$target, source=>"Internals.$key.all", status=>'resolved'};
            $r->{targetReading} = $field if $kind eq 'reading';
            $r->{targetInternal} = $field if $kind eq 'internal';
            if ($target eq '$DEVICE') {
                $r->{status} = 'unresolved';
                $r->{reason} = 'dynamicTarget';
            } elsif (!exists $reading_names->{$target}) {
                $r->{status} = 'unresolved';
                $r->{reason} = 'missingDevice';
            } elsif ($kind eq 'reading' && !exists $reading_names->{$target}{$field}) {
                $r->{status} = 'unresolved';
                $r->{reason} = 'missingReading';
            } elsif ($kind eq 'internal' && !exists $all_internals->{$target}{$field}) {
                $r->{status} = 'unresolved';
                $r->{reason} = 'internalNotInSnapshot';
            }
            push @relations, $r;
        }
    }

    # Cached e_Device_field readings are historical evidence, not current
    # configuration. Try every underscore split (names may contain underscores).
    # Never choose between multiple candidates or promote hints to relations.
    for my $point (@{$entry->{points}}) {
        my $name = $point->{reading};
        next unless $name =~ /\Ae_(.+)\z/;
        my $suffix = $1;
        my @candidates;
        while ($suffix =~ /_/g) {
            my $split = pos($suffix) - 1;
            my $target = substr($suffix, 0, $split);
            my $field = substr($suffix, $split + 1);
            next unless length($field) && exists $reading_names->{$target};
            push @candidates, {target=>$target, kind=>'reading', field=>$field}
                if exists $reading_names->{$target}{$field};
            push @candidates, {target=>$target, kind=>'internal', field=>$field}
                if exists $all_internals->{$target}{$field};
            push @candidates, {target=>$target, kind=>'possibleStateInternal', field=>$field}
                if $field eq 'STATE' && !exists $all_internals->{$target}{$field};
            push @candidates, {target=>$target, kind=>'events'}
                if $field eq 'events';
        }
        push @hints, {sourceReading=>$name, type=>'doifCachedReference',
            status=>@candidates == 1 ? 'uniqueCandidate' : @candidates ? 'ambiguous' : 'unmatched',
            candidates=>\@candidates};
    }
    return (\@relations, \@hints);
}
1;
