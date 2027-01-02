# Project Handoff: Over-the-Nexus Modern Remake
Last updated: 2027-01-02
Verified main: `e46c2d1b50ca2d342c9a676a23cfe380095b9bf8`

> Read this snapshot first. It was read off the tree, not carried forward: every claim below names the file, test or CI job that holds it. Older notes are historical and must not override this section.
> That sha is the commit these claims were checked against, not a guarantee that main still looks like this. Anything merged after it is not covered by this file; re-read the tree before relying on a section.
> CI on `e46c2d1`: every workflow is green on the commit, not only on a branch. Godot validation (push 53209930690, dispatch 53209935886), GDExtension (53209930659, 53209937952), Native bridge (53209930671, 53209940274) and Workflow lint (53209930680) all succeed, and all nine check-runs on the commit succeed, "Build and load the extension" and "Real duel with real cards" included. The head before it, `7eecb5a`, had those two jobs red at "Load the extension from the main game project" and "Audit native audience store bounds", which #157 closed.

## 1. Mandatory boundaries
- Work only in https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake (PUBLIC by owner decision 2026-12-28).
- Never modify the old `over-the-nexus-remake` repository.
- Keep the runtime offline and PC-first; target Godot 4.8.
- Do not commit ripped game/card art, game textures/audio/video, CDB binaries, Lua payloads, QA screenshots/recordings, credentials, personal data, or local machine paths.
- QA screenshots/recordings are PR/Team Room attachments only, never repo files or release/CI artifacts.

## 2. Vision and seat invariant
Personal single-player fan remake; the original story/world stays central and compatible expanded/optional content is classified. Modern third-person exploration and NPC/quest systems lead into real OCG-backed card-first duels. Monsters stay represented by cards, not 3D models; Ace summons may use original 2D/card-led sequences.
- Seat 0 always belongs to the human player.
- Seat 1 always belongs to AI/opponent.
- Coin toss selects only who starts; it never changes seat ownership.

## 3. Current verified state
### 3.1 The duel is live on both seats, and reachable from the world
Press **Start Duel** on the Duel Field and a real duel opens through the pinned core. The board is a seat-safe projection of the player's own view, and the prompt panel offers the engine's own legal actions, each bound to the host's prompt id. The field also drives seat 1 through the same controller the player uses (#128), so the duel plays to a result: the opponent takes the first legal action in a fixed preference order and can only name an option its own prompt offered. A finished duel keeps the final board and states the result.

The same duel is reached from Crash Town rather than only from the menu: the street challenger starts it, the field reports the engine's own result back, and the town restores the place (#132, `docs/CRASH_TOWN_LOOP.md`). Since #140 the two seats are dealt different decks, the player's from the editor and the opponent's from the original game's legacy deck for that challenger, resolved in town before the duel is promised.

The pause-menu path still exists as a practice duel. Both paths need a locally built extension and staged `ocg/cards.bin` + `ocg/scripts/`; without them the button reports that the native extension is not installed and the preview still works.

### 3.2 Merged work, with what each piece proves
- **PR #100** `adefc943`; **Issue #83 closed.** Seat-only production surface: `OCGDuelSession.poll_seat()` / `answer()`; raw `process()`, `respond()` and caller-selected `query_location(viewer,...)` are absent from the GDScript-facing wrapper (`native/ocg_gdextension/README.md`).
- **PR #109** `a90fd8a` (2026-12-30 20:35Z), carrying #111's `SELECT_EFFECTYN` frame-bounds fix. Hidden prompt candidates are redacted per seat. Owner decision 2026-12-30: the addressed player sees its own Deck identities in `SELECT_SUM` (23) and `SELECT_UNSELECT_CARD` (26); the same cards stay zeroed when the prompt is addressed to the other seat (`docs/duel/AUDIENCE_MATRIX.md`).
- **PR #106** `fee27df` (2026-12-30 20:50Z). The seat-scoped `DuelController`: fixed seat, host `prompt_id` binding, stale and replayed answers refused, poll gate, unsupported families fail closed (`docs/DUEL_CONTROLLER.md`).
- **PR #104** (merged 2026-12-29 22:35Z). Deck Editor plus the 30-zone field: `scripts/deck_editor.gd`, `scenes/deck/deck_editor.tscn`, `tests/deck_editor_smoke.gd`.
- **PRs #112** `0f64715`, **#117** `050a3c3`, **#122** `bd9e9e8`. The real-duel proof moved into the main game project. CI loads the built extension there, answers one prompt per seat (`tests/ocgduel_real_duel_in_project.gd`), and plays full duels to `WIN player=` on seeds 11, 22 and 33 (`tests/ocgduel_full_duel_in_project.gd`).
- **PR #118** `117db4b`. The live seat-safe field projection: `scripts/ocg_field_projection.gd`, proven against a real `seat_query_location()` in `tests/ocg_field_projection_real.gd`, with an injected leak that makes the test fail.
- **PR #120** `eea6da5`. Start Duel, legal player choices and the live field smoke (`tests/duel_field_live_smoke.gd`), which presses a button with real mouse input held across a poll.
- **PR #128** `f5a6940`, **#129** `624821c`, **#130** `b4c4cc3`, **#131** `4c100aa`, **#132** `f2c407b`, **#133** `c954bb6`, **#134** `7ecb036`, **#135** `bb4310f`, **#136** `c9e9c9f`, **#137** `20b1509`. Opponent decisions on seat 1, the determinism proof, bounded CI steps, the Crash Town loop and its save schema 2, isolated test saves, the town rebuilt and placed from measured references, and the save failure paths with a 24-check suite that is red on the previous commit.
- **PR #138** `7c1b1ee`, **#139** `3ae42564`, **#140** `e783878b`, **#141** `14af79a`, **#142** `2a7a6a2`. The phase record moved to the loop; the save write became a verified temporary file renamed into place, with rollback for a failed write or a refused load (`tests/crash_town_loop_save_atomicity_smoke.gd`, its own CI step); the opponent was dealt the original game's own deck with both seats dealt separately (`scripts/duel_decks.gd`, `tests/crash_town_duel_pair_real.gd`); the town gained the north-bank fronts, the cabin and mine, the broken canyon ridge and awnings that meet their walls; and each save write got its own temporary file, named with the process id, so two processes cannot collide on one slot.
- **PR #147** `cd21e14`, **#148** `77b0edf`. The reference props the frames show, held by `tests/crash_town_props_smoke.gd`, and the town's ground, dust and light rebuilt (`docs/crash_town_environment.md`). Neither moves a node the loop depends on.
- **PR #149** `17f78d3`, **#156** `7eecb5a`, **#157** `e46c2d1`. The controller decodes the families it used to refuse; the audience filter routes the three announce answers and classifies the counter, coin and die frames, with the per-type read counter and the family probe in CI; and the native bounds golden was refreshed after those edits moved its lines, with the dialogue panel's two missing `.import` files committed.
- **PR #153** `40d807a`, **#155** `ea3bf9c`, **#152** `872e988`, **#154** `ea54d99`. The title screen became the entry scene with the menu, its art, fonts and sound (`docs/MAIN_MENU.md`); the menu smoke leaves an empty tree before it quits; the NPC dialogue was restyled to the cyan and gold HUD language and then moved into its own scene, `scenes/ui/dialogue_box.tscn` and `scripts/ui/dialogue_box.gd`.
- **PR #123** `ff0ea6f`, **#124** `56d131d`, **#125** `e885da4`. The prompt panel is rebuilt only when its fingerprint changes; the extension CI runs when the field scene or the location decoder changes; the below-minimum test now asserts the internal guard's own reason and fails when the guard is removed.

### 3.3 OCG architecture and pinned revisions
- ocgcore `e09e644dc833a73aec384355e7d2bc9187c4d329`
- CardScripts `247f3ba97eb1e163a64d8cb7c45262254b7db6a2`
- BabelCDB `9dca79decba18fb0cdd1fa036867945b6a5c915e`
- godot-cpp `27d9dd23c83871e0619fca5dc2cddfbfd69e926a`

Production GDScript reads seat-filtered views only. The session decoder handles prompt types 10 and 11; the controller additionally decodes 12, 13, 14, 15, 16, 18, 19, 20, 21, 22, 23, 24, 25, 26, 132, 140, 141, 142 and 143 from raw events. Two are refused by design: 8, which the pinned core never writes, and 142, whose answer needs the core's card database; 132 is decoded but unclassified in the native view, so a duel that reaches the toss is refused there. MSG_CHAIN_NEGATED (75), MSG_CHAIN_DISABLED (76), MSG_EQUIP (93) and MSG_CARD_TARGET (96) are classified in the native view as of this branch, each against its pinned writer's exact frame; the two loc_info messages refuse any frame that names a zone other than MZONE or SZONE. The pinned `OCG_DuelSetResponse` returns void: never describe a response as transactionally accepted.

### 3.4 Windows
The extension cross-compiles for Windows x86_64 (PR #80 `344b78d`). On 2026-12-28 a real Windows machine registered it, opened a duel, decoded a prompt and had a response accepted, after which the duel advanced (`docs/verification/WINDOWS_RUNTIME_PROOF_2026-12-28.md`). That run proves the extension works on real Windows; it does not prove a full duel, the exported game, or any UI, and the shipped Windows demo artifact contains no DLL. The Windows build handed over on 2027-01-01 is not in the repository: it is in the owner's Drive in four parts with a README and the hashes, built from `instinct/windows-duel-export` (head `e4404bb`), which is still unmerged, so it is reproducible from a branch and not from main.

## 4. What is still open, with the evidence
- **Prompt families.** The controller decodes 12, 13, 14, 15, 16, 18, 19, 20, 21, 22, 23, 24, 25, 26, 132, 140, 141, 142 and 143 from raw events on top of the session's 10 and 11, each from the pinned writer with the core's own answer rules (`docs/OCG_MESSAGE_PROTOCOL.md`). Two are refused on purpose: 8 `MSG_REQUEST_DECK`, which the pinned core never writes, and 142 `ANNOUNCE_CARD`, whose valid answer needs the core's own card database. A third is a wall for a different reason: 132 `ROCK_PAPER_SCISSORS` is decoded, but `ocg_audience_classify` does not classify it, so the native view refuses the frame before the prompt is rendered. Since #156 `7eecb5a` the view routes the announce answers (hint subtypes 6, 7 and 9) to the seat that chose them, which is what lets 140, 141 and 143 answer at all; `HINT_CODE` (8) stays refused. A refused family ends the session with a reason and no submission, and in town it leaves the duel pending rather than inventing an outcome. What a real duel reaches is reported by `tests/ocgduel_prompt_family_probe.gd` and its CI step, which is a report and not a gate: it has not reported 21 or 22 reached, and 132 cannot be attributed to one seat because both seats answer it.
- **Quality of the opponent's play.** `scripts/duel_opponent.gd` takes the first legal action in a fixed preference order: deterministic, bound to the offered options, and not a strong player. No lookahead, no per-NPC personalities.
- **Mid-board resume.** The engine keeps no state across a restart. An interrupted duel is restarted from the town with the recorded seed, and the town and the challenger's dialogue both say so (`docs/CRASH_TOWN_LOOP.md`). Nothing resumes a half-played board.
- **Deck legality.** No banlist and no effect text. The Deck Editor enforces structure, not tournament legality.
- **Copy-only legacy migration.** The legacy pool and deck definitions are reference data here and the opponent already plays them (#140). The Phase 3 copy-only migration and the catalog over it are still ahead (`docs/ROADMAP.md`).
- **Windows runtime in an exported build.** Cross-compiles and ran once on real Windows (2026-12-28); a full duel, the exported game and any UI are not proven.
- **Graphical QA of the loop.** Open as ordinary work, waiting on real character models.
- **Generated town vs hand-built town.** No generator exists on main and no comparison has been made. See section 7.

## 5. Open pull requests
Four drafts, none of them part of this line of work:
- **#151** `chatgpt/main-menu-duel-record`: its own title-screen implementation plus a duel history, based on `d353f03` and still draft. The entry screen on main came from #153, not from this branch, and main has no duel history; treat it as a superseded proposal unless it is rebased and reduced to the history feature alone.
- **#91** `instinct/mission-duel-loop`: the mission seam, a challenge record and a mission flow against `tests/fake_duel_driver.gd`, plus a pending-duel save marker. #132 adopted the marker semantics and the fake-driver seam is superseded.
- **#89** documentation only, stacked on **#86** (the per-seat privacy contract and bridge exposure audit, also documentation only).

#108 was closed unmerged on 2026-12-31; its versions of the three status documents are superseded by this file. Closed unmerged: #79 (superseded by #112/#122), #73 (raw-API donor), #110 (standalone effects layer).

## 6. How to verify any of this yourself
Cheap, no native build:
```
godot --headless --path . --script res://tests/duel_controller_smoke.gd
godot --headless --path . --script res://tests/duel_field_smoke.gd
godot --headless --path . --script res://tests/ocg_field_projection_smoke.gd
godot --headless --path . --script res://tests/crash_town_duel_decks_smoke.gd
godot --headless --path . --script res://tests/crash_town_loop_save_atomicity_smoke.gd
```
Native proofs need the built extension plus staged `ocg/cards.bin` and `ocg/scripts/`; `.github/workflows/gdextension.yml` is the only place that staging is automated:
```
godot --headless --path . --script res://tests/ocgduel_full_duel_in_project.gd -- --seed=11
godot --headless --path . --script res://tests/ocg_field_projection_real.gd -- --seed=11
godot --headless --path . --script res://tests/duel_field_live_smoke.gd
godot --headless --path . --script res://tests/crash_town_duel_pair_real.gd -- --seed=11
```
Each of those prints a success marker the workflow greps for. `docs/PLAYTEST_GUIDE.md` covers the Windows demo artifact, which is the exploration slice only and cannot start a live duel.

## 7. Phase one: the loop is done, the phase is not closed
**Phase 1 is not closed.** The loop it was measured on is done - Crash Town NPC/quest → real OCG duel → win/loss → return to the world → save/reload/recovery, playable in the actual game. #132 `f2c407b` built it; #137 `20b1509` and #139 `3ae42564` hardened it so a save that cannot be written refuses the duel or keeps the result pending, and a write that cannot finish leaves the previous good slot in place. The town the loop runs in was rebuilt to measured references in #135 `bb4310f`, placed from the original's frames in #136 `c9e9c9f`, and extended in #141 `14af79a`.

The condition that closes the phase is the owner's judgement that the town matches the original, and it has not been given. His messages set it: 2026-12-31 17:42 (message 317706548) asks for the town like the original game first, 2027-01-01 03:15 calls the town comparison worth doing "of course, after", and 03:16 (message 328864708) asks for the town right in terms of places and then asks whether phase one is finished.

The loop reading is on record and is **superseded**: this document and `docs/ROADMAP.md` carried it since 2026-12-28, and on 2027-01-01 the question above was read as approval to close the phase on the loop and drop the comparison. A question is not an approval. It is kept here because how it arose is worth remembering, not because it competes with the condition above.

Graphical QA and polish of the exploration loop remain open as ordinary work, waiting on real character models. The formal phase is therefore **Phase 1 of 5**, not Phase 2; Phase 2's checklist is complete on main except the Windows exported build, which is why the work has run ahead of the phase line.

## 8. Next actions
The owner's order gated the offline opponent AI on "Deck Editor merged and the field engine-connected". Both are true, and the first item below landed as #128:
1. ~~Offline opponent decisions for seat 1~~ — done (#128): `scripts/duel_opponent.gd`, choosing only from the options the engine returns for that seat. Seat 0 stays human. What remains is quality of play, and the prompt families that are still walls: 8 and 142 refused by design, 132 refused by the audience filter, and 21 and 22 decoded but not yet reached. 23 `MSG_SELECT_SUM` is not reached either, and looks unreachable with this card pool: no pinned script calls `SelectSum`, which is how #156 put it - unreachable with this pool, not covered.
2. After the AI works, copy selected legacy card records and deck definitions from the old repository, copy-only; never modify the old repository.
3. ~~Complete the NPC/quest → duel → win/loss → return → save/reload loop~~ — done (#132), hardened in #137 and #139.
4. Prove Windows x86_64 extension runtime inside an exported build, separately from the demo export.

The owner also asked on 2027-01-01 for the town's places to match the original; that work is #136 and #141 and it continues as ordinary work.
