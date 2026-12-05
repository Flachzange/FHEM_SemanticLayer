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

By default, the engine preserves device identity, selected attributes and reading names, and marks readings unresolved. It never assumes that a reading named temperature measures room air or uses a particular unit.

The first opt-in profile covers three readings of the inspected Matter fork:

```bash
perl tools/analyze.pl --profile matter-fork /path/to/private/snapshot.json > /path/to/private/semantic-inventory.json
```

Use this profile only for snapshots whose MATTERDevice implementation is compatible with the source in docs/evidence.md. Compatibility is not detected automatically. Other devices remain unresolved. Keep the snapshot and output outside the checkout: the files can contain private names and configuration. jsonlist2 can exclude ignored devices and restrict output according to authorization, so coverage refers only to the exported Results.

## Output contract (experimental schemaVersion 1)

- devices: original name, technical type if available, selected raw attributes, points (one per exported reading).
- points: original reading name and status (unresolved or partial); a matched profile adds property, unit, role and source. Partial does not assert an observed subject or validity of a current measurement.
- coverage: devices, readings, classifiedReadings, unresolvedReadings, devicesWithClassifiedReadings. Counts include technical and disabled entries in the input; these are coverage, not accuracy metrics.
- profile: explicitly selected profile. No command execution, no writes to FHEM, no cached live values.

## Next steps

1. Analyze a private representative inventory to identify recurring device/module and reading patterns.
2. Expand source-backed profiles (initially EnOcean and Matter); separately verify correctness and semantic coverage.
3. Refine the minimal schema with subject, location and relationships only where evidence exists.
4. Introduce a thin read-only SemanticLayer FHEM module using standard FHEM callbacks and real integration tests.
5. Demonstrate value with independent consumers, including MCP, without binding the model to them.

The official FHEM module template is the preferred starting point. The current offline phase uses its lib and t/FHEM conventions. The native FHEM module, FHEM integration tests and update packaging will follow once needed. No automatic release or installation.

See AGENTS.md, AGENTS-SEMANTIC.md and docs/evidence.md. Shared rule synchronization is not yet registered centrally.

License: GPL-2.0-or-later.
