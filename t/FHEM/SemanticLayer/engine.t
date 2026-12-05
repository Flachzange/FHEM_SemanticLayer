# SPDX-License-Identifier: GPL-2.0-or-later
use strict;
use warnings;
use utf8;
use Test::More;
use JSON::PP;
use FHEM::SemanticLayer::Engine qw(analyze_inventory);

my $input = {totalResultsReturned => 2, Results => [
    {Name => 'SensorA', Internals => {TYPE => 'MATTERDevice'},
     Attributes => {room => 'Keller,Klima', password => 'synthetic-secret'},
     Readings => {temperature => {Value => '18.2', Time => '2026-01-01 10:00:00'},
                  humidity => {Value => '60'}, other => {Value => 'unknown'}}},
    {Name => 'SensorB', Internals => {TYPE => 'dummy'},
     Readings => {temperature => {Value => '12'}}},
]};
my $before = JSON::PP->new->canonical->encode($input);
my $plain = analyze_inventory($input);
is($plain->{coverage}{classifiedReadings}, 0, 'No inference by reading name alone');
my $result = analyze_inventory($input, profile => 'matter-fork');
is_deeply($result->{coverage}, {devices => 2, readings => 4, classifiedReadings => 2,
    unresolvedReadings => 2, devicesWithClassifiedReadings => 1,
    resolvedRelations => 0, unresolvedRelations => 0}, 'Coverage');
my ($a, $b) = @{$result->{devices}};
is($a->{attributes}{room}, 'Keller,Klima', 'Room preserved, not interpreted as physical location');
ok(!exists $a->{attributes}{password}, 'Arbitrary attributes excluded');
my %points = map { $_->{reading} => $_ } @{$a->{points}};
is($points{temperature}{unit}, '°C', 'Verified profile unit');
is($points{humidity}{property}, 'relativeHumidity', 'Property distinguished');
is($points{temperature}{status}, 'partial', 'Incomplete semantic description explicit');
ok(!exists $points{temperature}{subject}, 'Observed object not invented');
ok(!exists $points{temperature}{Value}, 'No live value copied');
is($points{other}{status}, 'unresolved', 'Unknown reading retained');
is($b->{points}[0]{status}, 'unresolved', 'Other module not classified by Matter profile');
is(JSON::PP->new->canonical->encode($input), $before, 'Input unchanged');
is(analyze_inventory({Results => []})->{coverage}{devices}, 0, 'Empty inventory');
for my $bad (undef, {}, {Results => [{}]}, {Results => [{Name => 'A', Readings => []}]},
             {Results => [{Name => 'A'}, {Name => 'A'}]}, {Results => [], totalResultsReturned => 2}) {
    my $ok = eval { analyze_inventory($bad); 1 };
    ok(!$ok, 'Malformed inventory rejected');
}
ok(!eval { analyze_inventory($input, profile => 'typo'); 1 }, 'Unknown profile rejected');
done_testing;
