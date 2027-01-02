# Session Status: 2027-01-02

## Repository and scope
- Active repository: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake (PUBLIC by owner decision, 2026-12-28). Verified main: `e46c2d1b50ca2d342c9a676a23cfe380095b9bf8`, the commit these claims were checked against; anything merged after it is not covered here.
- Old `over-the-nexus-remake` remains read-only; never modify it.
- Engine: Godot 4.8. Personal, offline, PC-first single-player fan remake.
- No ripped card art/game assets, CDB binaries, Lua payloads, credentials, or QA captures in Git history/releases/artifacts.

## Project direction
The original 5D's story/world is the spine; expansion is controlled and classified. Third-person exploration, NPCs, dialogue and quests lead into OCG-backed hybrid duels. Monsters are cards, not 3D models. Ace summons may use original 2D/card-led cinematic presentation. Runtime remains offline.

Seat identity invariant: seat 0 is always the human; seat 1 is always the AI/opponent. Coin toss only determines who starts.

## Where the project actually is
The game opens on the title screen (#153), in English. New Game clears the in-memory quest and loop state and enters Crash Town, Continue is disabled until a `main` save exists and otherwise restores the run through `SaveManager`, Duel Log says duel history is not built, Settings opens the language panel (English or العربية, kept in `user://settings.cfg`, the layout mirrored for Arabic), and About and Quit do what they say. The first thing an NPC shows is the dialogue panel: its own scene, cyan and gold, with the body text typed in character by character and closed with Esc (#152, #154).

There are two ways into the same duel. From the pause menu: **Duel Field Preview**, then **Start Duel**. From the world: walk up to the street challenger in Crash Town, wait for the name tag, press E, and read the offer to the end. Both open a genuine duel through the pinned OCG core, the board is projected from the player's own seat, and the prompt panel offers the engine's own legal actions, each bound to the prompt id the host issued. The redaction is intact in that path: the player's view never learns seat 1's hand or face-down identities, and the real-path test is proven to fail when a leak is injected.

Seat 1 plays too (#128): `scripts/duel_field.gd` drives it through the same `DuelController` the player uses, so the duel runs to a result. The opponent takes the first legal action in a fixed order and can only name an option its own prompt offered; it cannot fabricate a move. Since #140 the two seats are also dealt different decks: the player's deck from the editor, the opponent's taken from the original game's legacy deck for that challenger, resolved in town before the duel is promised. LP, turn, phase and the winner are read from the engine's own public notifications (`scripts/ocg_duel_status.gd`), and a finished duel keeps the final board and states the result.

The result returns to the town (#132): a win completes the quest, a loss leaves it open for a retry, and **Back to town** puts the player back where they stood when they accepted. A reload restores the position, the outcome and the completed quest, and an interrupted duel is offered again from the town with the same seed. A save that cannot be written refuses the duel before the field opens or keeps the result pending (#137), and a completed write is renamed into place from a verified temporary file so a half-written slot never replaces a good one (#139).

## What main contains now
Each line was read on main at `e46c2d1`; the file named is where it can be checked.

- **Seat-only native surface**: PR #100 `adefc943`; Issue #83 closed. `OCGDuelSession.poll_seat()` / `answer()`; no raw `process()`, `respond()` or caller-selected `query_location(viewer,...)` in production GDScript (`native/ocg_gdextension/README.md`).
- **Hidden-card redaction**: PR #109 `a90fd8a`, carrying #111's `SELECT_EFFECTYN` frame-bounds fix. Owner decision 2026-12-30: the addressed player sees its own Deck identities in `SELECT_SUM` (23) and `SELECT_UNSELECT_CARD` (26), and those same cards stay zeroed when the prompt is addressed to the other seat (`docs/duel/AUDIENCE_MATRIX.md`).
- **Seat-scoped DuelController**: PR #106 `fee27df`, with fixed seats, host `prompt_id` binding, stale/replay refusal, poll gate, fail-closed unknown families (`docs/DUEL_CONTROLLER.md`).
- **Deck Editor and 30-zone field**: PR #104 (merged 2026-12-29 22:35Z): `scripts/deck_editor.gd`, `scenes/deck/deck_editor.tscn`, `tests/deck_editor_smoke.gd`.
- **Main-project GDExtension load and real duels**: PRs #112 `0f64715`, #117 `050a3c3`, #122 `bd9e9e8`. CI loads the built extension in the main game project, plays one answered prompt per seat (`tests/ocgduel_real_duel_in_project.gd`), then plays full duels to `WIN player=` on seeds 11, 22 and 33 (`tests/ocgduel_full_duel_in_project.gd`).
- **Live seat-safe field projection**: PR #118 `117db4b`: `scripts/ocg_field_projection.gd`, proven against a real `seat_query_location()` in `tests/ocg_field_projection_real.gd`, with a leak injection that makes that test fail.
- **Start Duel and legal player choices**: PR #120 `eea6da5`: `scripts/duel_field.gd`, exercised by `tests/duel_field_live_smoke.gd` with real mouse input held across a poll.
- **Opponent decisions, LP, phase and result**: PR #128 `f5a6940`: `scripts/duel_opponent.gd`, `scripts/ocg_duel_status.gd`, the turn/phase strip and the result banner, with `tests/duel_opponent_smoke.gd`, `tests/ocg_duel_status_smoke.gd` and `tests/ocgduel_opponent_duel_in_project.gd` in CI.
- **Crash Town loop**: PR #132 `f2c407b`: `scripts/crash_town_loop.gd`, `scripts/town_return.gd`, `scripts/npc_interactable.gd`, save schema 2, and the entry, return and save suites; documented in `docs/CRASH_TOWN_LOOP.md`.
- **Save durability and failure paths**: PR #137 `20b1509` (a failed save refuses the duel or keeps the result pending; a load applies nothing until every section validates) and PR #139 `3ae42564` (temporary file, read back, renamed into place; a failed write rolls back), with #142 `2a7a6a2` giving each write its own temporary file so two processes saving one slot cannot collide. `tests/crash_town_loop_save_safety_smoke.gd` and `tests/crash_town_loop_save_atomicity_smoke.gd` run as their own CI steps.
- **The town itself**: PR #135 `bb4310f` rebuilt it to references measured from the original, #136 `c9e9c9f` placed it from the original's frames (`docs/crash_town_placement.md`), and #141 `14af79a` added the north-bank fronts, the cabin and mine, the broken canyon ridge and awnings that meet their walls; that PR changes `scripts/crash_town_dressing.gd` and `docs/crash_town_placement.md` only.
- **Two decks per duel**: PR #140 `e783878b`: `scripts/duel_decks.gd`, `tests/crash_town_duel_decks_smoke.gd`, `tests/crash_town_duel_pair_real.gd`; the 40-card minimum applies to the player's deck only, by the owner's decision of 2027-01-01.
- **Three fixes after an audit**: PR #123 `ff0ea6f` (the prompt panel is no longer rebuilt on every poll), PR #124 `56d131d` (extension CI path filters), PR #125 `e885da4` (the below-minimum test now covers the guard it names).
- **Entry screen**: #153 `40d807a` made `scenes/menu/title_screen.tscn` the project's `run/main_scene`, hosting `scenes/menu/main_menu.tscn` and answering its `menu_action(id)` signal in `scripts/menu/title_screen.gd`; `scenes/main.tscn` is unchanged. `docs/MAIN_MENU.md` carries the actions and `tests/main_menu_smoke.gd` is the CI step "Main menu entry screen tests".
- **Dialogue box**: #152 `872e988` and #154 `ea54d99` moved the NPC dialogue into `scenes/ui/dialogue_box.tscn` and `scripts/ui/dialogue_box.gd`, with a character-by-character reveal, right-to-left body text for Arabic and a breathing advance triangle. It has no advance sound, no tick under the reveal and no portrait art: the slot shows `assets/ui/portrait_placeholder.png` for every speaker.
- **Audience filter widening**: #156 `7eecb5a` routed the announce answers (hint subtypes 6, 7 and 9) to the seat that chose them, classified `MSG_ADD_COUNTER` (101) and `MSG_REMOVE_COUNTER` (102) as public only for a field zone, classified `MSG_TOSS_COIN` (130) and `MSG_TOSS_DICE` (131), and added the per-type read counter plus `tests/ocgduel_prompt_family_probe.gd`. `HINT_CODE` (8) stays refused.

CI on `e46c2d1`: every workflow is green on the commit itself, not only on a branch. Godot validation (push 53209930690, dispatch 53209935886), GDExtension (53209930659, 53209937952), Native bridge (53209930671, 53209940274) and Workflow lint (53209930680) all succeed, and all nine check-runs on the commit succeed, "Build and load the extension" and "Real duel with real cards" included. The head before it, `7eecb5a`, had those two jobs red at "Load the extension from the main game project" and "Audit native audience store bounds"; #157 `e46c2d1` closed both.

## What is still open, with the evidence that says so
- **Prompt families.** The session decodes 10 and 11; the controller adds 12, 13, 14, 15, 16, 18, 19, 20, 21, 22, 23, 24, 25, 26, 132, 140, 141, 142 and 143. Refused by design: 8 `MSG_REQUEST_DECK` (no writer in the pinned core) and 142 `ANNOUNCE_CARD` (its valid answer needs the core's own card database). 132 `ROCK_PAPER_SCISSORS` is decoded but not classified in `ocg_audience_classify`, so a duel that reaches the toss is refused at the view with "refused frame type 132" before the prompt is rendered. Since #156 `7eecb5a` the view routes the announce answers `HINT_RACE` (6), `HINT_ATTRIB` (7) and `HINT_NUMBER` (9) to the seat that chose them, which is what lets 140, 141 and 143 answer at all, while `HINT_CODE` (8) stays refused. Anything refused ends the session without a submission, and in town that leaves the duel pending rather than inventing an outcome. What a real duel reaches is reported by `tests/ocgduel_prompt_family_probe.gd` in the CI step "Probe each prompt family with a deck built to reach it", which is a report and not a gate; it has not reported 21 or 22 reached, and 132 cannot be attributed to one seat because both seats answer it.
- **Quality of the opponent's play.** `scripts/duel_opponent.gd` takes the first legal action in a fixed preference order. It is deterministic and cannot fabricate a move, and it is not a strong player: no lookahead, no per-NPC personalities, no chain policy beyond the order.
- **Mid-board resume.** The OCG engine keeps no state across a restart, so an interrupted duel is restarted from the town with the same seed and the interface says so (`docs/CRASH_TOWN_LOOP.md`). There is no resumption of a half-played board, and none is claimed.
- **Deck legality.** No banlist and no effect text; the Deck Editor checks structure (40 to 60 main, no unknown cards, no tokens, at most three copies), not tournament legality.
- **Copy-only legacy migration.** The legacy card pool and deck definitions are reference data in this repository, and the opponent already plays the original's decks from it (#140). The Phase 3 copy-only migration and the catalog over it are still ahead (`docs/ROADMAP.md`).
- **Windows runtime in an exported build.** The extension cross-compiles for x86_64 (PR #80 `344b78d`) and registered on a real Windows machine on 2026-12-28, where it opened a duel, decoded a prompt and had a response accepted (`docs/verification/WINDOWS_RUNTIME_PROOF_2026-12-28.md`). A full duel, the exported game and any UI are not proven, and the Windows demo artifact carries no DLL. The Windows build handed over on 2027-01-01 is not in this repository: it is in the owner's Drive in four parts with a README and the hashes, built from `instinct/windows-duel-export` (head `e4404bb`), which is still unmerged.
- **Graphical QA of the loop.** Open as ordinary work, waiting on real character models; it no longer holds any phase gate.
- **Generated town vs hand-built town.** No generator exists on main (`scripts/`, `tools/` and `scenes/` were searched on `14af79a`) and no comparison has been made. Phase 1 is not closed: the loop is done, and the condition that closes the phase is the owner's judgement that the town matches the original, which has not been given. The closed-on-the-loop reading recorded in earlier versions of this file is superseded; `docs/PROJECT_PROGRESS_DASHBOARD.md` carries the accurate section.

## Open pull requests
Four drafts, none of them part of this line of work:
- **#151** `chatgpt/main-menu-duel-record`: its own title-screen implementation plus a duel history, based on `d353f03` and still draft. The entry screen on main is #153's, not this one, and main has no duel history; treat it as a superseded proposal unless it is rebased and reduced to the history feature alone.
- **#91** `instinct/mission-duel-loop`: the mission seam (`scripts/duel_seam.gd`), a challenge record (`scripts/duel_challenge.gd`) and a mission flow (`scripts/mission_duel_flow.gd`) driven by `tests/fake_duel_driver.gd`, plus a pending-duel save marker. Its marker semantics were adopted by #132; the fake-driver seam is superseded and the loop on main runs on the real controller.
- **#89** `chatgpt/correct-hint-audience-contract`: documentation only, stacked on #86.
- **#86** `chatgpt/seat-privacy-contract`: documentation only: `docs/OCG_SEAT_PRIVACY_CONTRACT.md` and `docs/OCG_BRIDGE_EXPOSURE_AUDIT.md`.

#108 (`chatgpt/refresh-phase1-status-after-seat-controller`) was closed unmerged on 2026-12-31. Its versions of the three status documents are superseded by this file, `docs/PROJECT_PROGRESS_DASHBOARD.md` and `docs/PROJECT_HANDOFF.md`.

Closed without merging: #79 (main-project extension load path, superseded by #112/#122), #73 (raw-API controller donor), #110 (standalone duel effects layer).

## Native engine baseline
Pinned revisions, unchanged:
- ocgcore: `edo9300/ygopro-core@e09e644dc833a73aec384355e7d2bc9187c4d329`
- CardScripts: `247f3ba97eb1e163a64d8cb7c45262254b7db6a2`
- BabelCDB: `9dca79decba18fb0cdd1fa036867945b6a5c915e`
- godot-cpp: `27d9dd23c83871e0619fca5dc2cddfbfd69e926a`

Full legacy data verification: 4,058 passcodes resolved; 3,827 script-marked cards have matching files; 231 no-script entries are Normal Monsters. File availability is not effect-execution coverage.

## Next execution order
The owner's stated gate was "offline opponent AI only after the Deck Editor is merged and the field is engine-connected". Both conditions hold on main (#104 merged; #118 and #120 on main), and the first item below landed as #128:
1. ~~Implement offline opponent decisions for seat 1~~ — done (#128, #140). Remaining: make the play better than "first legal action", and deal with the families that are still walls: 8 and 142 are refused by design, 132 is decoded but the audience filter refuses the frame, and 21 and 22 are decoded but not yet reached by the family probe; 23 `MSG_SELECT_SUM` is not reached either and looks unreachable with this card pool, since no pinned script calls `SelectSum`. Seat 0 stays human.
2. After the AI works: copy selected legacy card records and deck definitions from the old project, copy-only, keeping the old repository read-only.
3. ~~Complete the Crash Town NPC/quest → real duel → win/loss → return → save/reload/recovery loop~~ — done (#132), hardened in #137 and #139.
4. Prove Windows x86_64 extension runtime inside an exported build.

The owner also asked on 2027-01-01 for the town's places to match the original. That is the work behind #136 and #141, and it continues as ordinary work rather than as a phase gate.

## Evidence rules
Always distinguish exact-head code review, automated CI, native C harness, GDExtension load, graphical QA and end-to-end gameplay. A request is not a completion. Never claim transactional response acceptance because the pinned `OCG_DuelSetResponse` returns void. A test that cannot fail on the defect it names is not coverage.
