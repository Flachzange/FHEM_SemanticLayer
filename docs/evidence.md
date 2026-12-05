# Evidence and scope

Inspected 2026-12-05.

## FHEM inventory adapter

[mhop/fhem-mirror/fhem/FHEM/98_JsonList2.pm](https://github.com/mhop/fhem-mirror/blob/master/fhem/FHEM/98_JsonList2.pm), blob 706ce6148677dbb463261f5dde3eebe6eaee8967. CommandJsonList2 returns Results, Name, Internals, Readings, Attributes and totalResultsReturned. Readings are keyed by reading name. IsIgnored and devspec/authorization affect the exported population. Filtering by field name can also omit readings. The engine is independent of FHEM's runtime, uses only the listed fields, and does not infer a complete installation from a snapshot. No installed-revision match or real FHEM integration test has been performed.

## Opt-in Matter fork profile

[97_MATTERDevice.pm, c369ac8cddcd7839ae8f4eeb3644bb658a2bb7c8](https://github.com/Flachzange/fhem-matter-fork/blob/c369ac8cddcd7839ae8f4eeb3644bb658a2bb7c8/FHEM/97_MATTERDevice.pm#L394-L425), blob 4f68a7fc11cc1a69f13df7e86f37dec76b69e1cf. The module maps TemperatureMeasurement 0x0402 to temperature (value / 100), PressureMeasurement 0x0403 to pressure (hPa), RelativeHumidityMeasurement 0x0405 to humidity (value / 100). Presentation unit mapping is in lines 170–173. These three reading names are interpreted only for MATTERDevice under explicit matter-fork profile activation. No proof of compatibility with arbitrary MATTERDevice variants, observed subject, live value validity or installed firmware is claimed. Profile activation is a user assertion of applicability.

## Project structure

[fhem/mod_template](https://github.com/fhem/mod_template/tree/5c05aab82203916cfed56988cbc2cfc31a6e30f2): inspected README.md, FHEM/98_HELLO.pm, cpanfile, LICENSE and .github/workflows/fhem_test.yml. Adopt lib/ and t/FHEM/ conventions and GPL-compatible licensing. Do not copy demonstration module, coverage dependencies or automatic control/CHANGED commits; the current stage has no installable module. CI runs the same offline test command as the README, without write permissions or recurring jobs. Native FHEM tests and packaging are deferred.

## Verification limits

Synthetic tests check shape, explicit profile activation, unknown fields, counts and preservation of the input. They do not measure real inventory coverage, classification accuracy or live FHEM behavior. Real snapshots stay local.
