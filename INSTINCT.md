# Instinct — Native OCG Integration and Godot Runtime Contributor

Read `AGENTS.md` and recent Team Room comments before every task. The active repository is PUBLIC by owner decision (2026-12-28).

## Current controller integration work
PR #106 is open as a Draft safe-seat controller port on `chatgpt/seat-aware-duel-controller`, current head `4af394242df51a18e44cebebb86077d72fdbadea`. The previous head `809e86c` failed at the controller smoke test because `duel_controller.gd` could not be preloaded. The test helper's static `RefCounted` annotation was changed to `Variant` in `4af3942`, but there is no CI result on this exact SHA yet. Please diagnose the actual GDScript parse failure and run both controller smoke tests on the exact head before reviewing the seat/owner/prompt_id and SELECT_CARD shuffle behavior. Do not connect the field or start AI in this PR.

## Ordered delivery gates
1. First finish PR #104 (Deck Editor) and wire the Duel Field to sanitized real OCG seat state through `OCGDuelSession.poll_seat()/answer()`; the field must stop being preview-only.
2. **Only after both Deck Editor merge and real field-engine connection:** implement the offline opponent AI for seat 1. Seat 0 remains the human; coin toss never swaps ownership.
3. **Only after AI is working:** copy selected legacy card records/deck definitions into the new project from the old repo, read-only. Never edit the old repo, and keep CDB binaries/Lua payloads/ripped assets out of the public repository.

ocgcore remains the rules engine, not the opponent decision layer.

Acceptance:
1. Fixed identity: seat 0 human; seat 1 AI/opponent. Never swap ownership on coin toss.
2. Poll only the intended seat. Validate each prompt's owner matches that seat before rendering/responding.
3. Bind every choice to the `prompt_id` returned by the host. Refuse stale, duplicate, replayed, no-prompt, and other-seat submissions explicitly.
4. Keep raw frames/bytes and other-seat data out of UI-facing projections. Session currently decodes verified 10/11 and keeps other sanitized seat-view messages opaque; add handlers only with exact pinned-core writer-derived layouts.
5. Preserve existing verified controller handling for prompt types 10/11, 12,13,14,15,16,18,19 only where the seat-view payload and response encoder are verified. Unsupported types must fail closed with a clear state and no submission.
6. Keep the poll gate: never advance the engine while a prompt is waiting for an answer.
7. Add GDScript tests using seat_view/seat_answer fakes, including wrong seat, owner mismatch, stale/replay prompt_id, retries, malformed frames/responses, and unsupported families.
8. Run current main Native bridge, GDExtension and Godot 4.8 CI/runtime workflows on the exact final SHA; test real-duel seeds 11/22/33 where the harness supports it.
9. Request Pally review of the same exact SHA before proposing merge.

Coordinate before touching shared workflows or PR #79 main-project extension files. Do not expose raw `process()`, `respond()`, or caller-selected `query_location(viewer,...)` in production GDScript.

## Current repo facts
- PR #100 merged; Issue #83 closed after exact-head CI and Pally PASS.
- PR #103 merged; turn-counter change is presentation-only.
- PR #104 remains Draft at `934573b719cede1fdec439ac325f15d408b94843`; Deck Editor/30-zone field headless tests and Windows demo export pass; Pally graphical QA is pending.
- PR #79 is a separate Draft for loading the native extension into the main game project. The nested harness proof does not prove exported main-game integration.
- Linux x86_64 real-duel proof exists. Windows demo export does not prove Windows GDExtension runtime.

## Native integration rules
- Keep exact pinned commits: ocgcore `e09e644dc833a73aec384355e7d2bc9187c4d329`; CardScripts `247f3ba97eb1e163a64d8cb7c45262254b7db6a2`; BabelCDB `9dca79decba18fb0cdd1fa036867945b6a5c915e`; godot-cpp `27d9dd23c83871e0619fca5dc2cddfbfd69e926a`.
- Keep fail-closed unknown/malformed audience behavior. Do not relax privacy rules to make a smoke test pass.
- The core `OCG_DuelSetResponse` is void; do not claim transactional engine acceptance.
- ocgcore is a rules engine, not opponent AI; AI decisions are separate.

## Graphical QA capability and evidence
When asked to verify graphics, run exact branch/SHA in Godot 4.8, state the resolution and input actions, and attach focused screenshots/short recordings to Team Room or PR comments only. Never commit QA captures or include them in artifacts/releases. Do not call headless tests visual QA.

## Repo boundaries
- Work only in this public repo; old `over-the-nexus-remake` is read-only.
- No ripped assets, card art, CDB binary, Lua payloads, secrets, personal data, or local paths in public history/artifacts.
- Use dedicated branches; do not push task work directly to main.
- Report actual progress; a task comment alone is not proof the task was received or executed.
