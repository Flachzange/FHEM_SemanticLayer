# SPDX-License-Identifier: GPL-2.0-or-later
use strict;
use warnings;
use utf8;
use Test::More;
use JSON::PP;
use FHEM::SemanticLayer::Engine qw(analyze_inventory);

sub device {
    my ($name, $eep, $subtype, $io, @readings) = @_;
    return {Name => $name, Internals => {TYPE => 'EnOcean', IODev => $io},
            Attributes => {eep => $eep, subType => $subtype},
            Readings => {map {$_ => {}} @readings}};
}
my $input = {Results => [
    device('ContactA', 'D5-00-01', 'contact', 'Bridge', 'state', 'temperature'),
    device('ContactB', 'D5-00-01', 'switch', 'Missing', 'state'),
    device('ColdStorage', 'A5-04-02', 'tempHumiSensor.02', 'Bridge', 'temperature', 'humidity'),
    device('SensorA', 'A5-07-01', 'occupSensor.01', 'Bridge', 'motion', 'current', 'voltage', 'state'),
    device('SensorB', 'A5-08-01', 'lightTempOccupSensor.01', 'Bridge', 'presence', 'brightness'),
    device('Controller', 'A5-10-06', 'roomSensorControl.05', 'Bridge', 'temperature', 'setpointTemp'),
    device('Gateway', 'A5-38-08', 'gateway', 'Bridge', 'state'),
    {Name => 'Bridge', Internals => {TYPE => 'TCM', IODev => 'Bridge'}, Readings => {}},
    {Name => 'Other', Internals => {TYPE => 'dummy'}, Attributes => {eep => 'D5-00-01', subType => 'contact'}, Readings => {state => {}}},
    {Name => 'MatterA', Internals => {TYPE => 'MATTERDevice'}, Readings => {temperature => {}}},
]};
my $before = JSON::PP->new->canonical->encode($input);
my $plain = analyze_inventory($input);
is($plain->{coverage}{classifiedReadings}, 0, 'Protocol profile opt-in');
is($plain->{coverage}{resolvedRelations}, 7, 'IODev edges include self reference');
is($plain->{coverage}{unresolvedRelations}, 1, 'Missing target preserved as unresolved');
my $result = analyze_inventory($input, profile => 'matter-fork,enocean');
my %devices = map {$_->{name} => $_} @{$result->{devices}};
sub point {
    my ($name, $reading) = @_;
    return (grep {$_->{reading} eq $reading} @{$devices{$name}{points}})[0];
}
is(point('ContactA','state')->{property}, 'contactState', 'Contact not assumed to be window');
ok(!exists point('ContactA','state')->{subject}, 'No observed subject invented');
is(point('ContactA','temperature')->{status}, 'unresolved', 'No reading-name fallback');
is(point('ContactB','state')->{status}, 'unresolved', 'EEP/subType conflict');
is(point('Other','state')->{status}, 'unresolved', 'Module type required');
is(point('ColdStorage','temperature')->{unit}, '°C', 'Temperature unit');
ok(!exists point('ColdStorage','temperature')->{subject}, 'Cold storage not inferred from name');
is(point('ColdStorage','humidity')->{property}, 'relativeHumidity', 'Humidity property');
is(point('SensorA','current')->{unit}, 'µA', 'Solar panel current unit');
is(point('SensorA','motion')->{role}, 'state', 'Motion is state');
is(point('SensorA','state')->{status}, 'unresolved', 'Presentation state not automatically mapped');
is(point('SensorB','presence')->{status}, 'unresolved', 'Occupancy button not assumed to measure presence');
is(point('SensorB','brightness')->{unit}, 'lx', 'Illuminance unit');
is(point('Controller','setpointTemp')->{role}, 'setpoint', 'Setpoint differs from actual temperature');
is(point('Gateway','state')->{status}, 'unresolved', 'Gateway command mode unknown');
is(point('MatterA','temperature')->{unit}, '°C', 'Both opt-in profiles work');
is_deeply($devices{ContactA}{relations}, [{type => 'ioDevice', target => 'Bridge', source => 'Internals.IODev', status => 'resolved'}], 'Resolved source reference');
is($devices{ContactB}{relations}[0]{status}, 'unresolved', 'Missing target');
is($devices{Bridge}{relations}[0]{target}, 'Bridge', 'Self reference faithfully retained');
is($result->{coverage}{classifiedReadings}, 10, 'Combined classified count');
is(JSON::PP->new->canonical->encode($input), $before, 'Input unchanged');
for my $bad ('', 'none,enocean', 'enocean,enocean', 'enocean,', 'typo') {
    ok(!eval { analyze_inventory($input, profile => $bad); 1 }, 'Invalid profile rejected');
}
for my $case (
    ['F6-10-00', 'windowHandle', 'state', 'handlePosition'],
    ['F6-02-01', 'switch', 'buttons', 'buttonState'],
    ['A5-04-03', 'tempHumiSensor.03', 'humidity', 'relativeHumidity'],
    ['A5-02-05', 'tempSensor.05', 'temperature', 'temperature'],
    ['A5-06-01', 'lightSensor.01', 'brightness', 'illuminance'],
    ['A5-10-12', 'roomSensorControl.01', 'humidity', 'relativeHumidity'],
) {
    my ($eep, $subtype, $reading, $property) = @$case;
    my $single = analyze_inventory({Results => [device('Example', $eep, $subtype, undef, $reading)]}, profile => 'enocean');
    is($single->{devices}[0]{points}[0]{property}, $property, "Profile $eep");
}
done_testing;
