# SPDX-License-Identifier: GPL-2.0-or-later
package FHEM::SemanticLayer::Provider::BDKM;
use strict;
use warnings;
use Exporter 'import';
our @EXPORT_OK = qw(bdkm_points);

# Alias defaults from 79_BDKM.pm, blob 00b46de5cf552ca11d3faf7c927139604e9e55af.
# Keep the entire default list so aliases to unsupported paths also detect collisions.
my @rc300 = qw(
    /dhwCircuits/dhw1/actualTemp:1:0.2:WaterTemp
    /dhwCircuits/dhw1/currentSetpoint:1::WaterDesiredTemp
    /dhwCircuits/dhw1/operationMode:1::WaterMode
    /dhwCircuits/dhw1/status:0::WaterStatus
    /dhwCircuits/dhw1/switchPrograms/A/1-Mo:0:0:WaterProgram-1-Mo
    /dhwCircuits/dhw1/switchPrograms/A/2-Tu:0:0:WaterProgram-2-Tu
    /dhwCircuits/dhw1/switchPrograms/A/3-We:0:0:WaterProgram-3-We
    /dhwCircuits/dhw1/switchPrograms/A/4-Th:0:0:WaterProgram-4-Th
    /dhwCircuits/dhw1/switchPrograms/A/5-Fr:0:0:WaterProgram-5-Fr
    /dhwCircuits/dhw1/switchPrograms/A/6-Sa:0:0:WaterProgram-6-Sa
    /dhwCircuits/dhw1/switchPrograms/A/7-Su:0:0:WaterProgram-7-Su
    /dhwCircuits/dhw1/temperatureLevels/high:1::WaterDayTemp
    /dhwCircuits/dhw1/waterFlow:::waterFlow
    /dhwCircuits/dhw1/workingTime:::WaterWorkingTime
    /gateway/DateTime:0:0:DateTime
    /gateway/instAccess:0:0:InstAccess
    /gateway/uuid:::Uuid
    /gateway/versionFirmware:::FirmwareVersion
    /heatSources/ChimneySweeper:::ChimneySweeper
    /heatSources/flameCurrent:::FlameCurrent
    /heatSources/gasAirPressure:0:0:GasAirPressure
    /heatSources/hs1/energyReservoir:::EnergyReservoir
    /heatSources/hs1/flameStatus:::FlameStatus
    /heatSources/hs1/fuel/caloricValue:0:0:CaloricValue
    /heatSources/hs1/fuel/density:0:0:FuelDensity
    /heatSources/hs1/fuelConsmptCorrFactor:0:0:FuelConsmptCorrFactor
    /heatSources/hs1/info:::HeatSourceInfo
    /heatSources/hs1/nominalFuelConsumption:0:0:FuelConsumption
    /heatSources/hs1/reservoirAlert:0:0:ReservoirAlert
    /heatSources/hs1/supplyTemperatureSetpoint:0:0:SupplyTemperatureSetpoint
    /heatSources/hs1/type:::HeatSourceType
    /heatSources/info:::HeatSourceInfo
    /heatSources/numberOfStarts:0:0:NumberOfStarts
    /heatSources/systemPressure:20:0.2:SystemPressure
    /heatSources/workingTime/centralHeating:0:0:CentralHeatingWorkingTime
    /heatSources/workingTime/secondBurner:0:0:SecondBurnerWorkingTime
    /heatSources/workingTime/totalSystem:0:0:SystemWorkingTime
    /heatingCircuits/hc1/activeSwitchProgram:0:0:ActiveSwitchProgram
    /heatingCircuits/hc1/actualSupplyTemperature:0:0:HC1SupplyTemp
    /heatingCircuits/hc1/currentRoomSetpoint:1::RoomDesiredTemp
    /heatingCircuits/hc1/fastHeatupFactor:0:0:HeatupFactor
    /heatingCircuits/hc1/manualRoomSetpoint:10::RoomManualDesiredTemp
    /heatingCircuits/hc1/operationMode:10::HeatMode
    /heatingCircuits/hc1/pumpModulation:1:10:PumpModulation
    /heatingCircuits/hc1/status:0:0:Status
    /heatingCircuits/hc1/switchPrograms/A/1-Mo:0:0:ProgramA1-Mo
    /heatingCircuits/hc1/switchPrograms/A/2-Tu:0:0:ProgramA2-Tu
    /heatingCircuits/hc1/switchPrograms/A/3-We:0:0:ProgramA3-We
    /heatingCircuits/hc1/switchPrograms/A/4-Th:0:0:ProgramA4-Th
    /heatingCircuits/hc1/switchPrograms/A/5-Fr:0:0:ProgramA5-Fr
    /heatingCircuits/hc1/switchPrograms/A/6-Sa:0:0:ProgramA6-Sa
    /heatingCircuits/hc1/switchPrograms/A/7-Su:0:0:ProgramA7-Su
    /heatingCircuits/hc1/switchPrograms/B/1-Mo:0:0:ProgramB1-Mo
    /heatingCircuits/hc1/switchPrograms/B/2-Tu:0:0:ProgramB2-Tu
    /heatingCircuits/hc1/switchPrograms/B/3-We:0:0:ProgramB3-We
    /heatingCircuits/hc1/switchPrograms/B/4-Th:0:0:ProgramB4-Th
    /heatingCircuits/hc1/switchPrograms/B/5-Fr:0:0:ProgramB5-Fr
    /heatingCircuits/hc1/switchPrograms/B/6-Sa:0:0:ProgramB6-Sa
    /heatingCircuits/hc1/switchPrograms/B/7-Su:0:0:ProgramB7-Su
    /heatingCircuits/hc1/temperatureLevels/comfort2:10::ComfortTemp
    /heatingCircuits/hc1/temperatureLevels/eco:10::EcoTemp
    /heatingCircuits/hc1/temporaryRoomSetpoint:1::RoomTemporaryDesiredTemp
    /notifications:0:0:Notifications
    /system/brand:0:0:SystemBrand
    /system/bus:::BusType
    /system/healthStatus:10::Health
    /system/heatSources/hs1/actualModulation:1::PowerModulation
    /system/heatSources/hs1/actualPower:1::Power
    /system/holidayModes/hm1/assignedTo:0:0:Holiday1Assign
    /system/holidayModes/hm1/dhwMode:0:0:Holiday1WaterMode
    /system/holidayModes/hm1/hcMode:0:0:Holiday1HeatMode
    /system/holidayModes/hm1/startStop:0:0:Holiday1
    /system/holidayModes/hm2/assignedTo:0:0:Holiday2Assign
    /system/holidayModes/hm2/dhwMode:0:0:Holiday2WaterMode
    /system/holidayModes/hm2/hcMode:0:0:Holiday2HeatMode
    /system/holidayModes/hm2/startStop:0:0:Holiday2
    /system/holidayModes/hm3/assignedTo:0:0:Holiday3Assign
    /system/holidayModes/hm3/dhwMode:0:0:Holiday3WaterMode
    /system/holidayModes/hm3/hcMode:0:0:Holiday3HeatMode
    /system/holidayModes/hm3/startStop:0:0:Holiday3
    /system/holidayModes/hm4/assignedTo:0:0:Holiday4Assign
    /system/holidayModes/hm4/dhwMode:0:0:Holiday4WaterMode
    /system/holidayModes/hm4/hcMode:0:0:Holiday4HeatMode
    /system/holidayModes/hm4/startStop:0:0:Holiday4
    /system/holidayModes/hm5/assignedTo:0:0:Holiday5Assign
    /system/holidayModes/hm5/dhwMode:0:0:Holiday5WaterMode
    /system/holidayModes/hm5/hcMode:0:0:Holiday5HeatMode
    /system/holidayModes/hm5/startStop:0:0:Holiday5
    /system/info:::SystemInfo
    /system/minOutdoorTemp:0:0:MinOutdoorTemp
    /system/sensors/temperatures/outdoor_t1:1:0.5:OutdoorTemp
    /system/sensors/temperatures/return:1:0.5:ReturnTemp
    /system/sensors/temperatures/supply_t1:1:0.5:SupplyTemp
    /system/sensors/temperatures/supply_t1_setpoint:1:0.5:DesiredSupplyTemp
    /system/systemType:::SystemType
);
my @rc30 = qw(/gateway/DateTime:0:0:DateTime);
my @rc35 = @rc30;

# Units intentionally omitted: BDKM copies gateway values without converting
# them. Resource names establish the quantity, not installed gateway units.
my %resources = (
    '/system/sensors/temperatures/return' => ['temperature','heatingReturn','measurement'],
    '/system/sensors/temperatures/supply_t1' => ['temperature','heatingSupply','measurement'],
    '/system/sensors/temperatures/supply_t1_setpoint' => ['temperature','heatingSupply','setpoint'],
    '/system/sensors/temperatures/outdoor_t1' => ['temperature','outdoorAir','measurement'],
);

sub resource {
    my ($id) = @_;
    return $resources{$id} if exists $resources{$id};
    if ($id =~ m{\A/dhwCircuits/dhw[0-9]+/(actualTemp|currentSetpoint|temperatureLevels/high|operationMode|status)\z}) {
        my $field = $1;
        return ['temperature','domesticHotWater', 'measurement'] if $field eq 'actualTemp';
        return ['temperature','domesticHotWater', 'setpoint'] if $field eq 'currentSetpoint' || $field eq 'temperatureLevels/high';
        return [$field eq 'operationMode' ? 'operationMode' : 'operatingStatus', 'domesticHotWater','state'];
    }
    if ($id =~ m{\A/heatingCircuits/hc[0-9]+/(actualSupplyTemperature|currentRoomSetpoint|manualRoomSetpoint|temporaryRoomSetpoint|operationMode|status)\z}) {
        my $field = $1;
        return ['temperature','heatingSupply','measurement'] if $field eq 'actualSupplyTemperature';
        return ['temperature','roomAir','setpoint'] if $field =~ /RoomSetpoint\z/;
        return [$field eq 'operationMode' ? 'operationMode' : 'operatingStatus','heatingCircuit','state'];
    }
    return;
}

sub bdkm_points {
    my ($entry, $readings) = @_;
    return {} unless ($entry->{type} // '') eq 'BDKM';
    my $poll = $entry->{attributes}{PollIds};
    return {} unless defined $poll && length $poll;
    my @ids;
    push @ids, @rc300 if $poll =~ s/RC300DEFAULTS//g;
    push @ids, @rc35 if $poll =~ s/RC35DEFAULTS//g;
    push @ids, @rc30 if $poll =~ s/RC30DEFAULTS//g;
    push @ids, split /\s+/, $poll;
    my %aliases;
    for my $item (@ids) {
        next unless length $item;
        my ($id, $alias);
        if ($item =~ m{\A(/[A-z0-9\-_/]+[A-z0-9])\z}) {
            $id = $1;
        } elsif ($item =~ m{\A(/[A-z0-9\-_/]+[A-z0-9]):[-]*\d*:[0-9]*\.?[0-9]*:(.*)\z}) {
            ($id,$alias) = ($1,$2);
        } else {
            return {};
        }
        return {} unless $id =~ m{\A/(?:dhwCircuits|gateway|heatingCircuits|heatSources|notifications|recordings|solarCircuits|system)};
        $aliases{$id} = $alias ? $alias : $id;
    }
    my %by_reading;
    push @{$by_reading{$aliases{$_}}}, $_ for keys %aliases;
    my %points;
    for my $reading (keys %by_reading) {
        next unless exists $readings->{$reading} && @{$by_reading{$reading}} == 1;
        my $id = $by_reading{$reading}[0];
        # An alias that is itself a different gateway resource could collide
        # with readings generated via get/set outside PollIds.
        next if $reading =~ m{\A/} && $reading ne $id;
        my $spec = resource($id) or next;
        my ($property,$subject,$role) = @$spec;
        $points{$reading} = {reading => $reading, property => $property,
            subject => $subject, role => $role, source => 'bdkm',
            sourceResource => $id, status => 'partial'};
    }
    return \%points;
}
1;
