# SPDX-License-Identifier: GPL-2.0-or-later
package FHEM::SemanticLayer::Provider::EnOcean;
use strict;
use warnings;
use utf8;
use Exporter 'import';
our @EXPORT_OK = qw(enocean_point enocean_relations);

# Exact EEP/subType combinations from the inspected FHEM module.
# Properties describe the protocol field, not its physical installation.
my $temperature = ['temperature', 'measurement', '°C'];
my $humidity = ['relativeHumidity', 'measurement', '%'];
my $voltage = ['voltage', 'measurement', 'V'];
my $motion = ['motion', 'state'];
my $brightness = ['illuminance', 'measurement', 'lx'];
my %profiles = (
    'D5-00-01' => ['contact', {state => ['contactState', 'state']}],
    'F6-10-00' => ['windowHandle', {state => ['handlePosition', 'state']}],
    'F6-02-01' => ['switch', {buttons => ['buttonState', 'state']}],
    'A5-07-01' => ['occupSensor.01', {
        motion => $motion, voltage => $voltage,
        current => ['solarPanelCurrent', 'measurement', 'µA'],
        battery => ['batteryState', 'state'],
    }],
    'A5-08-01' => ['lightTempOccupSensor.01', {
        motion => $motion, brightness => $brightness, voltage => $voltage,
        temperature => $temperature,
    }],
    'A5-04-02' => ['tempHumiSensor.02', {temperature => $temperature, humidity => $humidity}],
    'A5-04-03' => ['tempHumiSensor.03', {temperature => $temperature, humidity => $humidity}],
    'A5-02-05' => ['tempSensor.05', {temperature => $temperature}],
    'A5-06-01' => ['lightSensor.01', {brightness => $brightness, voltage => $voltage}],
    'A5-10-06' => ['roomSensorControl.05', {
        temperature => $temperature, setpointTemp => ['temperature', 'setpoint', '°C'],
    }],
    'A5-10-12' => ['roomSensorControl.01', {temperature => $temperature, humidity => $humidity}],
    'A5-20-01' => ['hvac.01', {
        roomTemp => $temperature, temperature => $temperature,
        setpointTemp => ['temperature', 'setpoint', '°C'],
        setpointTempSet => ['temperature', 'setpoint', '°C'],
        setpoint => ['valveSetpoint', 'state', '%'],
        setpointSet => ['valveSetpoint', 'setpoint', '%'],
        setpointCalc => ['valveSetpoint', 'setpoint', '%'],
        actuatorState => ['actuatorState', 'state'],
        battery => ['batteryState', 'state'],
        cover => ['actuatorCoverState', 'state'],
        energyInput => ['energyInputState', 'state'],
        energyStorage => ['energyStorageState', 'state'],
        maintenanceMode => ['maintenanceMode', 'state'],
        operationMode => ['operationMode', 'state'],
        selfCtrl => ['selfControlState', 'state'],
        pidState => ['pidState', 'state'],
        wakeUpCycle => ['wakeUpInterval', 'setpoint', 's'],
        window => ['windowSignal', 'state'],
    }],
);

# These gateway variants have different meanings for state. No mode fallback.
my %gateway_common = (
    state => ['switchState', 'state'],
    block => ['commandLockState', 'state'],
);
my %gateway = (
    switching => {%gateway_common, executeTime => ['executionInterval', 'setpoint', 's']},
    dimming => {%gateway_common,
        dim => ['dimmingLevel', 'state', '%'],
        dimValueLast => ['lastDimmingLevel', 'state', '%'],
        dimValueStored => ['storedDimmingLevel', 'setpoint', '%'],
    },
);
my %shutter = (
    position => ['closureLevel', 'state', '%'],
    anglePos => ['slatAngle', 'state', '°'],
    endPosition => ['shutterEndPosition', 'state'],
    state => ['shutterState', 'state'],
);

sub enocean_point {
    my ($entry, $reading) = @_;
    return unless ($entry->{type} // '') eq 'EnOcean';
    my $attrs = $entry->{attributes};
    my $eep = $attrs->{eep} // '';
    my $subtype = $attrs->{subType} // '';
    my $spec;
    if ($eep eq 'A5-38-08' && $subtype eq 'gateway') {
        my $mode = $gateway{$attrs->{gwCmd} // ''} or return;
        $spec = $mode->{$reading};
    } elsif ($eep eq 'A5-3F-7F' && $subtype eq 'manufProfile') {
        my $model = $attrs->{model} // '';
        return unless $model eq 'Eltako_TF' || $model eq 'Eltako_FSB_ACK';
        # These model defaults in 10_EnOcean.pm select manufacturer 00D.
        # An explicit contradictory manufacturer must not be ignored.
        return if exists $attrs->{manufID} && $attrs->{manufID} ne '00D';
        $spec = $shutter{$reading};
    } else {
        my $profile = $profiles{$eep} or return;
        return unless $subtype eq $profile->[0];
        $spec = $profile->[1]{$reading};
    }
    return unless $spec;
    my ($property, $role, $unit) = @$spec;
    my $point = {reading => $reading, status => 'partial', property => $property,
                 role => $role, source => 'enocean', sourceProfile => $eep};
    $point->{unit} = $unit if defined $unit;
    if ($eep eq 'A5-20-01' && $subtype eq 'hvac.01') {
        $point->{originHint} = 'actuatorSensor' if $reading eq 'roomTemp';
        $point->{originHint} = 'configuredReference' if $reading eq 'temperature'
            && length($attrs->{temperatureRefDev} // '');
    }
    return $point;
}

sub enocean_relations {
    my ($entry, $reading_names) = @_;
    return () unless ($entry->{type} // '') eq 'EnOcean';
    my @relations;
    for my $spec (['temperatureRefDev', 'temperatureReference', 'temperature'],
                  ['setpointTempRefDev', 'temperatureSetpointReference', 'setpointTemp']) {
        my ($attribute, $type, $reading) = @$spec;
        my $target = $entry->{attributes}{$attribute};
        next unless defined $target && length $target;
        my $relation = {type => $type, target => $target, targetReading => $reading,
                        source => "Attributes.$attribute", status => 'resolved'};
        if (!exists $reading_names->{$target}) {
            $relation->{status} = 'unresolved';
            $relation->{reason} = 'missingDevice';
        } elsif (!exists $reading_names->{$target}{$reading}) {
            $relation->{status} = 'unresolved';
            $relation->{reason} = 'missingReading';
        }
        push @relations, $relation;
    }
    return @relations;
}
1;
