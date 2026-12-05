# SPDX-License-Identifier: GPL-2.0-or-later
use strict;
use warnings;
use Test::More;
use JSON::PP;
use FHEM::SemanticLayer::Engine qw(analyze_inventory);

my $input = {Results => [
    {Name => 'Actuator', Internals => {TYPE => 'EnOcean', IODev => 'Bridge'},
     Attributes => {eep => 'A5-20-01', subType => 'hvac.01',
                    temperatureRefDev => 'Sensor', setpointTempRefDev => 'Proxy'},
     Readings => {temperature => {}, roomTemp => {}, setpointTemp => {}}},
    {Name => 'Missing', Internals => {TYPE => 'EnOcean'},
     Attributes => {temperatureRefDev => 'Absent', setpointTempRefDev => 'Sensor'}},
    {Name => 'Empty', Internals => {TYPE => 'EnOcean'},
     Attributes => {temperatureRefDev => '', setpointTempRefDev => []}},
    {Name => 'Other', Internals => {TYPE => 'dummy'},
     Attributes => {temperatureRefDev => 'Sensor'}},
    {Name => 'Sensor', Internals => {TYPE => 'dummy'}, Readings => {temperature => {}}},
    {Name => 'Proxy', Internals => {TYPE => 'readingsProxy'}, Readings => {setpointTemp => {}}},
    {Name => 'Bridge', Internals => {TYPE => 'TCM'}},
    {Name => 'Self', Internals => {TYPE => 'EnOcean'},
     Attributes => {temperatureRefDev => 'Self'}, Readings => {temperature => {}}},
]};
my $before = JSON::PP->new->canonical->encode($input);
my $plain = analyze_inventory($input);
is($plain->{coverage}{resolvedRelations}, 1, 'Only generic IODev without profile');
is($plain->{coverage}{unresolvedRelations}, 0, 'No EnOcean relations without profile');
my $result = analyze_inventory($input, profile => 'enocean');
my %devices = map {$_->{name} => $_} @{$result->{devices}};
is($result->{coverage}{resolvedRelations}, 4, 'Resolved references including IODev and self');
is($result->{coverage}{unresolvedRelations}, 2, 'Missing device and missing reading counted');
is_deeply($devices{Actuator}{relations}, [
    {type => 'ioDevice', target => 'Bridge', source => 'Internals.IODev', status => 'resolved'},
    {type => 'temperatureReference', target => 'Sensor', targetReading => 'temperature',
     source => 'Attributes.temperatureRefDev', status => 'resolved'},
    {type => 'temperatureSetpointReference', target => 'Proxy', targetReading => 'setpointTemp',
     source => 'Attributes.setpointTempRefDev', status => 'resolved'},
], 'Exact configured references with reading targets and provenance');
is($devices{Missing}{relations}[0]{reason}, 'missingDevice', 'Absent device');
is($devices{Missing}{relations}[1]{reason}, 'missingReading', 'Present device without required reading');
is_deeply($devices{Other}{relations}, [], 'No EnOcean semantics on dummy');
is_deeply($devices{Empty}{relations}, [], 'Empty and non-scalar attributes ignored');
is($devices{Self}{relations}[0]{target}, 'Self', 'Self reference preserved without following it');
my %points = map {$_->{reading} => $_} @{$devices{Actuator}{points}};
is($points{temperature}{originHint}, 'configuredReference', 'Configured input for control temperature');
is($points{roomTemp}{originHint}, 'actuatorSensor', 'Actuator sensor field');
ok(!exists $points{setpointTemp}{originHint}, 'No unconditional setpoint copy asserted');
is($points{temperature}{role}, 'measurement', 'Measurement role preserved');
ok(!exists $points{temperature}{subject}, 'Physical subject not inferred');
my $no_reference = analyze_inventory({Results => [{Name => 'Actuator', Internals => {TYPE => 'EnOcean'},
    Attributes => {eep => 'A5-20-01', subType => 'hvac.01'}, Readings => {temperature => {}}}]}, profile => 'enocean');
ok(!exists $no_reference->{devices}[0]{points}[0]{originHint}, 'Missing configuration does not prove local origin');
is(JSON::PP->new->canonical->encode($input), $before, 'Input unchanged');
done_testing;
