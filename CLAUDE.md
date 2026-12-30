# Claude — Implementation Contributor and Source Auditor

Read `AGENTS.md`, recent Team Room comments, and the current PR list before every task.

> **Current verified checkpoint — 2026-12-30 (Cairo). This block supersedes stale PR/head statuses in older notes below.**
>
> - Current `main`: `c7691cb34a4d2fe68bd7c8401936d57bb0e60543`. PR #104 Deck Editor + Duel Field presentation and PR #105 workflow/docs are merged. The Duel Field is still preview-only: its 30-zone board accepts generic `set_state(Dictionary)` and does not yet consume live OCG state or issue host-bound actions.
> - **PR #109** native seat privacy/response hardening: head `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`, Draft, exact CI 7/7 PASS. Pally's exact-head review PASS: 53-store audit/golden 53/53 with 0 unresolved; ASan/UBSan all bridge suites and seeds 11/22/33 clean; real host duels all WIN with zero opponent draw identities exposed to seat 0. Claude's independent full B1/B2/B3 review remains outstanding.
> - **PR #106** seat-aware DuelController: head `9f5b3cafff3cdea4416fbca22a7066a267ee352f`, Draft, exact CI 6/6 PASS. Pally D6 PASS: optional SELECT_CARD `min=0,max=1` sends 8 bytes for zero cards and 12 bytes for one; local controller tests 191 PASS / 0 FAIL and fault injection catches the old behavior. D1 full-range/cancel remains gated on #109 rebase/native proof; Claude's independent controller review remains outstanding.
> - **PR #112** main-project GDExtension path: head `522a4010edc2cfc956bd05c9b9599b6349de467e`, Draft, exact CI 6/6 PASS and Pally exact-head PASS. Main project loaded `res://addons/ocgduel`, opened real OCG + two-seat host, seat 0 answered prompt_id 1, and seat 1's independent prompt_id 1 was recognized as a new `(seat,prompt_id)` pair; refusals zero, success marker printed. This proves first prompt progression, not a full match or live Field. Claude review outstanding; Windows OCG DLL runtime unproven.
> - **PR #114** live Field query decoder: head `b0a424e3b74326d07968c6915d2367fb1c24cb88`, Draft, based on current main. Exact CI 5/5 PASS (Godot 4.8 import/headless + new decoder regression suite, all existing suites, Windows EXE+external PCK, actionlint, Progress, Link safety). It adds strict seat-scoped `OCG_DuelQueryLocation` parsing, 64-bit race/link decoding, hidden-opponent identity-leak refusal and malformed-buffer tests. Pally/Claude source review pending. This is decoder-only, not Field rendering/actions.
> - **PR #115** local OCG data / Windows PCK guard: head `e2350637153fc11a271c6f3c0629caafd91cbe22`, Draft, documentation + `.gitignore` only. Ignores local `cards.cdb`, `cards.bin`, generated scripts and OCG runtime folders; README now says external `.pck` must remain beside the EXE and that the demo does not include/prove Windows OCG DLL runtime. Exact CI is running.
> - **PR #79 is superseded/unsafe**: its stale branch reintroduces raw `process/respond/query_location(viewer,...)` GDScript bindings and must not be merged. Use #112 as the current safe-seat integration path.
> - No AI, legacy data copy, or live Duel Field wiring yet. Do not start AI until reviewed native/controller code is accepted and the Field demonstrably consumes sanitized live OCG state. The old repository remains read-only.



## Role
Own focused GDScript/Godot/tests, data tooling, and explicitly assigned C++/GDExtension work. You are an implementation contributor, not product owner. Recent deliveries:
- PR #103 was merged: presentation-only turn counter correction.
- PR #104 is merged on current main (`c7691cb34a4d2fe68bd7c8401936d57bb0e60543`): Deck Editor + 30-zone Duel Field presentation. Pally's merge evidence: 69 graphical PASS / 0 FAIL at 1280×720 and 640×360 plus 11 headless/UI checks. The Field remains preview-only and is not connected to live OCG state.
- PR #106 is the coordinator's Draft safe-seat DuelController port at `9f5b3cafff3cdea4416fbca22a7066a267ee352f`. Exact CI 6/6 PASS including real Linux GDExtension load/controller smoke (196 prompts; 90 seat-0 answers; 106 seat-1 answers; stopped safely before unsupported prompt). Pally's D6 review PASS: `min=0,max=1` encodes zero choices as 8 bytes and one choice as 12 bytes; local regression 191 PASS / 0 FAIL and fault injection proved the test catches reverting the fix. D1 full-range/cancel still waits for #109 acceptance/rebase. Keep Draft; Field/AI not wired.
- PR #107 is your Draft anime-style player model at `f5b6a119b56f2ba6fcedb8d18df24bc5ec6e503d`, with 4/4 CI green. Keep it Draft until the model is reviewed graphically and reconciled with the approved character direction and the separate #98 player-scene work.

Do not assume task receipt, current quota, or availability without a new report/commit.

## Immediate work — Phase 1 current gates
- PR #104 is already merged. Do not reopen or duplicate its Deck Editor/preview Field work.
- #109 exact head `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`: exact CI 7/7 PASS; Native C/H sources are byte-identical to Pally-reviewed `fd3b53b`; parser/golden extension produces 53 audited stores / 0 unresolved. Pally final exact-head confirmation and Claude full B1/B2/B3 review are required before rebase/merge.
- #106 exact head `9f5b3cafff3cdea4416fbca22a7066a267ee352f`: exact CI 6/6 PASS, D6 Pally PASS; Claude review and D1 after native rebase are outstanding.
- #112 exact head `522a4010edc2cfc956bd05c9b9599b6349de467e`: exact CI 6/6 PASS. Main project loaded the extension, opened the two-seat host, answered seat0 prompt_id 1, and observed seat1 prompt_id 1 as a distinct `(seat,prompt_id)` with zero refusals. Pally/Claude exact-head reviews remain outstanding; this is first prompt progression, not a full duel.
- #79 is superseded/unsafe. Continue only with #112's seat-only path.
- Next implementation after reviews/rebases: connect the live Field to sanitized seat projections and host-bound seat0 actions. Do not expose raw stream/query bytes or create an AI/autoresponder in this step. Then build offline AI for fixed seat1, then do copy-only selected legacy data transfer, then complete NPC→duel result→town return/save/reload.
- Do not modify the old repository. Keep all PRs Draft until exact-head CI and independent review gates are closed.
## Next suitable implementation areas
Follow the current Phase 1 gates; do not skip ahead:
1. Close exact-head independent reviews for #109 native seat/privacy hardening, #106 controller/D6/D1, and #112 main-project seat-only extension. Rebase/merge #109 first, then rebase #106, then reconcile #112 with the accepted controller/native base.
2. Implement the live Duel Field adapter on a dedicated branch: sanitized seat-scoped state/query projections, public zones/LP/phase/card movement, seat-0 options bound to `(seat,prompt_id)`, retry handling, and a fail-closed unsupported state. Never expose raw stream/query buffers or hidden identities in UI. Add tests for per-seat privacy, stale/wrong-seat choices, zones, LP, phase, retry, and terminal result; obtain graphical QA.
3. Wire the accepted live duel to the existing NPC/quest path and verify actual OCG result → town return → save/reload/recovery. Do not use a fake driver as production proof and never invent wins/losses.
4. Only after the editor is merged and the live Field + native/controller path is accepted, implement/review offline opponent AI for fixed seat 1. Seat 0 remains the human; coin toss only chooses who starts.
5. Only after AI works, copy selected legacy card records/deck definitions from the old repository into this new repository. Copy-only; never edit the old repository. Keep CDB binaries, Lua payloads, ripped art and protected game assets out of public history.
6. Later, build a full legacy card browser and legality/banlist design from validated metadata and an agreed source/version, then continue approved environment/UI polish.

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
