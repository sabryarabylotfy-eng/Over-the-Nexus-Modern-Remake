# Roadmap

## Vision
A personal, independent, offline, PC-first Godot 4.8 remake inspired by *Yu-Gi-Oh! 5D's: Over the Nexus*. The original story/world remains the spine; expanded and optional content must be classified and must not contradict/block required progression. Duels use the authentic OCG engine behind a readable card-first UI. Monsters remain cards, not 3D models; Ace summons can receive original 2D/card-led cinematics.

**Phase 1 of 5 — Game Foundation — is not closed.** The loop written here since 2026-12-28 is done: the Crash Town NPC/quest → real duel → win/loss → return → save/reload loop is playable on main (#132) and hardened so a failed save cannot lose a result or open a duel a restart would forget (#137, #139). The condition that closes the phase is the owner's judgement that the town matches the original, and that judgement has not been given.

The formal phase is therefore **Phase 1 of 5**, not Phase 2. Phase 2's checklist below is complete on main except the Windows exported build, which is why the work has run ahead of the phase line. One Phase 1 item is open as ordinary work, not as a gate: graphical QA and polish of the exploration loop, which waits on real character models.

This file is the phase plan. `docs/PROJECT_PROGRESS_DASHBOARD.md` carries the verified baseline row by row, and `docs/DEVELOPMENT_PLAN.md` is the original planning record, kept for history and superseded by this file. The claims here were checked against main `e46c2d1b50ca2d342c9a676a23cfe380095b9bf8` on 2027-01-02; anything merged after that commit is not covered, so re-read the tree before relying on a checklist item.

## Phase 1 — Game Foundation
- [x] Godot 4.8 project foundation, third-person controller/camera, Crash Town greybox, garage landmark, and world boundaries.
- [x] NPC interaction, dialogue, garage quest trigger, objective HUD, and pause menu prototype.
- [x] Offline SaveManager foundation and first-run/valid-save/corrupt-save preservation tests.
- [x] Data-driven content architecture, runtime registry, stable IDs, legacy quest-ID migration, quest prerequisite gate, and localization/validation foundations.
- [x] Native OCG Linux x86_64 build/GDExtension proof foundation and safe per-seat cutover (#100, merged).
- [x] Presentation prototype turn counter fix (#103, merged; no rules behavior).
- [x] Load the safe GDExtension from the main game project and prove its actual runtime path (#112 `0f64715`, #117 `050a3c3`, #122 `bd9e9e8`; the CI job stages the library into the main project, asserts the descriptor is registered and plays real duels there).
- [x] Port DuelController onto `poll_seat()/answer()` with prompt ownership, fixed seats, and UI-safe projections (#106 `fee27df`, #109 `a90fd8a`; contract in `docs/DUEL_CONTROLLER.md`).
- [x] Complete Crash Town mission-to-duel-to-return-and-save loop with real engine actions and win/loss (#132 `f2c407b`; the opponent layer #128, LP/phase/result projection #128, the return path and save schema 2, and #137's failure paths so a save that cannot be written refuses the duel or keeps the result pending).
- [x] Title screen as the entry scene, with New Game, Continue, Duel Log, Settings, About and Quit wired to the existing quest, loop and save systems (#153 `40d807a`; Duel Log still says duel history is not built).
- [x] English as the interface language with Arabic selectable from the settings panel: the choice persists in `user://settings.cfg`, the layout mirrors for Arabic rather than only the words, and `data/localization/ar.json` carries the same keys as the English catalog (`tests/language_settings_smoke.gd`, parity checked by `tools/content_validate.py`).
- [x] NPC dialogue moved into its own framed panel with the cyan and gold HUD language and a character-by-character reveal (#152 `872e988`, #154 `ea54d99`; no advance sound, no tick under the reveal, and the portrait slot still shows its placeholder).
- [ ] Graphical QA and polish the full exploration loop; maintain approved art direction.
  - Approved: direction A ("Denim Duelist"), chosen by the owner on 2026-12-28 (Telegram message 8162867175) from `docs/art/art-direction-sheet.png` and recorded in `docs/art/CHARACTER_DIRECTION_A.md`. Styled stand-ins and the town palette are merged (#98 `ffebf6d`) and the anime-style character landed in #107 `4c69226`. Real character models are still ahead, so the item stays open.
  - The town's own look moved on 2027-01-01 without closing this item, because it waits on the character models rather than on the environment: #147 `cd21e14` restored the entrance "CRASH TOWN" board and added the street-edge stone blocks and the corner rail the frames show (`docs/crash_town_props.md`), and #148 `77b0edf` replaced the tiled ground with a world-space sand shader with real relief, added two CPU dust systems, and rebuilt the light as a low west-north-west dusk sun with a sky, a sun disc, warm fog and one shadowless fill (`docs/crash_town_environment.md`).

## Phase 2 — Native Duel Engine and Player-Facing Duel UI
- [x] Pin Project Ignis ocgcore, CardScripts, BabelCDB, and godot-cpp revisions.
- [x] Build native OCG core/C bridge/GDExtension for Linux x86_64.
- [x] Load GDExtension in the nested Godot 4.8 proof harness.
- [x] Run deterministic real duels and verify winners through host-bound seat API, seeds 11/22/33.
- [x] Strict per-seat audience filtering, fail-closed frame validation, prompt ownership/replay controls, and removal of raw production GDScript API (#100).
- [x] Merge Deck Editor and complete its field presentation QA (#104, merged 2026-12-29).
- [x] Load/validate the safe native extension in the main game project (#112, #117, #122).
- [x] Connect the Duel Field to sanitized live engine state and legal prompts through the safe seat controller (#118 projection, #120 Start Duel and prompt panel; proven by `tests/ocg_field_projection_real.gd` and `tests/duel_field_live_smoke.gd` in CI).
- [x] Complete real player-facing win/loss/return/save behavior (#132 `f2c407b`, #137 `20b1509`; the field reports the engine's own result, the town restores the place, and a failed save never loses the result).
- [x] **After Deck Editor is merged and the field is engine-connected:** deterministic offline opponent AI for seat 1 (#128 `f5a6940`; what remains is quality of play and the prompt families still refused, not existence).
- [ ] Build/test Windows x86_64 GDExtension and prove it loads/duels inside the exported Windows game.

## Phase 3 — Legacy Cards, Decks, and Collection (unblocked: the Deck Editor, the engine-connected field and the opponent AI are all on main)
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
All in-process GDScript is trusted. Seat boundary is an accidental-leak/API-misuse guard, not hostile-script isolation. Native capability isolation, OS CSPRNG and full typed-schema redesign are future hardening, not current cutover blockers. Per-seat redaction, fail-closed unknown/malformed frames, prompt ownership/replay checks, response-shape validation, and raw API removal remain mandatory. The exact shape a hidden opponent record must take, and the code and line that enforce it, are written down in `docs/DUEL_ENGINE_INTEGRATION.md`. Pinned `OCG_DuelSetResponse` returns void; never call it transactional acceptance.

## Validation rules
- Godot 4.8 headless tests cover import, startup, exploration, content, save, UI logic and input routing.
- Native/GDExtension CI and real-duel tests must be checked on exact SHA.
- A native C harness does not prove GDScript controller integration.
- Linux proof does not imply Windows support.
- Windows demo export does not imply Windows GDExtension runtime.
- Headless CI cannot certify visual quality; Pally/Instinct graphical evidence goes on PR/Team Room only.
- Runtime must remain fully offline; CDB/Lua payloads stay local/ephemeral and out of Git.
