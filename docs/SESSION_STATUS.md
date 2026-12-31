# Session Status: 2026-12-31

## Repository and scope
- Active repository: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake (PUBLIC by owner decision, 2026-12-28). Verified main: `e885da4e1ceaedbc133aa64b049e26b050e80f72`.
- Old `over-the-nexus-remake` remains read-only; never modify it.
- Engine: Godot 4.8. Personal, offline, PC-first single-player fan remake.
- No ripped card art/game assets, CDB binaries, Lua payloads, credentials, or QA captures in Git history/releases/artifacts.

## Project direction
The original 5D's story/world is the spine; expansion is controlled and classified. Third-person exploration, NPCs, dialogue and quests lead into OCG-backed hybrid duels. Monsters are cards, not 3D models. Ace summons may use original 2D/card-led cinematic presentation. Runtime remains offline.

Seat identity invariant: seat 0 is always the human; seat 1 is always the AI/opponent. Coin toss only determines who starts.

## Where the project actually is
The duel is real and playable on one seat. Pressing **Start Duel** on the Duel Field opens a genuine duel through the pinned OCG core, the board is projected from the player's own seat, and the prompt panel offers the engine's own legal actions, each bound to the prompt id the host issued. The redaction is intact in that path: the player's view never learns seat 1's hand or face-down identities, and the real-path test is proven to fail when a leak is injected.

Seat 1 plays too (#128): `scripts/duel_field.gd` drives it through the same `DuelController` the player uses, so the duel runs to a result. The opponent takes the first legal action in a fixed order and can only name an option its own prompt offered; it cannot fabricate a move. LP, turn, phase and the winner are read from the engine's own public notifications (`scripts/ocg_duel_status.gd`), and a finished duel keeps the final board and states the result.

## What main contains now
Each line was read on main at `e885da4`; the file named is where it can be checked.

- **Seat-only native surface**: PR #100 `adefc943`; Issue #83 closed. `OCGDuelSession.poll_seat()` / `answer()`; no raw `process()`, `respond()` or caller-selected `query_location(viewer,...)` in production GDScript (`native/ocg_gdextension/README.md`).
- **Hidden-card redaction**: PR #109 `a90fd8a`, carrying #111's `SELECT_EFFECTYN` frame-bounds fix. Owner decision 2026-12-30: the addressed player sees its own Deck identities in `SELECT_SUM` (23) and `SELECT_UNSELECT_CARD` (26), and those same cards stay zeroed when the prompt is addressed to the other seat (`docs/duel/AUDIENCE_MATRIX.md`).
- **Seat-scoped DuelController**: PR #106 `fee27df`, with fixed seats, host `prompt_id` binding, stale/replay refusal, poll gate, fail-closed unknown families (`docs/DUEL_CONTROLLER.md`).
- **Deck Editor and 30-zone field**: PR #104 (merged 2026-12-29 22:35Z): `scripts/deck_editor.gd`, `scenes/deck/deck_editor.tscn`, `tests/deck_editor_smoke.gd`.
- **Main-project GDExtension load and real duels**: PRs #112 `0f64715`, #117 `050a3c3`, #122 `bd9e9e8`. CI loads the built extension in the main game project, plays one answered prompt per seat (`tests/ocgduel_real_duel_in_project.gd`), then plays full duels to `WIN player=` on seeds 11, 22 and 33 (`tests/ocgduel_full_duel_in_project.gd`).
- **Live seat-safe field projection**: PR #118 `117db4b`: `scripts/ocg_field_projection.gd`, proven against a real `seat_query_location()` in `tests/ocg_field_projection_real.gd`, with a leak injection that makes that test fail.
- **Start Duel and legal player choices**: PR #120 `eea6da5`: `scripts/duel_field.gd`, exercised by `tests/duel_field_live_smoke.gd` with real mouse input held across a poll.
- **Three fixes after an audit**: PR #123 `ff0ea6f` (the prompt panel is no longer rebuilt on every poll), PR #124 `56d131d` (extension CI path filters), PR #125 `e885da4` (the below-minimum test now covers the guard it names).

CI on `e885da4`: 5/5 checks green: Import and headless smoke test, Build and load the extension, Export Windows demo, progress, actionlint.

## What is missing, with the evidence that says so
- **Opponent decisions.** `scripts/duel_opponent.gd` (#128). Deterministic policy over the engine's own options for seat 1, driven through the same controller as the player. Not a strong player: it develops the board, then attacks, then ends the phase.
- **LP, turn, phase.** `scripts/ocg_duel_status.gd` (#128) computes LP from the engine's damage, recovery and cost deltas plus exact `MSG_LPUPDATE` values, starting from the host's documented 8000, and reads turn and phase from `MSG_NEW_TURN` and `MSG_NEW_PHASE`. The projection itself still carries no LP.
- **Phase and turn.** Nothing in the live field. The phase row belongs to the presentation prototype (`scripts/duel_prototype.gd`).
- **Result.** `DuelController` turns `MSG_WIN` into `STATE_ENDED`; the field shows the winner in a banner and keeps the final board. No mission return path yet.
- **Prompt families.** The session decodes 10 and 11; the controller adds 12, 13, 14, 15, 16, 18 and 19. Anything else is fail-closed and ends the session (`docs/DUEL_CONTROLLER.md`).
- **NPC/quest entry and return.** No NPC or quest starts a duel; the field is opened from the pause menu ("Duel Field Preview"). The mission seam lives only in draft PR #91 with a fake driver.
- **Save and recovery.** `SaveManager` persists completed quest IDs only, schema 1 (`docs/SAVE_SYSTEM.md`). No duel state and no pending-duel recovery.
- **Windows runtime in an exported build.** The extension cross-compiles for x86_64 (PR #80 `344b78d`) and registered on a real Windows machine on 2026-12-28, where it opened a duel, decoded a prompt and had a response accepted (`docs/verification/WINDOWS_RUNTIME_PROOF_2026-12-28.md`). A full duel, the exported game and any UI are not proven, and the Windows demo artifact carries no DLL.
- **Generated town vs hand-built town.** The generator work is not on main: `scenes/world/` holds only `crash_town_prototype.tscn` and `test_npc.tscn`, and no generator script exists in `scripts/`. The comparison the owner asked for on 2026-12-30 has not been made on main.

## Open pull requests
All four are drafts and none of them belongs to this line of work:
- **#108** `chatgpt/refresh-phase1-status-after-seat-controller`: docs refresh of `AGENTS.md`, the four agent briefs and six documents including this one. Written 2026-12-29 and now stale itself: it names #109 at `afdaeae`, #106 at `9f5b3c` and treats #112 as the last word. The three status documents in this PR supersede its versions of them.
- **#91** `instinct/mission-duel-loop`: mission seam, challenge record and mission flow against a scripted driver, plus a pending-duel save marker. Not wired to the real controller or to an NPC.
- **#89** `chatgpt/correct-hint-audience-contract`: documentation only, stacked on #86.
- **#86** `chatgpt/seat-privacy-contract`: documentation only: `docs/OCG_SEAT_PRIVACY_CONTRACT.md` and `docs/OCG_BRIDGE_EXPOSURE_AUDIT.md`.

Closed without merging: #79 (main-project extension load path, superseded by #112/#122), #73 (raw-API controller donor), #110 (standalone duel effects layer).

## Native engine baseline
Pinned revisions, unchanged:
- ocgcore: `edo9300/ygopro-core@e09e644dc833a73aec384355e7d2bc9187c4d329`
- CardScripts: `247f3ba97eb1e163a64d8cb7c45262254b7db6a2`
- BabelCDB: `9dca79decba18fb0cdd1fa036867945b6a5c915e`
- godot-cpp: `27d9dd23c83871e0619fca5dc2cddfbfd69e926a`

Full legacy data verification: 4,058 passcodes resolved; 3,827 script-marked cards have matching files; 231 no-script entries are Normal Monsters. File availability is not effect-execution coverage.

## Next execution order
The owner's stated gate was "offline opponent AI only after the Deck Editor is merged and the field is engine-connected". Both conditions now hold on main (#104 merged; #118 and #120 on main), so:
1. ~~Implement offline opponent decisions for seat 1~~ — done (#128). Remaining: make the play better than "first legal action", and add handlers for the prompt families still refused (21-25, 132, 140-143). Seat 0 stays human.
2. After the AI works: copy selected legacy card records and deck definitions from the old project, copy-only, keeping the old repository read-only.
3. Complete the Crash Town NPC/quest → real duel → win/loss → return → save/reload/recovery loop, which also needs LP, phase and result projection.
4. Prove Windows x86_64 extension runtime inside an exported build.

## Evidence rules
Always distinguish exact-head code review, automated CI, native C harness, GDExtension load, graphical QA and end-to-end gameplay. A request is not a completion. Never claim transactional response acceptance because the pinned `OCG_DuelSetResponse` returns void. A test that cannot fail on the defect it names is not coverage.
