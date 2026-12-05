# Evidence and scope

Inspected 2026-12-05.

## FHEM inventory adapter

[mhop/fhem-mirror/fhem/FHEM/98_JsonList2.pm](https://github.com/mhop/fhem-mirror/blob/master/fhem/FHEM/98_JsonList2.pm), blob 706ce6148677dbb463261f5dde3eebe6eaee8967. CommandJsonList2 returns Results, Name, Internals, Readings, Attributes and totalResultsReturned. Readings are keyed by reading name. IsIgnored and devspec/authorization affect the exported population. Filtering by field name can also omit readings. The engine is independent of FHEM's runtime, uses only the listed fields, and does not infer a complete installation from a snapshot. No installed-revision match or real FHEM integration test has been performed.

## Opt-in Matter fork profile

[97_MATTERDevice.pm, c369ac8cddcd7839ae8f4eeb3644bb658a2bb7c8](https://github.com/Flachzange/fhem-matter-fork/blob/c369ac8cddcd7839ae8f4eeb3644bb658a2bb7c8/FHEM/97_MATTERDevice.pm#L394-L425), blob 4f68a7fc11cc1a69f13df7e86f37dec76b69e1cf. The module maps TemperatureMeasurement 0x0402 to temperature (value / 100), PressureMeasurement 0x0403 to pressure (hPa), RelativeHumidityMeasurement 0x0405 to humidity (value / 100). Presentation unit mapping is in lines 170–173. The expanded provider interprets selected module-specific fields only for MATTERDevice under explicit matter-fork profile activation. Lines 212–260, 343–359, 429–525, 602–621, 2488–2556 and commandref 3250–3267, 3397–3423, 3461 establish state, battery, sensor and electrical semantics. Node reachability is mirrored and is not endpoint functionality; matterStatus is membership. Energy is cumulative imported energy from attribute 0x0091/0x0001. Electrical quantities are converted from milli-units; concentration units depend on separate runtime metadata and are not assumed. Ambiguous brightness and pct are classified only with explicit .matterReadingSources provenance (light/level and cover/lift respectively); raw level is not percent, covering pct is percent open. Generic state is not classified. No physical object inferred. No proof of compatibility with arbitrary MATTERDevice variants, observed subject, live value validity or installed firmware is claimed. Profile activation is a user assertion of applicability.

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

Technical property and role describe the field's intended semantics, not how the value was produced, its freshness or the observed physical subject. Manufacturer-specific fields are annotated only if already present; no claim that every device with that EEP has them. FHEM supports master/slave and reference/emulated devices, user-defined readings, and presentation transformations; installed-module compatibility and configuration overrides are not verified by the export. Generic state, arbitrary reading names, electrical units and application-specific object types are not guessed.

## Additional EnOcean profiles (same inspected blob)

- A5-20-01 / hvac.01: lines 8507–8595, 8636–8659 and commandref 23536–23571. roomTemp is the actuator sensor temperature; temperature can originate from a reference device. Temperature setpoints are distinct from valve setpoints (percent); setpoint is reported, setpointSet and setpointCalc are requested/calculated. WakeUpCycle is the computed wake-up interval in seconds. window is the actuator's window signal, not proof of a physical contact. No identity of the observed object is inferred. PID coefficients, delta and undocumented wake-up variants are not mapped.
- A5-38-08 / gateway: lines 11278–11305, 23793–23830. Require explicit gwCmd switching or dimming. State and lock fields are shared; dim, dimValueLast and dimValueStored describe distinct fields. rampTime is left unresolved because Eltako uses a speed code, not necessarily seconds. No mapping from a model name or existing dim reading to the command mode; other modes are unresolved.
- A5-3F-7F / manufProfile: lines 455–459, 511, 522 (model manufacturer defaults), 8169–8198, 11415–11514 and 23950–23973. Limit to Eltako_TF and Eltako_FSB_ACK, reject conflicting explicit manufID. Absent manufID relies on the documented model default, not confirmed installed configuration. position denotes closure level (0 open, 100 closed); position and anglePos can be calculated or manually updated, so classify as state, not measurement. endPosition includes acknowledgement and unknown/unreached states; do not infer confirmed physical opening. Manufacturer-specific alternative branches are not mapped.

The attribute allowlist now includes gwCmd and manufID when supplied. No current reading values or arbitrary attributes are needed by these rules. As before, opt-in does not verify installed module revisions or user modifications.

## EnOcean configured temperature references

Same inspected EnOcean source blob 40f3f580b148d0cd712eb760542c803a957df35e. Commandref lines 22071–22074 and 22255–22258 define setpointTempRefDev and temperatureRefDev as exact device names with fixed target readings setpointTemp and temperature. The provider emits configured references for EnOcean devices with these nonempty scalar attributes, independently of EEP classification, only when opted in. It checks existence of the exact target device and reading across the complete exported inventory; missing devices and readings are distinct unresolved reasons. Do not follow references recursively or interpret them as commands.

Lines 8515–8549 show the actuator sensor field roomTemp and conditional local temperature update for hvac.01; 15730–15737 copy the reference temperature for hvac.01/.04/.06. Lines 15751–15767 invoke a conditional setpoint command, including an operation-mode check for HVAC; a configured setpoint reference does not prove an unconditional copy of the target reading. Origin hints are limited to the inspected A5-20-01/hvac.01 profile and explicit configuration, not runtime validation. A filtered snapshot can omit relevant devices/attributes/readings; a resolved link does not establish current freshness, semantic compatibility or absence of cycles. No absent attribute is interpreted as proof of sensor origin. The engine retains devMode as raw metadata without interpreting it as evidence of physical measurement.

## Opt-in BDKM provider

[79_BDKM.pm](https://github.com/mhop/fhem-mirror/blob/master/fhem/FHEM/79_BDKM.pm), blob 00b46de5cf552ca11d3faf7c927139604e9e55af. Default paths/aliases at lines 58–174, PollIds at 314–374 and BDKM_UpdateReadings at 497–520. The module resolves reading names using REALTOUSER and otherwise the resource ID. BDKM_update_id_from_json stores the gateway's unitOfMeasure as IDS{id}{UNIT} and the value separately. Use the actual runtime metadata rather than reimplementing the PollIds parser or copying upstream default aliases. Input may contain selected Internals.REALTOUSER (resource-to-alias hash) and Internals.IDS (resource-to-metadata hash, only UNIT needed). Check collisions over known resource IDs and configured aliases; classify only existing readings and known resources with supported semantics. Unit is passed through verbatim if present, with no conversion. SourceResource preserves complete path and circuit identity; subject is the technical resource subject, not a physical room. Without these runtime maps BDKM remains unresolved. Standard jsonlist2 excludes nested internals except IODev; a targeted read-only export or native adapter can supply these fields. No polling, raw values, credentials or command execution required. Runtime mapping does not prove that a saved reading originated from the current configuration.

## Opt-in DOIF provider

[98_DOIF.pm](https://github.com/mhop/fhem-mirror/blob/master/fhem/FHEM/98_DOIF.pm), blob 8570b32069481b8cd29af5ca9e4bdfa22fb4852f. Lines 2522–2533 build readings.all, internals.all and trigger.all during condition parsing, with different trigger restrictions. The provider preserves the explicit parsed entries without interpreting DEF, Perl or regexes; only resolves exact device/field identities in the input. These lists do not describe all DOIF dependencies (for example regex, timer, non-triggering reading references and other code paths). They are optional nested internals not included by standard jsonlist2.

Lines 3577–3597 construct e_<device>_<reading/internal/events> cache readings during condition handling; commandref 9315–9316 documents them. Because underscores are not separators with unique escaping, try all possible splits against known device names and fields. Existing cached names can outlive a configuration or device change and may even be user-created. Thus candidate hints are separate from relations, without claiming current dependencies. STATE absent from a filtered inventory is a possible internal candidate only; the events suffix can collide with an actual reading or internal named events. No value copying, execution or propagation of semantics from hints.

## Native FHEMWEB adapter and API

FHEM core blob 07b16fbc7fc14fe95553b1b365f5bdb398220817: CommandGet lines 2032–2058 passes the client in hash.CL during GetFn; Authorized lines 6033–6052 resolves device authorization; modpath lines 2997–3009 adds root lib to @INC. fhemFork lines 5984–6010 forks and closes inherited listening/device file descriptors in the child before setting main::fhemForked. FHEMWEB blob b4ae44b48d855088d8960567327abd5fb1e60497 lines 1022–1058 forks before FW_fC for XHR/JSONP asyncCmd requests; parent disowns client, child sets isChild and replies directly. If fork fails the original process continues synchronously. Guard all data queries using both flags and the FHEMWEB client identity; never fall back to main-process analysis. FHEMWEB owns child connection and lifecycle. No child is created by SemanticLayer itself. Fork overhead and child-cleanup effects on snapshot internals remain platform/module dependent.

Adapter copies only selected scalar attributes, reading names, IODev NAME and required provider metadata; other scalar internal keys are represented by empty markers for existence checks, not values. Hidden Matter provenance is input-only and excluded from point/coverage counts. Native snapshot excludes temporary and ignored devices. Require Authorized(devicename) for the full non-temporary population before traversal to avoid bypassing device access restrictions via relationships. Do not execute arbitrary expressions, hardware commands or timers. This first API intentionally rejects partial-device authorization; never treat it as a sandbox for arbitrary FHEMWEB commands. The native integration test uses a real allowed device on a second FHEMWEB listener. In the inspected 96_allowed.pm (blob 5df954c5779a35d318062c4673d227b3d2a15eaa), allowedIfAuthenticatedByMe defaults to true for featurelevel > 6.0; the test explicitly sets it to 0 so unauthenticated loopback clients are actually restricted. Core CommandGet bypasses device filtering for the help argument '?', so the negative control uses an ordinary get command instead.

The supplied private metadata confirmed an actual alias for /system/appliance/actualSupplyTemperature with gateway unit C. Classify this technical heat-source supply separately from heating-circuit supply; do not assume it measures DHW or room air. DOIF parser lines 2522–2533 explicitly allow $DEVICE. Preserve this configured dynamic reference with reason dynamicTarget, not missingDevice; no attempt to predict its runtime target.

## Project structure

[fhem/mod_template](https://github.com/fhem/mod_template/tree/5c05aab82203916cfed56988cbc2cfc31a6e30f2): inspected README.md, FHEM/98_HELLO.pm, cpanfile, LICENSE and .github/workflows/fhem_test.yml. Adopt lib/ and t/FHEM/ conventions and GPL-compatible licensing. Do not copy demonstration module or coverage dependencies. The module is an experimental test installation, not a release. CI runs the same offline test command as the README. A separate write-scoped job on the approved PoC branch refreshes only the updater manifest after tests, without recurring jobs or force-push. Native HTTP integration is exercised against a pinned upstream FHEM checkout in CI; stable release packaging remains deferred.

## Verification limits

Synthetic tests check shape, explicit profile activation, unknown fields, counts and preservation of the input. They do not measure real inventory coverage, classification accuracy or live FHEM behavior. The separate private inventory run measures only structural/profile coverage, not accuracy. Real snapshots stay local.

## FHEM updater distribution

Inspected 98_update.pm blob 680791945b7a46c995d5a4c98f8e494ba0457809: CommandUpdate accepts an explicit control URL; doUpdate downloads UPD/CRE entries relative to the URL directory, compares timestamp and length with the local manifest and validates downloaded byte length (lines 245–411); upd_writeFile creates missing directories (lines 553–579). The existing Matter fork manifest uses UPD entries and informational git-blob comments. Follow that format for the eight SemanticLayer runtime files. The updater ignores comments; the generator's Git-blob checks are CI verification, not cryptographic verification by FHEM. Use a single runtime revision timestamp to invalidate old metadata, not checkout mtimes. CHANGED is fetched separately by upd_getChanges. The local CI HTTP fixture installs the actual distribution files through update all before loading the module and compares all installed bytes, then checks that no further update is needed. No automatic restart or production installation.

First installation while FHEM is running: core LoadModule only autoloads module types already present in %modules; CommandReload registers a newly installed file and calls its Initialize function (fhem.pl blob 07b16fbc7fc14fe95553b1b365f5bdb398220817, LoadModule, CommandDefine and CommandReload). The test explicitly reloads before define. Do not equate reload of the entry module with reloading its already imported libraries.

## Native UTF-8 boundary and semantic search

FHEM core declares unicodeEncoding as its wide-character mode and sets it for encoding=unicode (fhem.pl blob 07b16fbc7fc14fe95553b1b365f5bdb398220817). JsonList2_Escape distinguishes byte-mode invalid UTF-8 from Unicode mode. SemanticLayer uses JSON::PP ASCII serialization, which requires actual characters rather than raw UTF-8 bytes: decode copied byte-mode metadata (keys and scalar values), not the provider-generated Unicode units, before engine analysis. Preserve existing wide strings, ASCII/numeric values and Unicode mode. Fail explicitly on malformed data rather than conflating identifiers. Search selects exact classified point metadata, paginates without dropping total counts, and uses the same fork and full-inventory ACL. No natural-language logic or live values in the module. Integration tests exercise actual FHEMWEB encoding and query guard; unit tests exercise positive semantic selections and pagination. Separate pages are not a transactional snapshot.

## Dedicated semanticSearch command authorization

FHEM core AnalyzeCommand resolves the canonical command in %cmds, checks Authorized(cl, "cmd", command) and calls the registered Fn with (cl, param, command). 98_JsonList2.pm registers its command in Initialize. 96_allowed.pm (blob 5df954c5779a35d318062c4673d227b3d2a15eaa) authorizes command names, not GET options. Register semanticSearch at module initialization and share the existing query implementation with the legacy GET; direct literal target lookup, TYPE and device authorization checks, no CommandGet, devspec or AnalyzeCommand dispatch. Native HTTP tests use a third listener, originally jsonlist2-only, then jsonlist2,semanticSearch. Assert denial before opt-in, successful search after opt-in, continued denial of get/set/Perl, synchronous guard, restricted-device denial and invalid target/filter rejection. No core modification or permission changes in production.
