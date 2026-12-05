# SPDX-License-Identifier: GPL-2.0-or-later
use strict;
use warnings;
use Test::More;
use JSON::PP;
use FHEM::SemanticLayer::Adapter qw(build_snapshot);
use FHEM::SemanticLayer::Engine qw(analyze_inventory);
my $id='/dhwCircuits/dhw1/actualTemp';
my $supply='/system/appliance/actualSupplyTemperature';
my %defs=(
    Bridge=>{NAME=>'Bridge', TYPE=>'dummy'},
    Heat=>{TYPE=>'BDKM', STATE=>'secret-value', REALTOUSER=>{$id=>'Water',$supply=>'Supply'},
        IDS=>{$id=>{UNIT=>'C',VAL=>'secret-value'},$supply=>{UNIT=>'C'}},
        READINGS=>{Water=>{VAL=>44,TIME=>'never-export'},Supply=>{VAL=>55}}},
    Lamp=>{TYPE=>'MATTERDevice',IODev=>{NAME=>'Bridge'},
        READINGS=>{brightness=>{VAL=>5},pct=>{VAL=>2},'.matterReadingSources'=>{VAL=>'level'},'.secret'=>{VAL=>'secret-value'}}},
    Rule=>{TYPE=>'DOIF',internals=>{all=>' $DEVICE:STATE Heat:STATE '},readings=>{all=>' Heat:Water '}},
);
my %attr=(Heat=>{room=>'Heating',password=>'secret-value'});
my $before=JSON::PP->new->canonical->encode([\%defs,\%attr]);
my $snapshot=build_snapshot(\%defs,\%attr,[sort keys %defs]);
my $json=JSON::PP->new->canonical->encode($snapshot);
unlike($json,qr/secret-value|never-export|password|"\.secret"/,'No arbitrary values or credentials');
my $result=analyze_inventory($snapshot,profile=>'bdkm,matter-fork,doif');
my %d=map {$_->{name}=>$_} @{$result->{devices}};
my %heat=map {$_->{reading}=>$_} @{$d{Heat}{points}};
is($heat{Water}{subject},'domesticHotWater','Native BDKM mapping');
is($heat{Supply}{subject},'heatSourceSupply','Appliance supply distinct from DHW');
is($heat{Water}{unit},'C','Gateway unit');
my %lamp=map {$_->{reading}=>$_} @{$d{Lamp}{points}};
is($lamp{brightness}{property},'dimmingLevelRaw','Native provenance');
ok(!exists $lamp{'.matterReadingSources'},'Provenance not a point');
is($result->{coverage}{readings},4,'Metadata excluded from count');
is($d{Lamp}{relations}[0]{target},'Bridge','IODev hash identity');
my ($dynamic)=grep {$_->{target} eq '$DEVICE'} @{$d{Rule}{relations}};
is($dynamic->{reason},'dynamicTarget','Dynamic reference not missing device');
is($result->{coverage}{resolvedRelations},3,'IO, reading and internal references');
is(JSON::PP->new->canonical->encode([\%defs,\%attr]),$before,'Source unchanged');
done_testing;
