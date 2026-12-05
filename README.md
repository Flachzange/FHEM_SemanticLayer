# FHEM_SemanticLayer

Semantic Layer for FHEM – machine-readable device metadata, reading semantics and functional relationships.

**Status: offline proof of concept; not an installable FHEM module.**

FHEM already contains device identities, attributes, readings and protocol knowledge. This project makes their meaning accessible without replacing the existing device model. It is independent of any UI, AI or integration. The first implementation reads an existing jsonlist2 inventory and produces a versioned semantic inventory; original values and timestamps are not exported by the engine.

## Try the offline prototype

Requires Perl with the core JSON::PP and Test::More modules. From the repository root:

```bash
prove -Ilib -r t/FHEM/SemanticLayer
perl tools/analyze.pl /path/to/private/snapshot.json > /path/to/private/semantic-inventory.json
```

By default, the engine preserves device identity, selected attributes and reading names, and marks readings unresolved. The generic provider extracts explicit IODev references regardless of profile selection. It never assumes that a reading named temperature measures room air or uses a particular unit.

Opt-in profiles can be enabled separately or together (comma-separated, without spaces): `matter-fork` covers selected state, sensor, battery and electrical fields of the inspected Matter fork; `bdkm` resolves supported temperature and operating-state resources via the module's effective REALTOUSER and IDS metadata; `enocean` covers selected readings for fourteen EEP profiles, with subtype and, for conditional variants, model/manufacturer or gateway command mode checks. `doif` extracts selected parsed condition references and separates historical cached reference hints from current configuration.

```bash
perl tools/analyze.pl --profile matter-fork,enocean,bdkm,doif /path/to/private/snapshot.json > /path/to/private/semantic-inventory.json
```

Enable each profile only for snapshots whose module implementation is compatible with the sources in docs/evidence.md. Compatibility is not detected automatically. Profile selection does not prove that readings are current or unmodified, or that a physical sensor generated them. Unsupported readings remain unresolved. Keep the snapshot and output outside the checkout: the files can contain private names and configuration. jsonlist2 can exclude ignored devices and restrict output according to authorization, so coverage refers only to the exported Results.

## Output contract (experimental schemaVersion 1)

- devices: original name, technical type if available, selected raw attributes, points (one per exported reading), relations.
- points: original reading name and status (unresolved or partial); a matched profile adds property, role, source, unit if applicable, and sourceProfile for EnOcean. Role distinguishes measurement, state and setpoint. Partial does not assert validity of a current measurement. BDKM points additionally carry the resource path and its technical subject; units are copied from the gateway-reported IDS resource UNIT when supplied, without conversion. Matter brightness/pct collisions require the Value of the hidden .matterReadingSources reading in the input. The original source metadata (including BDKM runtime maps) is not copied to the output. Standard jsonlist2 omits nested Internals and normally hides dot readings; use a read-only targeted metadata export to supply them.
- relations: explicit IODev references (type ioDevice) and, when enocean is enabled, configured temperatureReference and temperatureSetpointReference links. All carry target, source and status. EnOcean links additionally carry targetReading and, when unresolved, reason missingDevice or missingReading. Resolved means the referenced device and, where specified, reading exist in the snapshot. Self references are retained without recursive traversal. Resolution does not prove a live dependency, valid value, physical topology or availability.
- DOIF relations (opt-in): exact references from Internals.readings.all, Internals.internals.all and Internals.trigger.all; types doifConditionReading, doifConditionInternal, doifConditionDevice. Unavailable internal metadata is marked internalNotInSnapshot, not a confirmed missing internal. These lists are partial, not a complete dependency graph.
- referenceHints (DOIF only): cached e_ reading names, with all matching candidates (reading, internal, possibleStateInternal, events) and status uniqueCandidate, ambiguous or unmatched. An absent STATE internal can only be a possibleStateInternal. Hints are not counted as resolved relations or used to infer current configuration, physical meaning or command effects.
- originHint (optional point field): for A5-20-01/hvac.01, roomTemp is the actuatorSensor field; temperature is marked configuredReference only when temperatureRefDev is present. Hints describe intended/configured origin, not verified live value provenance. Missing metadata is not evidence of local origin.
- coverage: devices, readings, classifiedReadings, unresolvedReadings, devicesWithClassifiedReadings, resolvedRelations, unresolvedRelations. Counts include technical and disabled entries in the input; these are coverage, not accuracy metrics.
- profile: explicitly selected profile. No command execution, no writes to FHEM, no cached live values.

## Next steps

1. Validate Matter provenance, BDKM runtime resource metadata and DOIF parsed references against representative private inventories; expand profiles as justified.
2. Verify module compatibility and classification accuracy separately.
3. Refine the minimal schema with subject, location and relationships only where evidence exists.
4. Introduce a thin read-only SemanticLayer FHEM module using standard FHEM callbacks and real integration tests.
5. Demonstrate value with independent consumers, including MCP, without binding the model to them.

The official FHEM module template is the preferred starting point. The current offline phase uses its lib and t/FHEM conventions. The native FHEM module, FHEM integration tests and update packaging will follow once needed. No automatic release or installation.

See AGENTS.md, AGENTS-SEMANTIC.md and docs/evidence.md. Shared rule synchronization is not yet registered centrally.

License: GPL-2.0-or-later.
