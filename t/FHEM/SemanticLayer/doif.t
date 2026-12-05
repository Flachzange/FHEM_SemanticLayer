# SPDX-License-Identifier: GPL-2.0-or-later
use strict;
use warnings;
use Test::More;
use JSON::PP;
use FHEM::SemanticLayer::Engine qw(analyze_inventory);

my $input = {Results=>[
    {Name=>'Rule', Internals=>{TYPE=>'DOIF', readings=>{all=>' A_B:temperature A_B:temperature Missing:temperature A_B:absent '},
        internals=>{all=>' A_B:STATE A_B:OTHER '}, trigger=>{all=>' A_B Gone '}},
     Readings=>{map {$_=>{}} qw(e_A_B_temperature e_A_B_STATE e_A_B_events e_Gone_STATE e_A_B_x e_A_B_custom e_A_B_OTHER)}},
    {Name=>'A',Internals=>{TYPE=>'dummy'},Readings=>{B_temperature=>{}}},
    {Name=>'A_B',Internals=>{TYPE=>'dummy',STATE=>'synthetic'},Readings=>{temperature=>{},events=>{},x=>{},custom=>{}}},
    {Name=>'OtherRule',Internals=>{TYPE=>'DOIF'},Readings=>{e_A_STATE=>{}}},
    {Name=>'Other',Internals=>{TYPE=>'dummy',readings=>{all=>' A_B:temperature '}},Readings=>{e_A_B_x=>{}}},
]};
my $before=JSON::PP->new->canonical->encode($input);
my $plain=analyze_inventory($input);
ok(!exists $plain->{devices}[3]{referenceHints},'Opt-in required');
my $result=analyze_inventory($input,profile=>'doif');
my %d=map {$_->{name}=>$_} @{$result->{devices}};
is($result->{coverage}{resolvedRelations},3,'Explicit reading/internal/device resolved');
is($result->{coverage}{unresolvedRelations},4,'Missing device, reading, internal and trigger target');
is(scalar @{$d{Rule}{relations}},7,'Deduplicated explicit references');
is($d{Rule}{relations}[0]{targetReading},'temperature','Explicit reading');
is($d{Rule}{relations}[1]{reason},'missingDevice','Missing reading device');
is($d{Rule}{relations}[2]{reason},'missingReading','Missing reading');
is($d{Rule}{relations}[3]{targetInternal},'STATE','Exact internal');
is($d{Rule}{relations}[4]{reason},'internalNotInSnapshot','Unavailable internal metadata');
is_deeply($d{Other}{relations},[],'Non-DOIF not classified');
ok(!exists $d{Other}{referenceHints},'No hints for non-DOIF');
my %h=map {$_->{sourceReading}=>$_} @{$d{Rule}{referenceHints}};
is($h{e_A_B_temperature}{status},'ambiguous','All underscore splits considered');
is(scalar @{$h{e_A_B_temperature}{candidates}},2,'Two device/reading candidates');
is($h{e_A_B_events}{status},'ambiguous','Reading versus events collision');
is($h{e_A_B_STATE}{candidates}[0]{kind},'internal','Present internal');
is($h{e_A_B_x}{status},'uniqueCandidate','Exact existing reading candidate');
is($h{e_Gone_STATE}{status},'unmatched','Removed or omitted device');
is($h{e_A_B_OTHER}{status},'unmatched','Unknown internal not guessed');
is($d{OtherRule}{referenceHints}[0]{candidates}[0]{kind},'possibleStateInternal','STATE not exported');
is_deeply($d{OtherRule}{relations},[],'Hints never promoted to relations');
is($result->{coverage}{classifiedReadings},0,'No semantic classification of cache values');
is(JSON::PP->new->canonical->encode($input),$before,'Input unchanged');
done_testing;
