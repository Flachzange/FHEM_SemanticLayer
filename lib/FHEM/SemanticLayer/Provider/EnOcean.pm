# SPDX-License-Identifier: GPL-2.0-or-later
package FHEM::SemanticLayer::Provider::EnOcean;
use strict;
use warnings;
use utf8;
use Exporter 'import';
our @EXPORT_OK = qw(enocean_point);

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
);

sub enocean_point {
    my ($entry, $reading) = @_;
    return unless ($entry->{type} // '') eq 'EnOcean';
    my $attrs = $entry->{attributes};
    my $eep = $attrs->{eep} // '';
    my $profile = $profiles{$eep} or return;
    return unless ($attrs->{subType} // '') eq $profile->[0];
    my $spec = $profile->[1]{$reading} or return;
    my ($property, $role, $unit) = @$spec;
    my $point = {reading => $reading, status => 'partial', property => $property,
                 role => $role, source => 'enocean', sourceProfile => $eep};
    $point->{unit} = $unit if defined $unit;
    return $point;
}
1;
