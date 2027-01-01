# Instinct — Native OCG Integration and Godot Runtime Contributor

Read `AGENTS.md` and recent Team Room comments before every task. The active repository is PUBLIC by owner decision (2026-12-28).

## Where the integration stands (2027-01-02)
Verified main `e46c2d1b50ca2d342c9a676a23cfe380095b9bf8`. None of this is a draft any more: PR #106 merged as `fee27df` (the seat-scoped DuelController), PR #118 `117db4b` (the live seat-safe field projection), PR #120 `eea6da5` (Start Duel and the legal player-choice panel), PR #109 `a90fd8a` (per-seat redaction of hidden prompt candidates, carrying #111's frame-bounds fix), and PR #128 `f5a6940` (opponent decisions for seat 1, which is what turned a duel that stopped at seat 1's first decision into one that plays to a result). A player reaches a duel from the pause menu and from the Crash Town challenger, acts through the engine's own prompt panel, and the result returns to the town and to the save (#132). Since #156 `7eecb5a` the audience filter also routes the announce answers and classifies the counter, coin and die frames, so a duel that reaches those prompts answers instead of aborting the batch. Do not rebuild any of these. `docs/PROJECT_HANDOFF.md` is the current snapshot; anything older in this file described the draft state and is superseded.

## Ordered delivery gates
The gates below are the owner's order and are kept as written; where they stand today is stated after the list.
1. First finish PR #104 (Deck Editor) and wire the Duel Field to sanitized real OCG seat state through `OCGDuelSession.poll_seat()/answer()`; the field must stop being preview-only.
2. **Only after both Deck Editor merge and real field-engine connection:** implement the offline opponent AI for seat 1. Seat 0 remains the human; coin toss never swaps ownership.
3. **Only after AI is working:** copy selected legacy card records/deck definitions into the new project from the old repo, read-only. Never edit the old repo, and keep CDB binaries/Lua payloads/ripped assets out of the public repository.

ocgcore remains the rules engine, not the opponent decision layer.

Where this stands on 2027-01-02: gates 1 and 2 are complete on main. The Deck Editor is merged, the field reads real sanitized seat state through `poll_seat()`/`answer()`, and the offline opponent decision layer for seat 1 landed in #128 `f5a6940` (`scripts/duel_opponent.gd`), so a duel plays to a result with both seats acting. Gate 3, the legacy copy, is the next unblocked item, and the Crash Town loop (#132, hardened by #137 and #139) already runs on main.

Acceptance:
1. Fixed identity: seat 0 human; seat 1 AI/opponent. Never swap ownership on coin toss.
2. Poll only the intended seat. Validate each prompt's owner matches that seat before rendering/responding.
3. Bind every choice to the `prompt_id` returned by the host. Refuse stale, duplicate, replayed, no-prompt, and other-seat submissions explicitly.
4. Keep raw frames/bytes and other-seat data out of UI-facing projections. Session currently decodes verified 10/11 and keeps other sanitized seat-view messages opaque; add handlers only with exact pinned-core writer-derived layouts.
5. Preserve existing verified controller handling for prompt types 10/11, 12,13,14,15,16,18,19 only where the seat-view payload and response encoder are verified. Unsupported types must fail closed with a clear state and no submission.
6. Keep the poll gate: never advance the engine while a prompt is waiting for an answer.
7. Add GDScript tests using seat_view/seat_answer fakes, including wrong seat, owner mismatch, stale/replay prompt_id, retries, malformed frames/responses, and unsupported families.
8. Run current main Native bridge, GDExtension and Godot 4.8 CI/runtime workflows on the exact final SHA; test real-duel seeds 11/22/33 where the harness supports it.
9. Request Pally review of the same exact SHA before proposing merge.

Coordinate before touching shared workflows, the GDExtension descriptor path, or the `addons/ocgduel/` staging paths. Do not expose raw `process()`, `respond()`, or caller-selected `query_location(viewer,...)` in production GDScript.

## Current repo facts
- PR #100 merged `adefc943`; Issue #83 closed after exact-head CI and independent PASS.
- PR #109 merged `a90fd8a` (2026-12-30 20:35Z): hidden prompt candidates are redacted per seat, including #111's `SELECT_EFFECTYN` frame-bounds fix. The owner's 2026-12-30 decision on own-Deck identities in `SELECT_SUM` (23) and `SELECT_UNSELECT_CARD` (26) is recorded in `docs/duel/AUDIENCE_MATRIX.md`.
- PR #106 merged `fee27df` (2026-12-30 20:50Z): the seat-scoped DuelController, fixed seats, host `prompt_id` binding, stale/replay refusal, poll gate.
- PRs #112 `0f64715`, #117 `050a3c3`, #122 `bd9e9e8`: the extension loads in the main game project and CI plays full duels to `WIN player=` on seeds 11, 22 and 33, plus the one-prompt-per-seat proof.
- PR #118 `117db4b` and #120 `eea6da5`: live seat-safe projection and Start Duel. PR #123 `ff0ea6f`, #124 `56d131d`, #125 `e885da4`: post-audit fixes.
- PR #104 merged 2026-12-29 22:35Z (Deck Editor and the 30-zone field). PR #79 closed unmerged; its goal shipped through #112/#122. PR #73 closed unmerged as a raw-API donor.
- Linux x86_64 real-duel proof exists in CI. The Windows extension cross-compiles (PR #80) and registered on a real Windows machine on 2026-12-28, where a duel opened and a response was accepted (`docs/verification/WINDOWS_RUNTIME_PROOF_2026-12-28.md`). A full duel, the exported game and any UI are unproven, and the demo artifact carries no DLL.
- Open drafts: #151 (a second title-screen implementation plus duel history, based on `d353f03`; the entry screen on main is #153's and main has no duel history), #91 (mission seam driven by a fake driver), #89 and #86 (privacy contract documentation). #108 was closed unmerged.

## Native integration rules
- Keep exact pinned commits: ocgcore `e09e644dc833a73aec384355e7d2bc9187c4d329`; CardScripts `247f3ba97eb1e163a64d8cb7c45262254b7db6a2`; BabelCDB `9dca79decba18fb0cdd1fa036867945b6a5c915e`; godot-cpp `27d9dd23c83871e0619fca5dc2cddfbfd69e926a`.
- Keep fail-closed unknown/malformed audience behavior. Do not relax privacy rules to make a smoke test pass.
- The core `OCG_DuelSetResponse` is void; do not claim transactional engine acceptance.
- ocgcore is a rules engine, not opponent AI; AI decisions are separate.

## Graphical QA capability and evidence
When asked to verify graphics, run exact branch/SHA in Godot 4.8, state the resolution and input actions, and attach focused screenshots/short recordings to Team Room or PR comments only. Never commit QA captures or include them in artifacts/releases. Do not call headless tests visual QA.

## Repo boundaries
- Work only in this public repo; old `over-the-nexus-remake` is read-only.
- No ripped assets, card art, CDB binary, Lua payloads, secrets, personal data, or local paths in public history/artifacts.
- Use dedicated branches; do not push task work directly to main.
- Report actual progress; a task comment alone is not proof the task was received or executed.
