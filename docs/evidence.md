# Evidence and scope

Inspected 2026-12-05.

## FHEM inventory adapter

[mhop/fhem-mirror/fhem/FHEM/98_JsonList2.pm](https://github.com/mhop/fhem-mirror/blob/master/fhem/FHEM/98_JsonList2.pm), blob 706ce6148677dbb463261f5dde3eebe6eaee8967. CommandJsonList2 returns Results, Name, Internals, Readings, Attributes and totalResultsReturned. Readings are keyed by reading name. IsIgnored and devspec/authorization affect the exported population. Filtering by field name can also omit readings. The engine is independent of FHEM's runtime, uses only the listed fields, and does not infer a complete installation from a snapshot. No installed-revision match or real FHEM integration test has been performed.

## Opt-in Matter fork profile

[97_MATTERDevice.pm, c369ac8cddcd7839ae8f4eeb3644bb658a2bb7c8](https://github.com/Flachzange/fhem-matter-fork/blob/c369ac8cddcd7839ae8f4eeb3644bb658a2bb7c8/FHEM/97_MATTERDevice.pm#L394-L425), blob 4f68a7fc11cc1a69f13df7e86f37dec76b69e1cf. The module maps TemperatureMeasurement 0x0402 to temperature (value / 100), PressureMeasurement 0x0403 to pressure (hPa), RelativeHumidityMeasurement 0x0405 to humidity (value / 100). Presentation unit mapping is in lines 170–173. These three reading names are interpreted only for MATTERDevice under explicit matter-fork profile activation. No proof of compatibility with arbitrary MATTERDevice variants, observed subject, live value validity or installed firmware is claimed. Profile activation is a user assertion of applicability.

## Generic IODev provider

The inspected JsonList2_dumpHash implementation serializes the IODev hash reference as its NAME. Preserve only the explicit reference from Internals.IODev. Resolve by exact Name against the entire exported Results array, including forward references and self references. An unresolved target may have been filtered from the export; do not infer a broken device or physical connection.

## Opt-in EnOcean profile

[10_EnOcean.pm](https://github.com/mhop/fhem-mirror/blob/master/fhem/FHEM/10_EnOcean.pm), inspected blob 40f3f580b148d0cd712eb760542c803a957df35e (source encoding is not UTF-8 throughout). Mappings require the exact module TYPE, EEP and subType, plus the existence of the reading.

| EEP | Source lines | Scope |
| --- | --- | --- |
| D5-00-01 | 8280–8305 | Contact state, no physical door/window assertion |
| F6-10-00 | 8251–8276, 22562–22571 | Handle position, not actual window opening |
| F6-02-01 | 8235–8249 | Button state, not the application controlled by the button |
| A5-07-01 | 10460–10496 | Motion, voltage, solar panel current (manufacturer-dependent), battery state |
| A5-08-01 | 10527–10579 | Motion, illuminance, voltage, temperature if present; presence is an occupancy button field, not inferred as actual presence |
| A5-04-02 | 10277–10317 | Temperature and humidity |
| A5-04-03 | 10319–10335 | Temperature and humidity; source marks hardware untested |
| A5-02-05 | 9633–9668 | Temperature |
| A5-06-01 | 10345–10381 | Illuminance and voltage if present |
| A5-10-06 | 9885–9927, 20063–20082 | Temperature and setpointTemp, not generic setpoint; setpointTemp is manufacturer/configuration dependent |
| A5-10-12 | 9929–9953 | Temperature and humidity; source marks hardware untested |

Technical property and role describe the field's intended semantics, not how the value was produced, its freshness or the observed physical subject. Manufacturer-specific fields are annotated only if already present; no claim that every device with that EEP has them. FHEM supports master/slave and reference/emulated devices, user-defined readings, and presentation transformations; installed-module compatibility and configuration overrides are not verified by the export. Gateway A5-38-08 deliberately remains unresolved without gwCmd and relevant model/mode metadata; generic state, arbitrary reading names, electrical units and application-specific object types are not guessed.

## Project structure

[fhem/mod_template](https://github.com/fhem/mod_template/tree/5c05aab82203916cfed56988cbc2cfc31a6e30f2): inspected README.md, FHEM/98_HELLO.pm, cpanfile, LICENSE and .github/workflows/fhem_test.yml. Adopt lib/ and t/FHEM/ conventions and GPL-compatible licensing. Do not copy demonstration module, coverage dependencies or automatic control/CHANGED commits; the current stage has no installable module. CI runs the same offline test command as the README, without write permissions or recurring jobs. Native FHEM tests and packaging are deferred.

## Verification limits

Synthetic tests check shape, explicit profile activation, unknown fields, counts and preservation of the input. They do not measure real inventory coverage, classification accuracy or live FHEM behavior. The separate private inventory run measures only structural/profile coverage, not accuracy. Real snapshots stay local.
