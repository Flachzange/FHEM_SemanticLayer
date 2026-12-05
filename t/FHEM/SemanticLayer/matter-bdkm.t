# SPDX-License-Identifier: GPL-2.0-or-later
use strict;
use warnings;
use utf8;
use Test::More;
use FHEM::SemanticLayer::Engine qw(analyze_inventory);

sub result {
    my ($type,$attrs,$readings,$profile) = @_;
    my $res = analyze_inventory({Results => [{Name => 'Synthetic', Internals => {TYPE => $type},
        Attributes => $attrs, Readings => $readings}]}, profile => $profile);
    return {map {$_->{reading} => $_} @{$res->{devices}[0]{points}}};
}
my $m = result('MATTERDevice', {}, {map {$_ => {}} qw(available matterStatus power energy frequency batteryPercent coConcentration brightness pct state)}, 'matter-fork');
is($m->{available}{property},'nodeReachability','Node not endpoint availability');
is($m->{matterStatus}{property},'serverMembership','Membership distinct');
is($m->{power}{unit},'W','Active power');
is($m->{energy}{unit},'kWh','Energy conversion');
is($m->{frequency}{unit},'Hz','Electrical frequency');
is($m->{batteryPercent}{unit},'%','Battery percent');
ok(!exists $m->{coConcentration}{unit}, 'Variable concentration unit');
for my $r (qw(brightness pct state)) {is($m->{$r}{status},'unresolved',"$r not guessed");}
for my $case (['level','dimmingLevelRaw','dimmingLevel'], ['level light cover lift','illuminance','openingLevel']) {
    my ($src,$brightness,$pct) = @$case;
    my $p = result('MATTERDevice',{}, {brightness=>{},pct=>{},level=>{},dimmerPct=>{},'.matterReadingSources'=>{Value=>$src}}, 'matter-fork');
    is($p->{brightness}{property},$brightness,'Brightness provenance');
    is($p->{pct}{property},$pct,'Pct provenance');
    if ($src =~ /light/) {
        is($p->{brightness}{unit},'lx','Lux');
        is($p->{level}{property},'dimmingLevelRaw','Separate native level');
        is($p->{dimmerPct}{property},'dimmingLevel','Separate dim percent');
    } else {ok(!exists $p->{brightness}{unit},'Raw level not percent');}
}
my $cover = result('MATTERDevice',{}, {pct=>{},'.matterReadingSources'=>{Value=>'level cover'}},'matter-fork');
is($cover->{pct}{status},'unresolved','Cover without lift provenance');
my $readings = {map {$_=>{}} qw(WaterTemp SupplyTemp ActualSupplyTemp Renamed Setpoint Fake)};
my $b = result('BDKM',{PollIds=>'RC300DEFAULTS /system/sensors/temperatures/supply_t1:1:0.2:ActualSupplyTemp /dhwCircuits/dhw2/actualTemp:::Renamed /dhwCircuits/dhw2/currentSetpoint:::Setpoint'},$readings,'bdkm');
is($b->{WaterTemp}{subject},'domesticHotWater','Default hot water');
is($b->{ActualSupplyTemp}{subject},'heatingSupply','Explicit supply alias');
is($b->{SupplyTemp}{status},'unresolved','Old overridden alias not classified');
is($b->{Renamed}{sourceResource},'/dhwCircuits/dhw2/actualTemp','Circuit identity');
is($b->{Setpoint}{role},'setpoint','Actual versus target');
ok(!exists $b->{WaterTemp}{unit},'No unverified unit');
is($b->{Fake}{status},'unresolved','Unmapped alias');
for my $poll ('', 'RC300DEFAULTS bad', 'RC300DEFAULTS /gateway/DateTime:::WaterTemp') {
    my $p = result('BDKM',{PollIds=>$poll},$readings,'bdkm');
    is($p->{WaterTemp}{status},'unresolved','Missing, malformed or conflicting configuration');
}
my $p = result('BDKM',{PollIds=>'/system/sensors/temperatures/supply_t1 /dhwCircuits/dhw1/actualTemp:::WaterTemp'}, {'/system/sensors/temperatures/supply_t1'=>{},WaterTemp=>{}},'bdkm');
is($p->{'/system/sensors/temperatures/supply_t1'}{subject},'heatingSupply','Unaliased path');
my $off = result('BDKM',{PollIds=>'RC300DEFAULTS'},$readings,'none');
is($off->{WaterTemp}{status},'unresolved','Opt-in required');
my $other = result('dummy',{PollIds=>'RC300DEFAULTS'},$readings,'bdkm');
is($other->{WaterTemp}{status},'unresolved','Module type required');
done_testing;
