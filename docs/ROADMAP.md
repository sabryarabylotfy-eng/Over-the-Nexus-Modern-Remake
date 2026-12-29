# Roadmap

## Vision

A personal, offline, PC-first Godot 4.8 remake inspired by *Yu-Gi-Oh! 5D's: Over the Nexus*. Preserve the original story/world as the spine, with clearly classified expanded and optional content. The target is a complete local experience, not an online client or a commercial release. Duels use the authentic OCG rules engine behind a modern, readable, card-first presentation; monsters remain cards, with bespoke 2D/card-led Ace summon cinematics where appropriate.

The formal roadmap remains **Phase 1 of 5 — Game Foundation** until the first full Crash Town mission-to-real-duel-to-return-and-save loop is playable.

## Phase 1 — Game Foundation

- [x] Godot 4.8 project foundation, third-person controller/camera, Crash Town greybox, garage landmark, and world boundaries.
- [x] NPC interaction, dialogue presentation, garage quest trigger, objective HUD, and pause menu prototype.
- [x] Offline SaveManager foundation with first-run, valid-save-preservation, corrupt-save-preservation, and functional-flow tests.
- [x] Data-driven content architecture, stable IDs, runtime registry prototype, legacy quest-ID migration, and quest prerequisite gate.
- [x] Authoring/runtime content validation foundations for references, prerequisite cycles, dialogue choice IDs, required-area reachability, optional-content isolation, and localized runtime source-of-truth loading (PR #55).
- [ ] Complete the Crash Town mission-to-duel-to-return-and-save loop with the native engine driving actual player actions.
- [ ] Refine Crash Town lighting, materials, landmarks, atmosphere, and navigation after graphical QA.
- [ ] Approve and implement the 5D's-inspired character/environment art direction with original or properly licensed assets.

## Phase 2 — Native Duel Engine and Player-Facing Duel UI

- [x] Pin Project Ignis ocgcore, matching CardScripts, BabelCDB, and godot-cpp revisions.
- [x] Build the native OCG core and C bridge for Linux x86_64.
- [x] Build and load the Godot 4.8 GDExtension in its isolated proof project.
- [x] Pass wrapper validation and deterministic real-duel proofs (three native-bridge seeds plus the in-Godot GDExtension proof), each ending with a winner.
- [x] Verify all 4,058 legacy card passcodes resolve in the pinned BabelCDB export.
- [x] Verify all 3,827 legacy entries marked as scripted have a matching official/pre-errata Lua file; 231 no-script entries are legacy Normal Monsters.
- [ ] Build and test the native core/bridge/GDExtension for Windows x86_64, the first PC target. The current native proof is Linux-only.
- [ ] Load the native extension from the main game project; the current proof runs in the nested native test harness.
- [ ] Add a Godot DuelController that drives the player-facing UI from native prompts, responses, messages, field state, and legal actions.
- [ ] Replace presentation-only summon/phase simulation with real engine-driven actions.
- [ ] Exercise legacy decks, card effects/chains, battle, LP changes, win/loss, and save/reload from the actual game flow.
- [ ] Add deterministic offline opponent decision-making and NPC duel personalities.

## Phase 3 — Legacy Cards, Decks, and Collection

- [x] Preserve the 4,058-passcode legacy card-pool manifest and 305 legacy decks.
- [x] Preserve main/extra/side arrays, duplicate entries, and zero-slot placeholders in the imported deck data.
- [x] Verify all non-zero legacy card passcodes resolve in the pinned BabelCDB export.
- [x] Verify all 3,827 expected legacy effect-script files exist in the pinned CardScripts revision.
- [x] Add a curated ten-card identity/presentation sample; it is a sample, not the full card browser.
- [ ] Build a searchable full card catalog using the complete legacy metadata.
- [ ] Build a read-only browser for all 305 legacy decks, then a deck editor with legality/slot validation.
- [ ] Connect selected legacy decks to the native duel engine and report unsupported/aliased/zero slots without guessing.
- [ ] Add local card images only from user-provided or properly licensed assets; no ripped art in Git or releases.
- [ ] Add collection, rewards, shops, and progression after the first real duel loop is stable.

## Phase 4 — Full Story and World Build-out

- [ ] Rebuild original areas and connect them through validated area-unlock edges.
- [ ] Implement the original story path and its required characters/events first.
- [ ] Add explicitly classified expanded-canon material that does not contradict the original.
- [ ] Add optional side quests, challenges, encounters, and rewards that never block the main story.
- [ ] Add localization beyond the initial English catalog.

## Phase 5 — QA and Final Preparation

- [ ] Run full story, quest, save migration, and duel regression suites.
- [ ] Validate every required area is reachable and every main quest can be completed without optional content.
- [ ] Expand card-effect/chain coverage and verify legacy deck imports in actual duels.
- [ ] Optimize performance and verify Windows x86_64 compatibility.
- [ ] Prepare a local offline PC build only after the complete gameplay loop passes.

## Immediate execution order

1. **Issue #83 / PR #100:** complete the strict per-seat audience boundary, exact validation for addressed and PUBLIC frames, LOCATION validation, prompt ownership/replay and response-shape checks, and robust host prompt lifecycle. Unknown/malformed data must fail closed. Production GDScript must not receive raw `process()`, `respond()`, or caller-selected `query_location(viewer,...)`.
2. **Production cutover:** connect the safe seat surface to the actual Godot duel session/controller. Native C harness success alone is not production integration.
3. **Crash Town loop:** wire the real duel to NPC/quest flow; prove win and loss, return, and save/reload/recovery in the actual game.
4. **Windows target:** build and load the native GDExtension in the exported Windows x86_64 game. Demo EXE/PCK export alone is not native support proof.
5. Only after the loop is stable, expand AI, card/deck UX, story/world content, and polish.

## Duel seat invariant

Engine seat 0 is always the human player; engine seat 1 is always the AI/opponent. Coin toss selects only who starts and never swaps seat identity or ownership.

## Privacy threat model

All in-process GDScript is trusted. The seat boundary is an accidental-leak/API-misuse guard, not hostile-script isolation. Native capability isolation, OS CSPRNG, and a full typed-schema redesign are future hardening, not current cutover blockers. Per-seat redaction, fail-closed unknown/malformed frames, prompt ownership/replay checks, response-shape validation, and raw API removal from production GDScript remain mandatory. The core `OCG_DuelSetResponse` returns void; do not describe it as transactional acceptance.

## Build and validation rules

- Godot 4.8 validation covers import, main-scene startup, functional exploration, content registry, save profiles, duel presentation, and input routing.
- Native bridge/GDExtension workflows run on pull requests **and pushes to main** for their relevant paths. Both workflows use the same pinned BabelCDB/CardScripts revisions and run full legacy data verification.
- Linux GDExtension proof does not imply Windows support or player-facing UI integration.
- Headless CI cannot certify visual quality, input feel, or graphical collision behavior; Pally/Instinct graphical evidence belongs as PR/Team Room attachments only.
- The target runtime is fully offline. Build-time CI may fetch pinned source data, but CDB/Lua payloads remain local/ephemeral and are not committed.
