# Project Progress Dashboard

> Tracking-only document. Latest verified update: **2027-01-01**, main `20b1509f7228dfc8ad3f19740e9551a2dd7cec4b`.
> Every status line below was read on that tree, and the file, test or CI job named beside it is where the claim can be checked. This dashboard is not a weighted completion percentage; it separates merged work, automated CI, graphical QA and unverified integration.
> Twelve merges have landed since the previous revision of this file named `e885da4` (2026-12-31): #126 through #137. What that revision said about a two-line phase gate, a missing opponent layer and an unhardened save was true then and is not true now.

## Approved project direction
- Fidelity: expanded; original story/world is the spine.
- World: hybrid; rebuild original areas and add compatible optional expansion.
- Duels: hybrid; authentic OCG rules with modern readable card-first presentation.
- Platform: PC first, offline, single-player.
- No 3D monster models; Ace summons may use original 2D/card-led cinematics.
- Repository is PUBLIC by owner decision (2026-12-28); public visibility does not license redistribution of protected assets.

## Current phase: Phase 1 closed on the loop (owner decision, 2027-01-01)
**Phase 1 of 5 (Game Foundation) is closed.** The owner settled the finish line on 2027-01-01: the phase closes on the playable loop - Crash Town NPC/quest -> real OCG duel -> win/loss -> return to the world -> save/reload/recovery - which #132 built and #137 hardened so a failed save cannot lose a result or open a duel a restart would forget.

The second reading this document used to record, a comparison of a generated town against the hand-built one, was **dropped rather than run**. It is not a gate, and no comparison is owed.

One Phase 1 item stays open as ordinary work rather than as a gate: graphical QA and polish of the exploration loop, which waits on real character models (see the art direction row below).

The formal phase is therefore **Phase 2 of 5 (Native Duel Engine and Player-Facing Duel UI)**. Its own checklist in `docs/ROADMAP.md` is complete on main, so the next milestone is the owner's to name; this document does not invent one.

## Latest verified baseline

| Area | Status | Evidence / limitation |
|---|---|---|
| OCG per-seat boundary | Merged and proven | PR #100 `adefc943...`; Issue #83 closed. Production GDScript reads through `OCGDuelSession.poll_seat()` and answers through `answer()`; raw `process()`, `respond()` and caller-selected `query_location(viewer,...)` are absent from the production wrapper (`native/ocg_gdextension/README.md`). |
| Hidden-card redaction | Merged and proven | PR #109 `a90fd8a` (2026-12-30 20:35Z), which carries #111's `SELECT_EFFECTYN` bounds fix. Owner decision 2026-12-30: a player sees its **own** Deck identities in `SELECT_SUM` (23) and `SELECT_UNSELECT_CARD` (26); the same cards are zeroed when the prompt is addressed to the other seat. Evidence: `docs/duel/AUDIENCE_MATRIX.md` and the native `test_audience.c`, exercised by the "Audit native audience store bounds" step of the GDExtension job. The separate contract *document* (PR #86 / #89) is still open draft; what is on main is the matrix plus the implementation. |
| Seat-scoped DuelController | Merged | PR #106 `fee27df` (2026-12-30 20:50Z). Fixed seats, host `prompt_id` binding, stale/replay refusal, poll gate, fail-closed unknown families. Contract: `docs/DUEL_CONTROLLER.md`. |
| Deck Editor + field presentation | Merged | PR #104 (merged 2026-12-29 22:35Z): `scripts/deck_editor.gd`, `scenes/deck/deck_editor.tscn`, `tests/deck_editor_smoke.gd`, and the 30-zone field. No banlist or effect text. |
| Main-project GDExtension load | Proven in CI | PRs #112 `0f64715`, #122 `bd9e9e8`. The "Load the extension from the main game project" step stages the built library and `ocg/` data, runs a real import, asserts the descriptor is in `.godot/extension_list.cfg`, then passes the load smoke. |
| Real duel from the main project | Proven in CI | PR #112 `tests/ocgduel_real_duel_in_project.gd` (one answer per seat, then a distinct host-owned prompt); PR #117/#122 restored `tests/ocgduel_full_duel_in_project.gd`, which the "Play full duels from the main game project" step drives to `WIN player=` on seeds 11, 22 and 33. |
| Live seat-safe field projection | Merged and proven | PR #118 `117db4b`. `OCGFieldProjection.snapshot(duel, viewer)` reads `seat_query_location()` only, with two independent identity guards (native redaction plus `_card_code()` returning 0 unless the card is marked `identified`). `tests/ocg_field_projection_real.gd` runs it against the real library and is proven able to fail when a leak is injected. |
| Start Duel and player-facing live duel | Merged and proven | PR #120 `eea6da5`. "Start Duel" in `scripts/duel_field.gd` opens a real duel with the saved deck, shows the engine's own legal options bound to the prompt id, and submits the player's pick. `tests/duel_field_live_smoke.gd` presses a button with real mouse input across a poll and asserts the accepted action. |
| Opponent decisions (seat 1) | **Merged and proven** | PR #128 `f5a6940`. `scripts/duel_opponent.gd` drives seat 1 through the same `DuelController` the player uses, so every action comes from the engine's own option list for that seat and is bound to the host's prompt id. Deterministic; no RNG, no state between prompts. Proven on the full pinned card set on seeds 11, 22 and 33, where the opponent answered 160+ prompts in a duel that reached a winner. |
| LP display | **Merged and proven** | PR #128. `scripts/ocg_duel_status.gd` computes LP from the engine's own notifications: `MSG_DAMAGE` (91), `MSG_RECOVER` (92) and `MSG_PAY_LPCOST` (100) as deltas, `MSG_LPUPDATE` (94) as an exact value, starting from the host's documented 8000 (`native/ocg_bridge/ocg_bridge.c`). The seat projection still carries no LP of its own; the field no longer shows an unknown, it shows the engine's number. |
| Phase and turn display | **Merged and proven** | PR #128. `MSG_NEW_TURN` (40) and `MSG_NEW_PHASE` (41) drive a turn/phase strip beside the player's LP. The phase row in `scripts/duel_prototype.gd` is still prototype-only and unrelated. |
| Duel result | **Merged and proven** | PR #128. `MSG_WIN` (5) drives the banner: DUEL OVER — YOU WIN / RIVAL WINS / DRAW. The final board is kept, the final LP stays on both labels, and Start Duel is re-enabled. No mission return path yet. |
| Prompt families | Partial, fail-closed | The session decoder handles `SELECT_BATTLECMD` (10) and `SELECT_IDLECMD` (11); the controller also decodes 12, 13, 14, 15, 16, 18, 19, `SELECT_TRIBUTE` (20) and `SELECT_UNSELECT_CARD` (26) from raw events. Still refused: 8, 21-25, 132 and 140-143, none of which this deck produces. Any refused family becomes `STATE_UNSUPPORTED` and the duel stops without submitting. See `docs/DUEL_CONTROLLER.md`. |
| NPC/quest → duel → return | **Done** | PR #132 `f2c407b`: the street challenger starts the duel, the field reports the engine's own result back, and the town restores the place. Proven against the real engine on the build machine: a win and a loss, and a retry after a loss on a new seed. Draft PR #91's pending-duel marker semantics are adopted and its fake-driver seam is superseded (`docs/CRASH_TOWN_LOOP.md`). |
| Save and recovery | **Done** | PR #132 `f2c407b`: `SaveManager` schema 2 persists completed quests, the town position, the pending duel, the last result and each duel's outcome, and a schema 1 file still loads (`docs/SAVE_SYSTEM.md`). A reload restores the position and the outcome; an interrupted duel is restarted from the town with the same seed, not resumed mid-board. #133 `aeaddd6` isolated the suites' saves from the player's slot. |
| Crash Town rebuild | **Merged and verified** | PR #135 `bb4310f`: the town is rebuilt to references measured from the original - dirt streets, plaster fronts with veranda decks, the cross plan read off the game's own minimap, cliffs with real bulk behind the hideout, a faceted floating savepoint crystal, and name tags drawn only inside the interaction radius. Verified on that head with the built extension and the full pinned card set: the challenger interaction runs end to end on the new layout (area notice at 2 m, E opens the offer, live duel, the return position recorded where the player stood and restored with dx 0.000, dz 0.000), name tags hidden at 20 m with only the nearest one visible, roof z-fighting gone. Ten suites pass, the three Crash Town suites included. |
| Town placement pass | **Merged** | PR #136 `c9e9c9f`: placement from the frames cited in `docs/crash_town_placement.md`, and the arcade's black voids became glazed arched windows in white stone. No scene geometry node is renamed or moved, so the loop's NPC, quest-trigger and savepoint paths and positions are unchanged. Same suites on that head, clean `(ERROR\|WARNING)` grep. |
| Save failure paths | **Merged and proven** | PR #137 `20b1509`: a duel whose save fails never opens the field (the request is refused and the pending duel and town anchor roll back); a result whose save fails stays pending, says so, and is recorded exactly once when retried; `load_game` validates every section and applies the whole load once at the end, so a corrupt position can no longer wipe quest progress; a pending duel with no usable seed, an unknown NPC or a mismatched duel id is refused at load. Test `tests/crash_town_loop_save_safety_smoke.gd`, 24 checks: 16 fail on `c9e9c9f`, all 24 pass on `20b1509`. It runs as its own CI step on every push. |
| Windows native extension | Partly proven | The extension cross-compiles for x86_64 (PR #80 `344b78d`) and a real Windows machine run on 2026-12-28 registered it, opened a duel, decoded a prompt and had a response accepted (`docs/verification/WINDOWS_RUNTIME_PROOF_2026-12-28.md`). Not proven: a full duel, the exported game, or any UI. The demo artifact contains no DLL, so the shipped demo cannot start a live duel. |
| Legacy data | Verified availability | 4,058 passcodes resolved; 3,827 script-marked entries have matching files, re-checked in CI by `tools/verify_card_catalog.py`. Not exhaustive effect-execution proof. |
| Art direction | Merged | Direction A (PR #98 `ffebf6d`) and the anime-style character (PR #107 `4c69226`); graphical judgement stays a human gate. |

## What a person can do in the build today
Open the project in Godot 4.8 with the extension built and `ocg/cards.bin` plus `ocg/scripts/` staged, open the pause menu, choose **Duel Field Preview**, press **Start Duel**. Seat 0 is the player: the panel lists the engine's real legal actions and the board is projected from the player's own seat. Seat 1 is the opponent, driven through the same controller, so the duel plays to a winner: LP, turn and phase are on screen while it runs, and the result stays on screen when it ends. Without the built extension the button reports that the native extension is not installed and the preview still works.

In Crash Town the same duel comes from the world rather than the menu: walk the rebuilt town, stand near the street challenger until the name tag appears, press E to accept the offer, and the field opens a real duel. The win or loss is reported back to the town, and **Back to town** returns the player to the exact spot they stood on. Quitting and reloading restores the position, the win and the completed quest, and an interrupted duel is offered again from the town with the same seed. If the save cannot be written, the duel is refused before the field opens rather than played and forgotten.

## Execution order, now that the stated gate is open
The owner's order said the offline opponent AI may begin only after the Deck Editor is merged and the field is engine-connected. Both are now true on main (#104 merged; #118 and #120 on main). So, in the owner's own sequence:
1. ~~**Offline opponent decisions for seat 1**~~ — done (#128). Seat 0 stays human; the coin toss only chooses who starts. What remains is better play and the families still refused.
2. Copy selected legacy card records and deck definitions from the old repository, copy-only, after the AI works.
3. ~~Finish the NPC/quest → duel → win/loss → return → save/reload loop.~~ — done (#132), and hardened against a failed save (#137).
4. Prove Windows x86_64 extension runtime inside an exported build separately.

## Evidence discipline
- Do not infer project completion from the number of closed PRs.
- Do not report impression-based percentages.
- A review request is pending until the reviewer posts exact-head PASS/FAIL.
- A headless test does not prove visual quality; a C harness does not prove production GDScript integration.
- A successful Windows demo export does not prove native extension support.
- A fake duel driver does not prove real duel flow.
- A test that only asserts "not ok" is not coverage unless removing the guard makes it fail. Two of this week's fixes (#123, #125) exist because a green test was measuring something else.
- QA screenshots and recordings belong as PR/Team Room attachments only, not in Git, artifacts or releases.

## Recent verified changes (main, newest first)
- 2027-01-01: #137 `20b1509`: a failed save refuses the duel or keeps the result pending instead of losing it; a load applies nothing until every section validates. 24-check failure-path suite, proven red on the previous commit.
- 2027-01-01: #136 `c9e9c9f`: town placement from the original's frames, arcade glazing, `docs/crash_town_placement.md`.
- 2026-12-31: #135 `bb4310f`: Crash Town rebuilt to the measured plan of the original, with the challenger loop re-verified on the new layout.
- 2026-12-31: #134 `7ecb036`: the loop's own documentation - what it does and what it still does not do.
- 2026-12-31: #133 `c954bb6`: the Crash Town suites save to their own directory instead of the player's slot.
- 2026-12-31: #128-#132: opponent decisions, LP/phase/result projection, duel determinism, bounded CI steps, and the NPC/quest → duel → return → save loop itself.
- 2026-12-31: #125 `e885da4`: the below-minimum submit test now asserts the internal guard's own reason; proven to fail when the minimum check is removed.
- 2026-12-31: #123 `ff0ea6f`: the prompt panel is rebuilt only when its fingerprint changes, so a real click lands and the refusal message survives a poll.
- 2026-12-31: #124 `56d131d`: the GDExtension job runs when the field scene or the location decoder changes.
- 2026-12-31: #120 `eea6da5`: Start Duel, legal player choices, live field smoke.
- 2026-12-31: #118 `117db4b`: live seat-safe field projection with a real-path redaction proof.
- 2026-12-30: #112 `0f64715`, #117 `050a3c3`, #122 `bd9e9e8`: the real-duel proof moved into the main game project, and the full-duel proof restored on three seeds.
- 2026-12-30: #109 `a90fd8a`, #106 `fee27df`: hidden-candidate redaction and the seat-scoped controller.
- 2026-12-30: #93 `d5eda45`: the Windows runtime verdict, including what that run does not prove.
