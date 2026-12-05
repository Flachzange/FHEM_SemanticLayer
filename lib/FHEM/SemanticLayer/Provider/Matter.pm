# SPDX-License-Identifier: GPL-2.0-or-later
package FHEM::SemanticLayer::Provider::Matter;
use strict;
use warnings;
use utf8;
use Exporter 'import';
our @EXPORT_OK = qw(matter_point);

# Pinned Matter fork, see docs/evidence.md. Do not equate node availability
# with endpoint function, or treat a dimming level as illuminance.
my %fields = (
    temperature => ['temperature', 'measurement', '°C'],
    humidity => ['relativeHumidity', 'measurement', '%'],
    pressure => ['pressure', 'measurement', 'hPa'],
    available => ['nodeReachability', 'state'],
    matterStatus => ['serverMembership', 'state'],
    contact => ['contactState', 'state'],
    waterSensor => ['waterDetection', 'state'],
    rain => ['rainDetection', 'state'],
    motion => ['occupancy', 'state'],
    booleanState => ['booleanState', 'state'],
    airQuality => ['airQuality', 'state'],
    batteryPercent => ['batteryChargeLevel', 'measurement', '%'],
    batteryVoltage => ['batteryVoltage', 'measurement', 'V'],
    batteryState => ['batteryState', 'state'],
    batteryReplacementNeeded => ['batteryReplacementNeeded', 'state'],
    batteryAlert => ['batteryAlert', 'state'],
    alarmExpressedState => ['alarmState', 'state'],
    smokeState => ['smokeAlarmState', 'state'],
    coState => ['carbonMonoxideAlarmState', 'state'],
    coConcentration => ['carbonMonoxideConcentration', 'measurement'],
    deviceMuted => ['deviceMuted', 'state'],
    hardwareFault => ['hardwareFault', 'state'],
    endOfService => ['endOfService', 'state'],
    testInProgress => ['testInProgress', 'state'],
    voltage => ['voltage', 'measurement', 'V'],
    current => ['current', 'measurement', 'A'],
    power => ['activePower', 'measurement', 'W'],
    energy => ['cumulativeImportedEnergy', 'measurement', 'kWh'],
    frequency => ['electricalFrequency', 'measurement', 'Hz'],
    powerFactor => ['powerFactor', 'measurement'],
    rmsVoltage => ['rmsVoltage', 'measurement', 'V'],
    rmsCurrent => ['rmsCurrent', 'measurement', 'A'],
    rmsPower => ['rmsPower', 'measurement', 'W'],
    reactiveCurrent => ['reactiveCurrent', 'measurement', 'A'],
    apparentCurrent => ['apparentCurrent', 'measurement', 'A'],
    reactivePower => ['reactivePower', 'measurement', 'var'],
    apparentPower => ['apparentPower', 'measurement', 'VA'],
    neutralCurrent => ['neutralCurrent', 'measurement', 'A'],
    tilt => ['tiltPosition', 'state', '%'],
    wcOperationalStatus => ['coveringOperationalStatus', 'state'],
    otaUpdateProgress => ['firmwareUpdateProgress', 'state', '%'],
);

sub matter_point {
    my ($entry, $reading, $readings) = @_;
    return unless ($entry->{type} // '') eq 'MATTERDevice';
    my $spec = $fields{$reading};
    my $raw = $readings->{'.matterReadingSources'};
    my $value = ref($raw) eq 'HASH' ? $raw->{Value} : undef;
    my %sources = map { $_ => 1 } split / /, (defined($value) && !ref($value) ? $value : '');
    if ($reading eq 'brightness') {
        $spec = $sources{light} ? ['illuminance', 'measurement', 'lx'] :
                $sources{level} ? ['dimmingLevelRaw', 'state'] : undef;
    } elsif ($reading eq 'pct') {
        $spec = $sources{lift} && $sources{cover} ? ['openingLevel', 'state', '%'] :
                !$sources{cover} && $sources{level} ? ['dimmingLevel', 'state', '%'] : undef;
    } elsif ($reading eq 'level' && $sources{level} && $sources{light}) {
        $spec = ['dimmingLevelRaw', 'state'];
    } elsif ($reading eq 'dimmerPct' && $sources{level} && $sources{cover}) {
        $spec = ['dimmingLevel', 'state', '%'];
    }
    return unless $spec;
    my ($property, $role, $unit) = @$spec;
    my $point = {reading => $reading, property => $property, role => $role,
                 source => 'matter-fork', status => 'partial'};
    $point->{unit} = $unit if defined $unit;
    return $point;
}
1;
