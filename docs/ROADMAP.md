# Roadmap

## Vision
A personal, independent, offline, PC-first Godot 4.8 remake inspired by *Yu-Gi-Oh! 5D's: Over the Nexus*. The original story/world remains the spine; expanded and optional content must be classified and must not contradict/block required progression. Duels use the authentic OCG engine behind a readable card-first UI. Monsters remain cards, not 3D models; Ace summons can receive original 2D/card-led cinematics.

Formal phase remains **Phase 1 of 5 — Game Foundation** until the first full Crash Town NPC/quest → real duel → win/loss → return → save/reload loop is playable in the actual game.

## Phase 1 — Game Foundation
- [x] Godot 4.8 project foundation, third-person controller/camera, Crash Town greybox, garage landmark, and world boundaries.
- [x] NPC interaction, dialogue, garage quest trigger, objective HUD, and pause menu prototype.
- [x] Offline SaveManager foundation and first-run/valid-save/corrupt-save preservation tests.
- [x] Data-driven content architecture, runtime registry, stable IDs, legacy quest-ID migration, quest prerequisite gate, and localization/validation foundations.
- [x] Native OCG Linux x86_64 build/GDExtension proof foundation and safe per-seat cutover (#100, merged).
- [x] Deck Editor and 30-zone Duel Field presentation merged (#104); Field remains preview-only.
- [ ] Complete the real Crash Town NPC/quest → OCG duel → actual win/loss/draw → return → save/reload/recovery loop.
- [ ] Complete graphical QA and polish of the full exploration/missions loop; maintain approved art direction.

## Phase 2 — Native Duel Engine and Player-Facing Duel UI
- [x] Pin Project Ignis ocgcore, CardScripts, BabelCDB, and godot-cpp revisions.
- [x] Build native OCG core/C bridge/GDExtension for Linux x86_64.
- [x] Load GDExtension in the nested Godot 4.8 proof harness.
- [x] Run deterministic real duels and verify winners through host-bound seat API, seeds 11/22/33.
- [x] Strict per-seat audience filtering, fail-closed frame validation, prompt ownership/replay controls, and removal of raw production GDScript API (#100).
- [x] Main project loads the GDExtension and opens the two-seat host; seat 0 first answer and seat 1 distinct prompt progression proven by #112. This is not a full duel or Field UI.
- [ ] Accept native privacy/response hardening (#109) after Claude's independent B1/B2/B3 review.
- [ ] Rebase DuelController (#106) onto accepted #109; finish D1 full SELECT_CARD min/max/cancel response proof against the native host.
- [ ] Reconcile the safe controller and main-project extension path (#112) after Claude's independent reviews and #106 D1/native rebase.
- [ ] Merge/reconcile strict seat-location decoder (#114) after Claude's independent parser audit, then connect the Duel Field to sanitized live engine state and legal seat-0 prompts/actions. Never infer LP/phase/turn/result from location queries.
- [ ] Complete real player-facing win/loss/return/save behavior.
- [ ] **Only after Deck Editor is merged and the live Field connection is proven:** implement deterministic offline opponent AI and NPC duel personalities for fixed seat 1.
- [ ] Build/test Windows x86_64 GDExtension and prove it loads/duels inside the exported Windows game.

## Phase 3 — Legacy Cards, Decks, and Collection (deferred until AI)
- [x] Preserve the existing 4,058-passcode legacy card-pool manifest and 305 legacy deck definitions as reference data.
- [x] Preserve Main/Extra/Side arrays, duplicate entries, and zero-slot placeholders in imported data.
- [x] Verify 4,058/4,058 legacy passcodes resolve against pinned BabelCDB.
- [x] Verify 3,827/3,827 script-marked legacy cards have matching pinned CardScripts files; no-script entries are Normal Monsters.
- [ ] After Deck Editor is merged, the Duel Field is engine-connected, and the offline opponent AI works: copy selected legacy card records/deck definitions into the new repository using copy-only migration. Never modify the old repository.
- [ ] Validate copied IDs, aliases, Main/Extra/Side classification, script availability, and missing/unsupported entries.
- [ ] Build searchable card catalog and read-only browser for all 305 legacy decks from validated copied metadata.
- [ ] Keep CDB binaries, Lua payloads, ripped card art/game textures/audio/video out of public Git history, releases, and CI artifacts; local-only files remain ignored.
- [ ] Complete legality/banlist policy before describing any imported deck as tournament-legal.
- [ ] Collection/rewards/shops/progression after the real duel loop is stable.

## Phase 4 — Full Story and World Build-out
- [ ] Rebuild original areas and connect them through validated unlock edges.
- [ ] Implement required original story path and characters/events first.
- [ ] Add explicitly classified expanded-canon material without contradicting the original.
- [ ] Add optional side quests/challenges/rewards without blocking the main path.
- [ ] Expand localization beyond initial English catalog.

## Phase 5 — QA and Final Preparation
- [ ] Full story, quest, save migration, duel regression suites.
- [ ] Validate required areas and main quests remain reachable without optional content.
- [ ] Expand effect/chain coverage and test legacy deck imports in real duels.
- [ ] Optimize performance and validate Windows x86_64 compatibility.
- [ ] Prepare an offline PC build only after complete gameplay loop passes.

## Duel seat invariant
Engine seat 0 is always the human player; seat 1 is always AI/opponent. Coin toss chooses only who starts, never swaps seat identity or ownership.

## Privacy threat model
All in-process GDScript is trusted. Seat boundary is an accidental-leak/API-misuse guard, not hostile-script isolation. Native capability isolation, OS CSPRNG and full typed-schema redesign are future hardening, not current cutover blockers. Per-seat redaction, fail-closed unknown/malformed frames, prompt ownership/replay checks, response-shape validation, and raw API removal remain mandatory. Pinned `OCG_DuelSetResponse` returns void; never call it transactional acceptance.

## Validation rules
- Godot 4.8 headless tests cover import, startup, exploration, content, save, UI logic and input routing.
- Native/GDExtension CI and real-duel tests must be checked on exact SHA.
- A native C harness does not prove GDScript controller integration.
- Linux proof does not imply Windows support.
- Windows demo export does not imply Windows GDExtension runtime.
- Headless CI cannot certify visual quality; Pally/Instinct graphical evidence goes on PR/Team Room only.
- Runtime must remain fully offline; CDB/Lua payloads stay local/ephemeral and out of Git.
