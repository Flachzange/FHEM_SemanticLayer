# FHEM_SemanticLayer

Semantic Layer for FHEM – machine-readable device metadata, reading semantics and functional relationships.

**Status: experimental native FHEM module and offline proof of concept; not a production release.**

FHEM already contains device identities, attributes, readings and protocol knowledge. This project makes their meaning accessible without replacing the existing device model. It is independent of any UI, AI or integration. The first implementation reads an existing jsonlist2 inventory and produces a versioned semantic inventory; original values and timestamps are not exported by the engine.

## Native FHEM prototype

Install the experimental module using the standard FHEM updater in the FHEM command line:

    update check https://raw.githubusercontent.com/Flachzange/FHEM_SemanticLayer/codex/semantic-poc/controls_semanticlayer.txt
    update all https://raw.githubusercontent.com/Flachzange/FHEM_SemanticLayer/codex/semantic-poc/controls_semanticlayer.txt

The manifest contains only the module and its runtime Perl libraries. Wait until the update has completed. For a first installation without restarting FHEM, run `reload 98_SemanticLayer` in the FHEM command line before defining the module. For an existing loaded version, restart FHEM to activate updated Perl libraries. No manual copying or additional CPAN dependencies required. Do not register this experimental branch in routine production updates. Prefer a known tested immutable commit in the URL if the branch is being actively changed.

The generator (python3 tools/generate_controls.py) uses committed runtime files, their byte lengths and Git blob IDs. CI generates and tests the manifest via the real FHEM updater on loopback; a push-only job refreshes the branch's tracked manifest after successful tests, without force-pushing. During a development push the branch manifest may temporarily be stale; do not install until the workflow has completed and the manifest is current. No automatic release or installation, and no publication to main.

Define in the FHEM command line:

    define Semantic SemanticLayer matter-fork,enocean,bdkm,doif

The profile argument is optional (default none); select only compatible implementations. All data queries must use FHEMWEB's native XHR fork, including single-device queries:

    curl -G 'http://127.0.0.1:8083/fhem' --data-urlencode 'cmd=get Semantic coverage' --data 'XHR=1' --data 'asyncCmd=1' --data-urlencode "fwcsrf=$CSRF"

Use the actual authorized FHEMWEB URL, authentication and CSRF token. Replace coverage with inventory, device <name>, relations <name> or search followed by exact filters. A direct synchronous get is deliberately rejected. The guard checks FHEM's fhemForked flag and the FHEMWEB isChild client flag before any inventory traversal, including when a fork fails. No private HTTP server, background process, cache or timer. Each query currently analyzes the full authorized inventory in the child, then returns the requested result. Forking itself still costs time and memory; measure on the actual installation. The existing FHEMWEB infrastructure owns child lifecycle and concurrency; no new module rate limiter.

The initial API requires device authorization for every non-temporary device, including ignored ones, to avoid leaking cross-device names through relationships. Temporary and ignored devices are omitted from the snapshot. Use a trusted dedicated FHEMWEB endpoint; a device-scoped user cannot query the whole inventory by granting access to Semantic alone. This is intentionally a full-inventory API, not per-device ACL redaction. Successful results are JSON; errors follow FHEM's text-return convention (HTTP 200 alone does not establish success).

- inventory: existing schemaVersion/profile/coverage/devices envelope.
- coverage: schemaVersion/profile/coverage.
- device: schemaVersion/profile/device object.
- relations: schemaVersion/profile/device name/incoming/outgoing arrays, plus referenceHints if present.
- search: exact selectors on classified points only, e.g. `get Semantic search property=temperature subject=domesticHotWater role=measurement`. At least one of property, subject, role is required. Optional type and room match exact module type and individual comma-separated room label (one whitespace-free argument); all filters are ANDed. Default offset=0, limit=25 (1–50). Returns schemaVersion/profile/totalMatches/offset/limit/returned/matches and nextOffset when more results exist. Each match has device, type, attributes and point (including provenance). Ordering follows inventory device/reading order; separate pages are separate snapshots. Unknown/unclassified readings remain available via inventory and device; zero matches is not proof of absence. No live values, name guessing, ranking, or automatic disabled-device exclusion. Native FHEM byte-mode metadata is decoded before comparison and serialization; Unicode mode is preserved. Invalid UTF-8 metadata returns an explicit error.

### Dedicated read-only command

For a command-restricted FHEMWEB endpoint, use `semanticSearch <device> <filters>` instead of `get <device> search <filters>`. The response and selectors are identical; the command checks the exact target type directly in the asynchronous FHEMWEB child. It never dispatches a general GET. FHEM's normal command authorization applies to the distinct command name `semanticSearch`, in addition to the existing full-device authorization requirement. An existing jsonlist2-only listener can explicitly allow `jsonlist2,semanticSearch` without granting get, set, or Perl. Keep all other authorization and transport settings unchanged. The command is registered when the module is loaded (by define or reload).

Example HTTP query (use the actual authorized endpoint and CSRF token):

    curl -G 'http://127.0.0.1:8083/fhem' --data-urlencode 'cmd=semanticSearch Semantic property=temperature role=measurement' --data 'XHR=1' --data 'asyncCmd=1' --data-urlencode "fwcsrf=$CSRF"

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

- devices: original name, technical type if available, selected raw attributes, points (one per exported reading except Matter input-only provenance), relations.
- points: original reading name and status (unresolved or partial); a matched profile adds property, role, source, unit if applicable, and sourceProfile for EnOcean. Role distinguishes measurement, state and setpoint. Partial does not assert validity of a current measurement. BDKM points additionally carry the resource path and its technical subject; units are copied from the gateway-reported IDS resource UNIT when supplied, without conversion. Matter brightness/pct collisions require the Value of the hidden .matterReadingSources reading in the input. The original source metadata (including BDKM runtime maps) is not copied to the output. Standard jsonlist2 omits nested Internals and normally hides dot readings; use a read-only targeted metadata export to supply them.
- relations: explicit IODev references (type ioDevice) and, when enocean is enabled, configured temperatureReference and temperatureSetpointReference links. All carry target, source and status. EnOcean links additionally carry targetReading and, when unresolved, reason missingDevice or missingReading. Resolved means the referenced device and, where specified, reading exist in the snapshot. Self references are retained without recursive traversal. Resolution does not prove a live dependency, valid value, physical topology or availability.
- DOIF relations (opt-in): exact references from Internals.readings.all, Internals.internals.all and Internals.trigger.all; types doifConditionReading, doifConditionInternal, doifConditionDevice. Unavailable internal metadata is marked internalNotInSnapshot, not a confirmed missing internal. Dynamic $DEVICE references remain unresolved with reason dynamicTarget, not missingDevice. These lists are partial, not a complete dependency graph.
- referenceHints (DOIF only): cached e_ reading names, with all matching candidates (reading, internal, possibleStateInternal, events) and status uniqueCandidate, ambiguous or unmatched. An absent STATE internal can only be a possibleStateInternal. Hints are not counted as resolved relations or used to infer current configuration, physical meaning or command effects.
- originHint (optional point field): for A5-20-01/hvac.01, roomTemp is the actuatorSensor field; temperature is marked configuredReference only when temperatureRefDev is present. Hints describe intended/configured origin, not verified live value provenance. Missing metadata is not evidence of local origin.
- coverage: devices, readings, classifiedReadings, unresolvedReadings, devicesWithClassifiedReadings, resolvedRelations, unresolvedRelations. Counts include technical and disabled entries in the input; these are coverage, not accuracy metrics.
- profile: explicitly selected profile. No command execution, no writes to FHEM, no cached live values.

## Next steps

1. Validate Matter provenance, BDKM runtime resource metadata and DOIF parsed references against representative private inventories; expand profiles as justified.
2. Verify module compatibility and classification accuracy separately.
3. Refine the minimal schema with subject, location and relationships only where evidence exists.
4. Validate the native read-only SemanticLayer module on a separate FHEM instance and measure fork overhead and query performance.
5. Demonstrate value with independent consumers, including MCP, without binding the model to them.

The official FHEM module template is the preferred starting point. The native module and offline libraries follow its FHEM/, lib/ and t/FHEM conventions. The experimental updater manifest is provided on the PoC branch. Stable release packaging remains deferred.

See AGENTS.md, AGENTS-SEMANTIC.md and docs/evidence.md. Shared rule synchronization is not yet registered centrally.

License: GPL-2.0-or-later.
