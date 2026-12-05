# SPDX-License-Identifier: GPL-2.0-or-later
use strict;
use warnings;
use utf8;
use Test::More;
use JSON::PP;
use FHEM::SemanticLayer::Adapter qw(build_snapshot);
use FHEM::SemanticLayer::Engine qw(analyze_inventory search_inventory);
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
# FHEM byte-mode and Unicode-mode data must produce identical text.
my $room = 'Außen';
my $bytes = $room;
utf8::encode($bytes);
my %unicode_defs = (Example=>{TYPE=>'dummy',READINGS=>{$bytes=>{VAL=>0}}});
my %unicode_attr = (Example=>{room=>$bytes,alias=>$room});
my $decoded = build_snapshot(\%unicode_defs,\%unicode_attr,['Example'],0);
is($decoded->{Results}[0]{Attributes}{room},$room,'Byte-mode attribute decoded');
is($decoded->{Results}[0]{Attributes}{alias},$room,'Already decoded text preserved');
ok(exists $decoded->{Results}[0]{Readings}{$room},'Reading key decoded');
is($unicode_attr{Example}{room},$bytes,'Original byte string untouched');
my $latin = chr(0xe4);
my $wide = build_snapshot(\%unicode_defs,{Example=>{room=>$latin}},['Example'],1);
is($wide->{Results}[0]{Attributes}{room},$latin,'Unicode mode preserves unflagged Latin-1 character');
ok(!eval {build_snapshot(\%unicode_defs,{Example=>{room=>"\xff"}},['Example'],0);1},'Invalid UTF-8 rejected');
my $match = search_inventory($result,{property=>'temperature',subject=>'domesticHotWater',role=>'measurement'});
is($match->{totalMatches},1,'Exact semantic search');
is($match->{matches}[0]{point}{reading},'Water','Select DHW measurement');
is($match->{matches}[0]{device},'Heat','Keep device identity');
is($match->{matches}[0]{point}{source},'bdkm','Keep provenance');
my $page = search_inventory($result,{property=>'temperature',limit=>1});
is($page->{totalMatches},2,'Count all matching points');
is($page->{returned},1,'Page size');
is($page->{nextOffset},1,'Next offset');
my $second = search_inventory($result,{property=>'temperature',offset=>1,limit=>1});
isnt($second->{matches}[0]{point}{reading},$page->{matches}[0]{point}{reading},'No duplicate across pages');
ok(!exists $second->{nextOffset},'Last page');
is(search_inventory($result,{property=>'temperature',room=>'Heating',type=>'BDKM'})->{totalMatches},2,'Room and type');
is(search_inventory($result,{property=>'temperature',room=>'Other'})->{totalMatches},0,'Room mismatch');
is(search_inventory($result,{property=>'temperature',subject=>'unknown'})->{totalMatches},0,'Do not guess unknown semantics');
for my $bad ({},{foo=>'x',property=>'temperature'},{property=>'temperature',limit=>51},{property=>'temperature',offset=>-1}) {
    ok(!eval {search_inventory($result,$bad);1},'Invalid search rejected');
}
done_testing;
