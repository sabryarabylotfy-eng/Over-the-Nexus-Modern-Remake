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
- [x] Presentation prototype turn counter fix (#103, merged; no rules behavior).
- [ ] Load the safe GDExtension from the main game project and prove its actual runtime path.
- [ ] Port DuelController onto `poll_seat()/answer()` with prompt ownership, fixed seats, and UI-safe projections.
- [ ] Complete Crash Town mission-to-duel-to-return-and-save loop with real engine actions and win/loss.
- [ ] Graphical QA and polish the full exploration loop; maintain approved art direction.
  - Approved: direction A ("Denim Duelist"), chosen by the owner on 2026-12-28 (Telegram message 8162867175) from `docs/art/art-direction-sheet.png` and recorded in `docs/art/CHARACTER_DIRECTION_A.md`. Implementation in progress: styled stand-ins and the town palette on `instinct/art-direction-a` (PR #98). Real character models are still ahead, so the item stays open.

## Phase 2 — Native Duel Engine and Player-Facing Duel UI
- [x] Pin Project Ignis ocgcore, CardScripts, BabelCDB, and godot-cpp revisions.
- [x] Build native OCG core/C bridge/GDExtension for Linux x86_64.
- [x] Load GDExtension in the nested Godot 4.8 proof harness.
- [x] Run deterministic real duels and verify winners through host-bound seat API, seeds 11/22/33.
- [x] Strict per-seat audience filtering, fail-closed frame validation, prompt ownership/replay controls, and removal of raw production GDScript API (#100).
- [ ] Merge Deck Editor and complete its field presentation QA (#104).
- [ ] Load/validate the safe native extension in the main game project.
- [ ] Connect the Duel Field to sanitized live engine state and legal prompts through the safe seat controller.
- [ ] Complete real player-facing win/loss/return/save behavior.
- [ ] **Only after Deck Editor is merged and the field is engine-connected:** implement deterministic offline opponent AI and NPC duel personalities for seat 1.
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
