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

Opt-in profiles can be enabled separately or together (comma-separated, without spaces): `matter-fork` covers three readings of the inspected Matter fork; `enocean` covers selected readings for fourteen EEP profiles, with subtype and, for conditional variants, model/manufacturer or gateway command mode checks.

```bash
perl tools/analyze.pl --profile matter-fork,enocean /path/to/private/snapshot.json > /path/to/private/semantic-inventory.json
```

Enable each profile only for snapshots whose module implementation is compatible with the sources in docs/evidence.md. Compatibility is not detected automatically. Profile selection does not prove that readings are current or unmodified, or that a physical sensor generated them. Unsupported readings remain unresolved. Keep the snapshot and output outside the checkout: the files can contain private names and configuration. jsonlist2 can exclude ignored devices and restrict output according to authorization, so coverage refers only to the exported Results.

## Output contract (experimental schemaVersion 1)

- devices: original name, technical type if available, selected raw attributes, points (one per exported reading), relations.
- points: original reading name and status (unresolved or partial); a matched profile adds property, role, source, unit if applicable, and sourceProfile for EnOcean. Role distinguishes measurement, state and setpoint. Partial does not assert an observed subject or validity of a current measurement.
- relations: explicit IODev references, with type ioDevice, target, source Internals.IODev and status resolved (target is in the snapshot) or unresolved (target is not in the snapshot). Self references are retained; resolution does not establish physical topology or availability.
- coverage: devices, readings, classifiedReadings, unresolvedReadings, devicesWithClassifiedReadings, resolvedRelations, unresolvedRelations. Counts include technical and disabled entries in the input; these are coverage, not accuracy metrics.
- profile: explicitly selected profile. No command execution, no writes to FHEM, no cached live values.

## Next steps

1. Expand source-backed EnOcean and Matter profiles, and analyze their coverage against private representative inventories.
2. Verify module compatibility and classification accuracy separately; add BDKM resource mapping when appropriate.
3. Refine the minimal schema with subject, location and relationships only where evidence exists.
4. Introduce a thin read-only SemanticLayer FHEM module using standard FHEM callbacks and real integration tests.
5. Demonstrate value with independent consumers, including MCP, without binding the model to them.

The official FHEM module template is the preferred starting point. The current offline phase uses its lib and t/FHEM conventions. The native FHEM module, FHEM integration tests and update packaging will follow once needed. No automatic release or installation.

See AGENTS.md, AGENTS-SEMANTIC.md and docs/evidence.md. Shared rule synchronization is not yet registered centrally.

License: GPL-2.0-or-later.
