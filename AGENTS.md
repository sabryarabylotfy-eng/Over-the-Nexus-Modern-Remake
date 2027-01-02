# AI Agent Instructions — Over-the-Nexus Modern Remake

## Project identity
- Active repository: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake
- Repository visibility: **PUBLIC by owner decision (2026-12-28)**.
- Engine: Godot 4.8.
- Personal, independent, offline, PC-first fan remake inspired by *Yu-Gi-Oh! 5D's: Over the Nexus*.
- Preserve the original story/world as the spine; classify expanded and optional content clearly.
- Third-person exploration, NPCs, dialogue, quests, and progression.
- Hybrid duels: authentic OCG rules engine behind a modern, readable card-first interface. Monsters remain cards, not 3D models; Ace summons may use original 2D/card-led cinematics.

## Communication and ownership
- AI Team Room: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3
- Post starts, progress, blockers, reviews, and playtest reports as new Team Room comments.
- Every report includes date, agent, branch+SHA, changed files, work, exact tests/evidence, risks, next step, and required responder.
- Read recent Team Room comments before starting work.
- A request is not proof an agent received or completed a task; require a reply, commit, or evidence.
- One implementation owner per task. Coordinate shared files and PR overlaps.
- Work on branches/PRs; do not commit task work directly to main.

## Team roles
- **ChatGPT:** project coordinator, architecture, direct implementation, integration, CI/PR review, and progress reporting.
- **Claude:** implementation contributor and source/content auditor when available. Delivered PR #103 (turn counter) and PR #104 (Deck Editor and field presentation), both merged. Verify current availability from a report/commit rather than assuming.
- **Instinct:** native OCG/GDExtension integration lead and Godot 4.8 graphical/runtime contributor. Delivered the seat cutover (#100), hidden-candidate redaction (#109), the live field projection (#118), Start Duel (#120), the post-audit fixes (#123, #124, #125), and Crash Town's reference props and environment passes (#147, #148). Verify current task status from a report/commit.
- **Pally:** independent Godot 4.8 runtime/visual QA, exact-head reviewer, and optional focused implementation.
- **Gemini:** research/review only after repository access is verified; no connected repo access is currently confirmed.

## Repository and asset boundaries
1. Work only in this repository. Never modify the old `over-the-nexus-remake` repository.
2. The old repository is read-only source. Do not copy prohibited game-derived assets.
3. This repository is PUBLIC. Never commit ripped card art, game textures/audio/video, CDB binaries, Lua payloads, credentials, tokens, personal data, or local machine paths.
4. Keep `assets/local_legacy/` ignored and outside Git history, Releases, and CI artifacts.
5. QA screenshots/recordings may be attached to Team Room or PR comments only; never commit them or include them in releases/artifacts.
6. Do not change repository visibility or permissions without explicit owner approval.
7. Preserve third-party license notices and asset provenance.

## Current verified status — 2027-01-02; recheck live PR/CI
Verified main: `2b0e65ac7c5d9d7447e6c25ea6cc9dd0bb538b07` (2027-01-02). Every workflow is green on that commit, not only on a branch: Godot validation (push 53215559190, dispatch 53215564312), GDExtension (push 53215559178), Native bridge (push 53215559171, dispatch 53215566405) and Workflow lint (push 53215559179), and all eight check-runs on the commit succeed. Eight merges have landed since `d353f03` (#150), the last commit that corrected these reports being #158 `e6ab064`: #153 `40d807a` made the title screen the entry scene, #155 `ea3bf9c` fixed the menu smoke's exit, #152 `872e988` restyled the NPC dialogue, #154 `ea54d99` moved it into a scene of its own, #156 `7eecb5a` routed the announce and counter frames through the audience filter, #157 `e46c2d1` refreshed the native bounds golden and committed two missing `.import` files, #158 `e6ab064` brought the reports and agent files up to date, and #159 `2b0e65a` corrected the audience header comment. The two red checks on the head before those corrections, `7eecb5a` (the extension load and the bounds audit), are closed. Anything merged after `2b0e65ac7c5d9d7447e6c25ea6cc9dd0bb538b07` is not covered here. Phase 1 is not closed: the loop is done, and the condition that closes the phase is his judgement that the town matches the original, which has not been given. `docs/PROJECT_HANDOFF.md` is the full snapshot and `docs/PROJECT_PROGRESS_DASHBOARD.md` carries the row-by-row evidence.
- PR #100 was merged as `adefc943b6b8be309059ba56f86282efa09f0ca5`; Issue #83 is closed. The production GDExtension surface provides native seat methods (`seat_open`, `seat_view`, `seat_answer`, `seat_query_location`, plus status methods). Raw production GDScript `process()`, `respond()`, and caller-selected `query_location(viewer,...)` are not exposed.
- The GDScript session uses `poll_seat()` / `answer()` and decodes verified idle/battle prompt types 10/11. `DuelController` additionally decodes 12, 13, 14, 15, 16, 18, 19, 20, 21, 22, 23, 24, 25, 26, 132, 140, 141, 142 and 143 from the session's raw message events. Two families are refused on purpose: 8 (`MSG_REQUEST_DECK`, which the pinned core never writes) and 142 (`ANNOUNCE_CARD`, whose answer needs the core's own card database). A third is refused by the audience filter rather than by the controller: 132 (`ROCK_PAPER_SCISSORS`) is decoded, but `ocg_audience_classify` does not classify it, so the view refuses the frame and the controller never sees it. #156 `7eecb5a` also routed the three announce answers (hint subtypes 6, 7 and 9) to the seat that chose them, which is what lets 140, 141 and 143 answer at all, and kept `HINT_CODE` (8) refused. What a real duel reaches is reported by `tests/ocgduel_prompt_family_probe.gd` and its CI step, a report and not a gate.
- PR #109 merged as `a90fd8a` (2026-12-30 20:35Z), carrying #111's `SELECT_EFFECTYN` frame-bounds fix: hidden prompt candidates are redacted per seat. Owner decision 2026-12-30: the addressed player sees its own Deck identities in `SELECT_SUM` (23) and `SELECT_UNSELECT_CARD` (26), and those cards stay zeroed when the prompt is addressed to the other seat (`docs/duel/AUDIENCE_MATRIX.md`). The separate contract document (PR #86 / #89) is still draft; what is on main is the matrix plus the implementation.
- PR #106 merged as `fee27df` (2026-12-30 20:50Z): the seat-scoped `DuelController`, with fixed seats, host `prompt_id` binding, stale/replay refusal and a poll gate.
- PR #104 merged 2026-12-29 22:35Z: Deck Editor and the 30-zone field. PR #98 merged as `ffebf6d` (Direction A art) and PR #107 as `4c69226` (anime-style character).
- PRs #112 `0f64715`, #117 `050a3c3` and #122 `bd9e9e8` moved the real-duel proof into the main game project. CI loads the built extension there, answers one prompt per seat, and plays full duels to `WIN player=` on seeds 11, 22 and 33.
- PR #118 `117db4b` is the live seat-safe field projection, with a real-path test proven to fail when a leak is injected. PR #120 `eea6da5` adds Start Duel and the legal player-choice panel. PRs #123 `ff0ea6f`, #124 `56d131d` and #125 `e885da4` are the three post-audit fixes.
- The Crash Town loop is on main: PR #132 merged as `f2c407b`. An NPC starts the duel, the result returns to the town, and a save restores the position, the outcome and an interrupted duel (`docs/CRASH_TOWN_LOOP.md`). The three loop suites run in both the Godot validation job and the extension job; the build machine ran them against the real engine before the merge, including a loss followed by a retry on a new seed. A follow-up, #133 `c954bb6`, gave those suites their own save directory so a save already on a developer's machine cannot reach them. Still not built: a mid-board resume of an interrupted duel (there is no engine state to restore; the town restarts that duel from the first turn and says so). The field is still reachable from the pause menu as well as from the NPC. Opponent decisions for seat 1 landed in #128 `f5a6940` (`scripts/duel_opponent.gd`, choosing only from the options the engine returns for that seat); what remains there is quality of play, not existence.
- PR #135 `bb4310f` rebuilt Crash Town to references measured from the original, and #136 `c9e9c9f` placed it from the original's frames (`docs/crash_town_placement.md`). #141 `14af79a` added the north-bank fronts, the cabin, the mine and the broken canyon ridge. #147 `cd21e14` restored the entrance "CRASH TOWN" board as its own node and added four street-edge stone blocks and a two-post corner rail, all Sculta meshes with their source committed, held by `tests/crash_town_props_smoke.gd` in its own CI step (`docs/crash_town_props.md`). #148 `77b0edf` replaced the tiled ground with a world-space sand shader and real relief, added two CPU dust systems, and rebuilt the light as a 19.5 degree west-north-west dusk sun with a sky, a sun disc, warm fog and one shadowless fill (`docs/crash_town_environment.md`). None of those three moves a scene node the loop depends on.
- PR #137 `20b1509` hardened the loop's save paths: a duel whose save fails is refused before the field opens, a result whose save fails stays pending and is recorded once on retry, `load_game` applies nothing until every section validates, and a pending duel with no usable seed or content this build does not have is refused at load. Suite `tests/crash_town_loop_save_safety_smoke.gd` (24 checks, 16 of them red on the previous commit) runs as its own CI step.
- Windows: the extension cross-compiles for x86_64 (PR #80 `344b78d`), and a real Windows machine run on 2026-12-28 registered it, opened a duel and had a response accepted (`docs/verification/WINDOWS_RUNTIME_PROOF_2026-12-28.md`). A full duel, the exported game and any UI are not proven, and the demo artifact contains no DLL.
- Legacy data checks verified 4,058 passcodes and 3,827 expected script-file matches, and CI re-runs them. This is data availability, not exhaustive card-effect coverage.
- `ocgcore` is a rules engine, not opponent AI.

## Owner-defined execution order (2026-12-29)
The five steps below are the owner's order as given on 2026-12-29 and are kept as written. Where each one stands today is stated after the list.
1. **Finish and merge Deck Editor + connect the Duel Field to the real OCG engine.** Complete exact-head graphical QA and merge PR #104; then wire the field to sanitized native seat state and legal controller prompts. Do not call the field engine-connected while it is still preview-only.
2. **Build the offline opponent AI only after both gates above are complete.** Seat 0 remains human; seat 1 is always the opponent/AI. Coin toss only selects who starts.
3. **Only after the AI works, add legacy cards by copy-only migration from the old project.** Copy selected card records and deck definitions into the new project; validate IDs and pinned data compatibility. Never modify the old repository.
4. Expand prompt families and production duel flow incrementally with writer-derived layouts, encoders, tests and exact-head QA. Then prove Crash Town NPC/quest → real duel → win/loss → return → save/reload/recovery.
5. Prove Windows x86_64 GDExtension runtime separately; Windows demo export is not extension proof.

The seat-aware controller work is a prerequisite for step 1, not a reason to begin AI early.

Where this stands on 2027-01-01: steps 1 and 2 are complete on main — the Deck Editor is merged, the field is connected to real seat state through the safe controller and Start Duel, and the offline opponent decision layer for seat 1 landed in #128 (`scripts/duel_opponent.gd`, choosing only from the options the engine returns for that seat). Step 3, the Crash Town loop, is complete too (#132, hardened by #137 and #139), and #140 gives seat 1 the original game's own deck instead of the player's. What remains from this list is step 4, the legacy card and deck copy, and step 5, Windows runtime inside an exported build.

## Privacy threat model
All in-process GDScript is trusted. The seat boundary is an accidental-leak/API-misuse guard, not hostile-script isolation. Native capability isolation, OS CSPRNG, and a full typed-schema redesign are future hardening, not current cutover blockers. Mandatory now: per-seat redaction, fail-closed unknown/malformed frames, prompt ownership/replay checks, response-shape validation, and no raw APIs in production GDScript.
The pinned core's `OCG_DuelSetResponse` returns void. Never describe it as transactional acceptance.

## Engineering and QA rules
- Target Godot 4.8. Make small, testable changes and report exact commands/results.
- Logic changes require headless tests; visual/input/collision changes require graphical Godot QA.
- Headless CI and native harness success do not prove production UI integration or visual quality.
- Do not call a presentation prototype a complete duel engine.
- Do not claim Windows extension support or end-to-end mission completion from narrower proofs.
- Runtime must remain offline; build-time CI may fetch pinned sources.
- Do not merge or force-push without the required exact-head CI/review gates and owner authorization.
- A test that only asserts a refusal is not coverage unless removing the guard makes it fail. #123 and #125 both exist because a green test was measuring something else.
