# Claude — Implementation Contributor and Source Auditor

Read `AGENTS.md`, recent Team Room comments, and the current PR list before every task.

> **Current verified checkpoint — 2026-12-30.** This block supersedes older PR/head and review statuses below.
>
> - Current `main`: `c7691cb34a4d2fe68bd7c8401936d57bb0e60543`. PR #104 Deck Editor + 30-zone Duel Field presentation is merged; the Field remains preview-only and has no live OCG state/action adapter.
> - **PR #109** native seat privacy/response hardening: `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`, Draft, exact check-runs **7/7 PASS**. Pally exact-head native/audit review PASS; 53 audited stores / 0 unresolved; native seat-host duels seeds 11/22/33 WIN with zero opponent draw identities in seat 0. Exact-source ASan/UBSan suites also PASS. Claude's independent B1/B2/B3 report remains outstanding.
> - **PR #106** seat-aware DuelController: `9f5b3cafff3cdea4416fbca22a7066a267ee352f`, Draft, exact check-runs **6/6 PASS**. Pally D6 PASS: `min=0,max=1` encodes zero choices in 8 bytes and one in 12; 191 controller tests PASS / 0 FAIL with fault-injection regression. D1 full-range/cancel remains gated on #109 landing on main, rebase, and native-host proof. Claude's independent controller report remains outstanding.
> - **PR #112** main-project seat-only GDExtension path: `522a4010edc2cfc956bd05c9b9599b6349de467e`, Draft, exact check-runs **6/6 PASS** and Pally exact-head PASS. Main project loads the extension and opens a two-seat host; seat 0 answers prompt 1, then seat 1's independent prompt 1 is recognized as a new `(seat,prompt_id)` pair. This is first-prompt progression only, not a full duel or Field integration. Claude's independent report remains outstanding; Windows OCG DLL runtime is unproven.
> - **PR #114** strict seat-scoped location decoder: current head `4725060ba09ad6e686b9ef48a90256ac9876009c`, Draft, exact CI **5/5 PASS**; Godot decoder smoke **46 PASS / 0 FAIL**. Pally exact-head PASS on `4725060`; it confirms a style-only test change to use `Decoder.QUERY_DEFENSE`. The decoder itself is unchanged from Pally's full PASS + probe/mutation audit on `4a845614`: strict flags, signed ATK/DEF, 336/336 real-core decodes, broad mask rejection, and zero leaks across 1,304 hidden opponent cards. Claude's independent parser audit remains outstanding. This PR is decoder-only, not live Field wiring.
> - **PR #115** local OCG-data guard and Windows export documentation: current head `e34a5a1b3ec57f9864fa3d06ede672befe9b01fc`, Draft, exact CI **5/5 PASS**; Pally exact-head PASS. The initial FAIL on `e235063` was corrected, then Pally PASSed `786f7b0`; a final no-trailing-slash `bin` ignore pattern on `e34a5a1` also PASSed. Current Windows artifact is one EXE with embedded resources; Windows OCG DLL runtime remains unproven.
> - **PR #116** Field LP unknown-state guard: current head `351e305024f2f7ed36d7b20f1304d6b1d65b4ce1`, Draft, exact CI **5/5 PASS**; Pally exact-head PASS with local Godot 4.8 run and fault injection proving the positive-int and float tests fail under the targeted mutants. Missing, malformed, negative and float LP display unknown; valid positive integers and explicit zero display numerically. Low note: the test commit message does not mention fault injection; future live LP sources must provide integer values. This does not add an LP source or live adapter.
> - **PR #108** documentation/agent handoff branch: last verified head `a74effc03715138762aa1976c4ed53603a87f87d`, exact CI **5/5 PASS**. This checkpoint refresh will move the branch again, so do not carry these green checks to the next SHA. Keep Draft/unmerged.
> - **PR #79 is superseded/unsafe** because its stale branch reintroduces raw GDScript `process/respond/query_location(viewer,...)` APIs. Use #112's seat-only path.
> - Phase 1 is not complete: live sanitized Field projection/actions and the NPC → real duel → actual win/loss/draw → exact town return → save/reload/recovery loop remain. Keep AI gated until the live Field and mission result path are proven. Seat 0 remains the human and seat 1 the opponent; coin toss only selects who starts. The old repository stays read-only.



## Role
Own focused GDScript/Godot/tests, data tooling, and explicitly assigned C++/GDExtension work. You are an implementation contributor, not product owner. Recent deliveries:
- PR #103 was merged: presentation-only turn counter correction.
- PR #104 is merged on current main (`c7691cb34a4d2fe68bd7c8401936d57bb0e60543`): Deck Editor + 30-zone Duel Field presentation. Pally's merge evidence: 69 graphical PASS / 0 FAIL at 1280×720 and 640×360 plus 11 headless/UI checks. The Field remains preview-only and is not connected to live OCG state.
- PR #106 is the coordinator's Draft safe-seat DuelController port at `9f5b3cafff3cdea4416fbca22a7066a267ee352f`. Exact CI 6/6 PASS including real Linux GDExtension load/controller smoke (196 prompts; 90 seat-0 answers; 106 seat-1 answers; stopped safely before unsupported prompt). Pally's D6 review PASS: `min=0,max=1` encodes zero choices as 8 bytes and one choice as 12 bytes; local regression 191 PASS / 0 FAIL and fault injection proved the test catches reverting the fix. D1 full-range/cancel still waits for #109 acceptance/rebase. Keep Draft; Field/AI not wired.
- PR #107 is your Draft anime-style player model at `f5b6a119b56f2ba6fcedb8d18df24bc5ec6e503d`, with 4/4 CI green. Keep it Draft until the model is reviewed graphically and reconciled with the approved character direction and the separate #98 player-scene work.

Do not assume task receipt, current quota, or availability without a new report/commit.

## Immediate work — Phase 1 current gates
- PR #104 is already merged. Do not reopen or duplicate its Deck Editor/preview Field work.
- #109 exact head `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`: exact CI 7/7 PASS; Pally exact-head native/audit review PASS; parser/golden reports 53 audited stores / 0 unresolved, and exact-source ASan/UBSan suites are clean. Claude's independent full B1/B2/B3 review remains required before merge.
- #106 exact head `9f5b3cafff3cdea4416fbca22a7066a267ee352f`: exact CI 6/6 PASS, D6 Pally PASS; Claude review and D1 after native rebase are outstanding.
- #112 exact head `522a4010edc2cfc956bd05c9b9599b6349de467e`: exact CI 6/6 PASS and Pally exact-head PASS. Main project loaded the extension, opened the two-seat host, answered seat0 prompt_id 1, and observed seat1 prompt_id 1 as a distinct `(seat,prompt_id)` with zero refusals. Claude's independent review remains outstanding; this is first prompt progression, not a full duel.
- #114 exact head `4a845614a3018e5930dc263ff265831205686f49`: exact CI 5/5 PASS; decoder suite 46 PASS / 0 FAIL. Pally current-head review PASS confirms supported flag mask, signed ATK/DEF, 224/224 supported-mask real-buffer decodes, and zero leaks across 978 hidden-opponent cards. Claude's independent parser audit remains outstanding. Pally's low notes: mutation injection was not rerun in that round and one test uses a literal defense mask.
- #79 is superseded/unsafe. Continue only with #112's seat-only path.
- Next implementation after reviews/rebases: connect the live Field to sanitized seat projections and host-bound seat0 actions. Do not expose raw stream/query bytes or create an AI/autoresponder in this step. Then build offline AI for fixed seat1, then do copy-only selected legacy data transfer, then complete NPC→duel result→town return/save/reload.
- Do not modify the old repository. Keep all PRs Draft until exact-head CI and independent review gates are closed.
## Next suitable implementation areas
Follow the current Phase 1 gates; do not skip ahead. Pally's #114/#115/#116 reviews are closed; do not re-request them. Claude's independent reports for #109/#106/#112/#114 remain the review blocker before the native/controller cutover:
1. Close exact-head independent reviews for #109 native seat/privacy hardening, #106 controller/D6/D1, #112 main-project seat-only extension, and #114 current decoder. Rebase/merge #109 first, then rebase #106, then reconcile #112 with the accepted controller/native base.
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
