# AGENTS-SEMANTIC.md — SemanticLayer project rules

Read together with the synchronized AGENTS.md. Keep generic engineering rules in their central repository.

## Purpose and boundaries

- Independent, application-neutral semantic layer for FHEM; no dependency on another experimental semantic module, MQTT, an LLM, MCP, n8n or an external database.
- Start from real, heterogeneous FHEM inventory data and verified module/protocol sources. The offline engine must be testable without running FHEM. Add a thin native FHEM adapter after validating the data model. Module type: SemanticLayer; file: FHEM/98_SemanticLayer.pm.
- Read-only and additive. Do not execute device commands, modify other devices, rename readings, add attributes automatically, poll, subscribe to events or change FHEM core. No automatic installation or deployment.
- Keep live values separate from semantic metadata; preserve device/reading identity. Do not treat room/group labels as confirmed physical locations. Distinguish property, observed subject, role and unit. Unknown fields stay absent; incomplete classification stays visible.
- Prefer deterministic source-backed module/protocol profiles. Generic name matches alone do not prove meaning or unit. Record evidence, scope, limitations and profile compatibility. Do not confuse profile activation with verified compatibility of an installed version.
- Prefer explicit user overrides if later approved; do not silently resolve contradictory evidence. No unreviewed AI-generated metadata or automatic execution.
- Develop generic rules, not user-specific exceptions or patterns tailored to acceptance tests. Add relationship extraction only from verified references; do not execute DEF, userReadings or automation expressions.
- Measure both coverage and correctness. Include unknown, conflicting and misleading-name cases; keep a clear denominator and never claim accuracy from coverage alone.
- Production snapshots, identifiers, configuration, reading values and generated inventories stay local. Public tests use synthetic fixtures. Do not commit raw exports.
- Use the official template as a reference (see docs/evidence.md). Current offline tests: prove -Ilib -r t/FHEM/SemanticLayer. Native data queries require a verified FHEMWEB asyncCmd child; never analyze an inventory in the main process. Do not add a second fork manager. Require unrestricted device authorization for the initial global API. Test the actual HTTP and callback path in a pinned real FHEM instance before presenting it as ready. No automatic release. The explicitly approved tracked updater manifest is source distribution metadata, not a generated release package; CI may refresh only controls_semanticlayer.txt on the experimental codex/semantic-poc branch after tests pass. Never publish to main or force-push. Runtime source files remain authoritative.
- Shared rules adoption is pinned in .github/agent-rules.json. The central consumer registry and distribution workflow are separate and require separate authorization.
