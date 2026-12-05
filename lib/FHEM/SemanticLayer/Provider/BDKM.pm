# SPDX-License-Identifier: GPL-2.0-or-later
package FHEM::SemanticLayer::Provider::BDKM;
use strict;
use warnings;
use Exporter 'import';
our @EXPORT_OK = qw(bdkm_points);

# Resource semantics from 79_BDKM.pm, see docs/evidence.md.
# Use the module's effective mapping and gateway-reported unit, not aliases.
my %resources = (
    '/system/appliance/actualSupplyTemperature' => ['temperature','heatSourceSupply','measurement'],
    '/system/sensors/temperatures/return' => ['temperature','heatingReturn','measurement'],
    '/system/sensors/temperatures/supply_t1' => ['temperature','heatingSupply','measurement'],
    '/system/sensors/temperatures/supply_t1_setpoint' => ['temperature','heatingSupply','setpoint'],
    '/system/sensors/temperatures/outdoor_t1' => ['temperature','outdoorAir','measurement'],
);

sub resource {
    my ($id) = @_;
    return $resources{$id} if exists $resources{$id};
    if ($id =~ m{\A/dhwCircuits/dhw[0-9]+/(actualTemp|currentSetpoint|temperatureLevels/high|operationMode|status)\z}) {
        my $field = $1;
        return ['temperature','domesticHotWater', 'measurement'] if $field eq 'actualTemp';
        return ['temperature','domesticHotWater', 'setpoint'] if $field eq 'currentSetpoint' || $field eq 'temperatureLevels/high';
        return [$field eq 'operationMode' ? 'operationMode' : 'operatingStatus', 'domesticHotWater','state'];
    }
    if ($id =~ m{\A/heatingCircuits/hc[0-9]+/(actualSupplyTemperature|currentRoomSetpoint|manualRoomSetpoint|temporaryRoomSetpoint|operationMode|status)\z}) {
        my $field = $1;
        return ['temperature','heatingSupply','measurement'] if $field eq 'actualSupplyTemperature';
        return ['temperature','roomAir','setpoint'] if $field =~ /RoomSetpoint\z/;
        return [$field eq 'operationMode' ? 'operationMode' : 'operatingStatus','heatingCircuit','state'];
    }
    return;
}

sub bdkm_points {
    my ($internals, $readings) = @_;
    return {} unless ($internals->{TYPE} // '') eq 'BDKM';
    my ($aliases, $ids) = @{$internals}{qw(REALTOUSER IDS)};
    return {} unless ref($aliases) eq 'HASH' && ref($ids) eq 'HASH';

    # The module updates readings under REALTOUSER{id}, falling back to id.
    # Include configured aliases for not-yet-discovered resources when
    # detecting collisions. Never interpret malformed mapping entries.
    my %all_ids = map { $_ => 1 } (keys %$ids, keys %$aliases);
    my %by_reading;
    for my $id (keys %all_ids) {
        my $alias = $aliases->{$id};
        return {} if defined $alias && (ref($alias) || !length($alias));
        push @{$by_reading{defined($alias) ? $alias : $id}}, $id;
    }
    my %points;
    for my $reading (keys %by_reading) {
        next unless exists $readings->{$reading} && @{$by_reading{$reading}} == 1;
        my $id = $by_reading{$reading}[0];
        my $meta = $ids->{$id};
        next unless ref($meta) eq 'HASH';
        my $spec = resource($id) or next;
        my ($property,$subject,$role) = @$spec;
        my $point = {reading => $reading, property => $property,
            subject => $subject, role => $role, source => 'bdkm',
            sourceResource => $id, status => 'partial'};
        my $unit = $meta->{UNIT};
        $point->{unit} = $unit if defined $unit && !ref($unit) && length($unit);
        $points{$reading} = $point;
    }
    return \%points;
}
1;
