# Project Handoff: Over-the-Nexus Modern Remake
Last updated: 2026-12-31
Verified main: `e885da4e1ceaedbc133aa64b049e26b050e80f72` (5/5 CI checks green on that commit)

> Read this snapshot first. It was read off the tree, not carried forward: every claim below names the file, test or CI job that holds it. Older notes are historical and must not override this section.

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
### 3.1 The duel is live on one seat
Press **Start Duel** on the Duel Field and a real duel opens through the pinned core. The board is a seat-safe projection of the player's own view, and the prompt panel offers the engine's own legal actions, each bound to the host's prompt id. The field also drives seat 1 through the same controller the player uses (#128), so the duel plays to a result: the opponent takes the first legal action in a fixed preference order and can only name an option its own prompt offered. A finished duel keeps the final board and states the result.

Reached from the pause menu ("Duel Field Preview"), not from an NPC. Requires a locally built extension and staged `ocg/cards.bin` + `ocg/scripts/`; without them the button reports that the native extension is not installed and the preview still works.

### 3.2 Merged work, with what each piece proves
- **PR #100** `adefc943`; **Issue #83 closed.** Seat-only production surface: `OCGDuelSession.poll_seat()` / `answer()`; raw `process()`, `respond()` and caller-selected `query_location(viewer,...)` are absent from the GDScript-facing wrapper (`native/ocg_gdextension/README.md`).
- **PR #109** `a90fd8a` (2026-12-30 20:35Z), carrying #111's `SELECT_EFFECTYN` frame-bounds fix. Hidden prompt candidates are redacted per seat. Owner decision 2026-12-30: the addressed player sees its own Deck identities in `SELECT_SUM` (23) and `SELECT_UNSELECT_CARD` (26); the same cards stay zeroed when the prompt is addressed to the other seat (`docs/duel/AUDIENCE_MATRIX.md`).
- **PR #106** `fee27df` (2026-12-30 20:50Z). The seat-scoped `DuelController`: fixed seat, host `prompt_id` binding, stale and replayed answers refused, poll gate, unsupported families fail closed (`docs/DUEL_CONTROLLER.md`).
- **PR #104** (merged 2026-12-29 22:35Z). Deck Editor plus the 30-zone field: `scripts/deck_editor.gd`, `scenes/deck/deck_editor.tscn`, `tests/deck_editor_smoke.gd`.
- **PRs #112** `0f64715`, **#117** `050a3c3`, **#122** `bd9e9e8`. The real-duel proof moved into the main game project. CI loads the built extension there, answers one prompt per seat (`tests/ocgduel_real_duel_in_project.gd`), and plays full duels to `WIN player=` on seeds 11, 22 and 33 (`tests/ocgduel_full_duel_in_project.gd`).
- **PR #118** `117db4b`. The live seat-safe field projection: `scripts/ocg_field_projection.gd`, proven against a real `seat_query_location()` in `tests/ocg_field_projection_real.gd`, with an injected leak that makes the test fail.
- **PR #120** `eea6da5`. Start Duel, legal player choices and the live field smoke (`tests/duel_field_live_smoke.gd`), which presses a button with real mouse input held across a poll.
- **PR #123** `ff0ea6f`, **#124** `56d131d`, **#125** `e885da4`. The prompt panel is rebuilt only when its fingerprint changes; the extension CI runs when the field scene or the location decoder changes; the below-minimum test now asserts the internal guard's own reason and fails when the guard is removed.

### 3.3 OCG architecture and pinned revisions
- ocgcore `e09e644dc833a73aec384355e7d2bc9187c4d329`
- CardScripts `247f3ba97eb1e163a64d8cb7c45262254b7db6a2`
- BabelCDB `9dca79decba18fb0cdd1fa036867945b6a5c915e`
- godot-cpp `27d9dd23c83871e0619fca5dc2cddfbfd69e926a`

Production GDScript reads seat-filtered views only. The session decoder handles prompt types 10 and 11; the controller additionally decodes 12, 13, 14, 15, 16, 18 and 19 from raw events, and everything else fails closed with no submission. The pinned `OCG_DuelSetResponse` returns void: never describe a response as transactionally accepted.

### 3.4 Windows
The extension cross-compiles for Windows x86_64 (PR #80 `344b78d`). On 2026-12-28 a real Windows machine registered it, opened a duel, decoded a prompt and had a response accepted, after which the duel advanced (`docs/verification/WINDOWS_RUNTIME_PROOF_2026-12-28.md`). That run proves the extension works on real Windows; it does not prove a full duel, the exported game, or any UI, and the shipped Windows demo artifact contains no DLL.

## 4. What is not built, with the evidence
- **Opponent decisions.** `scripts/duel_opponent.gd` (#128) drives seat 1 through `DuelController`, so every action comes from the engine's own option list for that seat. Deterministic, no RNG, no state between prompts. It is a policy, not a good player: it develops the board, then attacks, then ends the phase.
- **LP, turn, phase and result.** `scripts/ocg_duel_status.gd` reads the public notifications both seats receive: `MSG_DAMAGE` (91), `MSG_RECOVER` (92) and `MSG_PAY_LPCOST` (100) as deltas, `MSG_LPUPDATE` (94) as an exact value, `MSG_NEW_TURN` (40), `MSG_NEW_PHASE` (41) and `MSG_WIN` (5). Starting LP is 8000, the documented host constant in `native/ocg_bridge/ocg_bridge.c`. The projection still carries no LP of its own.
- **Phase and turn.** Nothing in the live field; the phase row in `scripts/duel_prototype.gd` is the presentation prototype.
- **Result.** `DuelController` maps `MSG_WIN` to `STATE_ENDED`; the field shows the winner from that notification in a banner and keeps the final board. There is no mission return yet: the duel is reached from the pause menu, not an NPC.
- **NPC/quest → duel → return.** No NPC or quest starts a duel. The mission seam exists only in draft PR #91, driven by a fake driver.
- **Save and recovery.** `SaveManager` persists completed quest IDs only, schema 1 (`docs/SAVE_SYSTEM.md`). No duel state, no pending-duel recovery, no position restore.
- **Generated town vs hand-built town.** Not on main. `scenes/world/` holds only `crash_town_prototype.tscn` and `test_npc.tscn`, and no generator script exists in `scripts/`. The comparison the owner asked for on 2026-12-30 has not been made on main.

## 5. Open pull requests
Four drafts, none of them part of this line of work:
- **#108** docs refresh across `AGENTS.md`, the agent briefs and six documents: written 2026-12-29 and stale itself (it names #109 at `afdaeae`, #106 at `9f5b3c`); this PR supersedes its versions of the three status documents.
- **#91** mission seam, challenge record, mission flow and a pending-duel save marker against a scripted driver.
- **#89** documentation only, stacked on **#86** (the per-seat privacy contract and bridge exposure audit, also documentation only).
Closed unmerged: #79 (superseded by #112/#122), #73 (raw-API donor), #110 (standalone effects layer).

## 6. How to verify any of this yourself
Cheap, no native build:
```
godot --headless --path . --script res://tests/duel_controller_smoke.gd
godot --headless --path . --script res://tests/duel_field_smoke.gd
godot --headless --path . --script res://tests/ocg_field_projection_smoke.gd
```
Native proofs need the built extension plus staged `ocg/cards.bin` and `ocg/scripts/`; `.github/workflows/gdextension.yml` is the only place that staging is automated:
```
godot --headless --path . --script res://tests/ocgduel_full_duel_in_project.gd -- --seed=11
godot --headless --path . --script res://tests/ocg_field_projection_real.gd -- --seed=11
godot --headless --path . --script res://tests/duel_field_live_smoke.gd
```
Each of those prints a success marker the workflow greps for. `docs/PLAYTEST_GUIDE.md` covers the Windows demo artifact, which is the exploration slice only and cannot start a live duel.

## 7. Phase-one finish line: two definitions, unresolved
- `docs/ROADMAP.md`: Phase 1 ends when the full Crash Town NPC/quest → real OCG duel → win/loss → return to world → save/reload/recovery loop is playable in the actual game.
- The owner's instruction of 2026-12-30 (Telegram, 12:01 EET): wait for the town generator, then check whether the generated town matches the hand-built one. The coordinator reads that comparison as the phase's close condition; the owner's message asks for the comparison and does not itself name the gate.

They are different finish lines, and this document does not choose between them. The choice is the owner's. Either way, items 4 and 3 above are still open, so Phase 1 is not finished under either reading.

## 8. Next actions
The owner's order gated the offline opponent AI on "Deck Editor merged and the field engine-connected". Both are true, and the first item below landed as #128:
1. ~~Offline opponent decisions for seat 1~~ — done (#128): `scripts/duel_opponent.gd`, choosing only from the options the engine returns for that seat. Seat 0 stays human. What remains is quality of play, not existence.
2. After the AI works, copy selected legacy card records and deck definitions from the old repository, copy-only; never modify the old repository.
3. Complete the NPC/quest → duel → win/loss → return → save/reload loop, which also requires LP, phase and result projection.
4. Prove Windows x86_64 extension runtime inside an exported build, separately from the demo export.
