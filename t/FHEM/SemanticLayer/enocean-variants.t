# SPDX-License-Identifier: GPL-2.0-or-later
use strict;
use warnings;
use utf8;
use Test::More;
use FHEM::SemanticLayer::Engine qw(analyze_inventory);

sub points {
    my ($eep, $subtype, $attrs, @names) = @_;
    my $result = analyze_inventory({Results => [{
        Name => 'Synthetic', Internals => {TYPE => 'EnOcean'},
        Attributes => {eep => $eep, subType => $subtype, %$attrs},
        Readings => {map {$_ => {}} @names}
    }]}, profile => 'enocean');
    return {map {$_->{reading} => $_} @{$result->{devices}[0]{points}}};
}

my $hvac = points('A5-20-01', 'hvac.01', {},
    qw(roomTemp temperature setpointTemp setpointTempSet setpoint setpointSet setpointCalc
       actuatorState battery cover energyInput energyStorage maintenanceMode operationMode
       selfCtrl pidState wakeUpCycle window delta p_p wakeUpCycleActual));
is($hvac->{roomTemp}{unit}, '°C', 'Actuator temperature unit');
is($hvac->{temperature}{role}, 'measurement', 'Control temperature');
ok(!exists $hvac->{temperature}{subject}, 'No physical source asserted');
is($hvac->{setpointTemp}{role}, 'setpoint', 'Temperature target');
is($hvac->{setpointTempSet}{unit}, '°C', 'Requested temperature target');
is($hvac->{setpoint}{role}, 'state', 'Reported valve setpoint');
is($hvac->{setpointSet}{unit}, '%', 'Valve target percent');
is($hvac->{setpointCalc}{property}, 'valveSetpoint', 'Calculated valve target');
is($hvac->{wakeUpCycle}{unit}, 's', 'Wake-up interval');
is($hvac->{window}{property}, 'windowSignal', 'Actuator signal, not physical contact');
is($hvac->{cover}{property}, 'actuatorCoverState', 'Actuator cover, not window');
for my $name (qw(actuatorState battery energyInput energyStorage maintenanceMode operationMode selfCtrl pidState)) {
    is($hvac->{$name}{status}, 'partial', "$name classified");
}
for my $name (qw(delta p_p wakeUpCycleActual)) {
    is($hvac->{$name}{status}, 'unresolved', "$name not guessed");
}

my $switch = points('A5-38-08', 'gateway', {gwCmd => 'switching'},
    qw(state block executeTime dim));
is($switch->{state}{property}, 'switchState', 'Explicit switching');
is($switch->{executeTime}{unit}, 's', 'Switch execution interval');
is($switch->{dim}{status}, 'unresolved', 'No dimming in switching mode');
my $dim = points('A5-38-08', 'gateway', {gwCmd => 'dimming'},
    qw(state dim dimValueLast dimValueStored rampTime));
is($dim->{dim}{unit}, '%', 'Explicit dimming');
is($dim->{dimValueLast}{property}, 'lastDimmingLevel', 'Last reported level');
is($dim->{dimValueStored}{role}, 'setpoint', 'Stored command level');
is($dim->{rampTime}{status}, 'unresolved', 'Vendor-specific ramp encoding');
for my $attrs ({}, {model => 'Eltako_TF'}, {gwCmd => 'setpointBasic'}) {
    my $unknown = points('A5-38-08', 'gateway', $attrs, qw(state dim));
    is($unknown->{state}{status}, 'unresolved', 'No switch assumption');
    is($unknown->{dim}{status}, 'unresolved', 'No mode inference from reading');
}
for my $model (qw(Eltako_TF Eltako_FSB_ACK)) {
    my $shutter = points('A5-3F-7F', 'manufProfile', {model => $model},
        qw(position anglePos endPosition state));
    is($shutter->{position}{property}, 'closureLevel', 'Closure direction');
    is($shutter->{position}{role}, 'state', 'Position not a direct measurement');
    is($shutter->{anglePos}{unit}, '°', 'Slat angle');
    is($shutter->{endPosition}{property}, 'shutterEndPosition', 'Endpoint state');
}
for my $attrs ({}, {model => 'Other'}, {model => 'Eltako_TF', manufID => '002'}) {
    my $unknown = points('A5-3F-7F', 'manufProfile', $attrs, qw(position state));
    is($unknown->{position}{status}, 'unresolved', 'Unsupported or conflicting manufacturer');
}
my $wrong = points('A5-20-01', 'gateway', {}, 'temperature');
is($wrong->{temperature}{status}, 'unresolved', 'Subtype still required');
done_testing;
