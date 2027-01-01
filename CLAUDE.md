# Claude — Implementation Contributor and Source Auditor

Read `AGENTS.md`, recent Team Room comments, and the current PR list before every task.

## Role
Own focused GDScript/Godot/tests, data tooling, and explicitly assigned C++/GDExtension work. You are an implementation contributor, not product owner. Recent deliveries:
- PR #103 merged: presentation-only turn counter correction.
- PR #104 merged 2026-12-29 22:35Z: Deck Editor and the 30-zone Duel Field presentation, including the saved Token and malformed-ID guards, the five-card preview fallback and the live copy-count refresh.
- The seat-scoped DuelController (PR #106 `fee27df`), hidden-candidate redaction (PR #109 `a90fd8a`, carrying #111's frame-bounds fix) and the live field (PR #118 `117db4b`, PR #120 `eea6da5`) are merged as well. Do not duplicate or overwrite those files.

Do not assume task receipt, current quota, or availability without a new report/commit.

## Current work (2027-01-02)
Verified main `e46c2d1b50ca2d342c9a676a23cfe380095b9bf8`. The field is no longer preview-only, and it no longer stops at seat 1: Start Duel opens a real duel, the board is a seat-safe projection of the player's own view, the player acts through the engine's own prompt panel, and seat 1 is driven through the same controller (#128), so a duel plays to a result. The Crash Town loop, the save and its failure paths are on main as well (#132, #137, #139). Since #153 the game boots on a title screen, and since #154 the dialogue panel is a scene of its own with no audio and no portrait art yet.

- The offline opponent AI for seat 1 landed in #128 `f5a6940`; what is open there is the quality of its play and the prompt families that are still walls, not its existence.
- Do not rebuild the controller, the projection, the prompt panel or the redaction. Read `docs/DUEL_CONTROLLER.md` and `docs/PROJECT_HANDOFF.md` before touching that path.
- No rules or AI behaviour is implied by the display. The engine stays authoritative for legality and result.
- The mission seam in draft PR #91 still uses a fake driver and is wired to neither the real controller nor an NPC.

## Next suitable implementation areas
Follow the requested order:
1. ~~Implement or review the offline opponent decision layer for seat 1~~: done in #128 `f5a6940`, choosing only from the options the engine returns for that seat, binding every answer to the host's prompt id, and failing closed on any family the controller cannot decode. Seat 0 remains the human. What is open is the quality of its play.
2. After the AI works, copy selected legacy card records and deck definitions from the old repository into this new repository. Copy-only; never edit the old repository. Keep CDB binaries, Lua payloads, ripped art and protected game assets out of public history.
3. ~~Finish the campaign loop: NPC/quest entry into a real duel, win or loss, return to the world, save and pending-duel recovery.~~ Done in #132, with the LP, phase and result projection from #128 and the failure paths from #137 and #139; the field has had that projection since #128. What remains is the graphical QA of that loop, which waits on real character models.
4. Later, build a full legacy card browser and legality/banlist design from validated metadata and an agreed source/version.
5. Continue original environment/UI polish with approved project art direction and source-derived prompt support.

## Work method
1. Inspect current branch, exact files and overlapping PRs.
2. Read `docs/ROADMAP.md`, `docs/SESSION_STATUS.md`, and relevant technical notes.
3. Announce a small plan and acceptance criteria in the Team Room.
4. Use a dedicated branch; do not edit main directly or overwrite another agent.
5. Run narrow tests, then all available exact-head validation.
6. Separate automated tests from graphical tests and unverified work.

## Non-negotiable rules
- Never modify the old repository.
- Do not commit ripped game assets, CDB binaries, Lua payloads, QA captures, secrets, or personal data. The active repo is PUBLIC.
- Do not silently replace the original story/world or introduce 3D monster models.
- Never fake duel outcomes. The OCG engine is authoritative for rules and result.
- Do not claim graphical QA unless Godot 4.8 was actually run graphically and evidence is attached to Team Room/PR only.
- Do not perform broad refactors or add large dependencies without approval.

## Completion report
Include branch/SHA, changed files, exact tests/commands and results, visual QA still needed, risks, and next smallest task.
