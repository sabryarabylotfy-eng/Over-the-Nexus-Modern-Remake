# Claude — Implementation Contributor and Source Auditor

## Authoritative checkpoint override — 2026-12-30 14:05Z

This block supersedes older PR/head/status summaries below. Always verify the live PR head and exact-head CI before acting.

- **PR #117** (branch `claude/pr112-full-duel-test`) current head: `8fe9dd3d08a48bc2b1a29d112b45aa39ce4a1e84`, Draft. The prior exact head `5179729` passed all four workflows and full-duel seeds 11/22/33, but only proved a populated opponent MZONE. The later telemetry head `259127c` showed no facedown/non-public MZONE card on any seed. Current test driver explicitly prefers a legal seat-1 Monster Set (MSET type 3, index 0), then requires a genuinely facedown opponent MZONE record: POSITION has a POS_FACEDOWN bit (0x02/0x08), IS_PUBLIC=false, CODE absent. Hidden records must contain only POSITION, IS_PUBLIC and QUERY_END; duplicate fields, malformed lengths and extra private metadata fail closed. The test exits 10 if opponent MZONE stays empty, 11 if no facedown hidden card is exercised. Exact-head CI run `52763675180` passed; all four workflows are green. Full-duel seeds 11/22/33 each exited 0 and reported `opponent_mzone_facedown_card_seen=true`; own draws retained codes, opponent draws had zero codes, replay was refused, and each duel produced a winner. Pally independent review remains pending.* Pally exact-head review is pending.
- **PR #114** (`chatgpt/live-field-query-decoder`) current head: `9a8f965dcb15a334d7d6426aa72f42d4d8cec798`, Draft, exact CI **4/4 PASS**. It adds a pre-query policy denying QUERY_CODE for Deck locations (owner or opponent), strict position-bit validation in location context, and overlay sequence handling so overlay loc-info is not misread as battle position. Exact-head Pally/Claude review is still pending.
- **PR #108** docs branch current head: `48824ef3a6dabd686b77c850c61da40a8852994b`, Draft. Its previous docs head `c1b857f` passed 4/4, but no exact-head result is yet claimed for `48824ef`; the docs runs are still in progress/queued.
- **PR #109** native privacy/response hardening: `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`, Draft, exact CI passed. Medium integration follow-ups remain: SELECT_CARD hidden candidate-to-position mapping, owner Deck identity policy for prompt 23/26 (SORT_CARD stays hidden), and type-19 owner-code redaction. Owner policy for 23/26 remains undecided.
- **PR #106** seat-aware DuelController: `9f5b3cafff3cdea4416fbca22a7066a267ee352f`, Draft. D6 PASS; D1 full-range/cancel and unsupported prompt families remain incomplete. Keep #106 as the single owner of `scripts/duel_controller.gd`; #112/#117 are a stacked integration path and must be reconciled/rebased rather than independently merging a duplicate controller.
- **Phase-one gates remain closed for live Field wiring and AI** until native/controller source review and reconciliation are done, the sanitized live Field snapshot/action path is proven, and NPC → actual OCG result → return/save/reload/recovery works. Seat 0 is always human; seat 1 is opponent; coin toss only chooses first player. Windows OCG DLL build/load/runtime is not proven.

## Authoritative review update — 2026-12-30 13:00Z
This update supersedes older review assignments/status text in this file. Current heads: #109 `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`; #106 `9f5b3cafff3cdea4416fbca22a7066a267ee352f`; #112 `522a4010edc2cfc956bd05c9b9599b6349de467e`; #114 `4725060ba09ad6e686b9ef48a90256ac9876009c`; #108 `609f8abd919b6bf464e43385fd31ae354b641595`.
- #109: Claude PASS with medium follow-ups; #106: conditional PASS only, D1 and prompt-family coverage remain incomplete; #112: FAIL because its GDExtension-level multi-prompt real-duel test was removed; #114: PASS with owner-Deck QUERY_CODE and position-validation follow-ups.
- #112 repair: Claude announced a new branch `claude/pr112-full-duel-test` to port the full-duel test into the main project and resolve packaging. This is work-in-progress only; no commit, test result, or passing PR is verified yet. Keep #112 blocked until exact-head CI proves full-duel WIN seeds 11/22/33, hidden-card privacy, and duplicate-response refusal.
- #106 and #112 both contain the same 866-line `scripts/duel_controller.gd` blob (`c594e9fe`). Assign one PR as the single controller owner; rebase the other after that file lands once. Do not merge both copies independently.
- #110 is superseded as a competing Field implementation. Instinct's report says the preferred work is on `instinct/tagforce-slab`, but the branch is not yet on origin and owner approval is not directly evidenced by a user-authored Team Room comment. Treat it as a proposed direction pending pushed branch and explicit owner confirmation. Do not spend QA on #110 unless the owner reverses this decision.
- #108 exact head `609f8abd919b6bf464e43385fd31ae354b641595`: CI 5/5 PASS, but Pally consistency review FAIL due stale contradictory status in five other agent docs and stale text within updated docs. Fix documentation consistency before merge.
- #115 artifact is one EXE with embedded PCK; do not describe the current artifact as EXE + external PCK. #110 is Draft and superseded, not merged. No live Field adapter or AI until the live sanitized OCG state/action and real mission result/recovery path are proven. Seat 0 = human, seat 1 = opponent; coin toss selects only first player.


Read `AGENTS.md`, recent Team Room comments, and the current PR list before every task.

> **Current verified checkpoint — 2026-12-30.** This block supersedes older PR/head and review statuses below.
>
> - Current `main`: `c7691cb34a4d2fe68bd7c8401936d57bb0e60543`. PR #104 Deck Editor + 30-zone Duel Field presentation is merged; the Field remains preview-only and has no live OCG state/action adapter.
> - **PR #109** native seat privacy/response hardening: `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`, Draft, exact check-runs **7/7 PASS**. Pally exact-head native/audit review PASS; 53 audited stores / 0 unresolved; native seat-host duels seeds 11/22/33 WIN with zero opponent draw identities in seat 0. Exact-source ASan/UBSan suites also PASS. Claude reported PASS with medium follow-ups; see authoritative review update above.
> - **PR #106** seat-aware DuelController: `9f5b3cafff3cdea4416fbca22a7066a267ee352f`, Draft, exact check-runs **6/6 PASS**. Pally D6 PASS: `min=0,max=1` encodes zero choices in 8 bytes and one in 12; 191 controller tests PASS / 0 FAIL with fault-injection regression. D1 full-range/cancel remains gated on #109 landing on main, rebase, and native-host proof. Claude reported conditional PASS; see authoritative review update above.
> - **PR #112** main-project seat-only GDExtension path: `522a4010edc2cfc956bd05c9b9599b6349de467e`, Draft, exact check-runs **6/6 PASS** and Pally exact-head PASS. Main project loads the extension and opens a two-seat host; seat 0 answers prompt 1, then seat 1's independent prompt 1 is recognized as a new `(seat,prompt_id)` pair. This is first-prompt progression only, not a full duel or Field integration. Claude reported FAIL on missing full-duel GDExtension test coverage; Windows OCG DLL runtime is unproven.
> - **PR #114** strict seat-scoped location decoder: current head `4725060ba09ad6e686b9ef48a90256ac9876009c`, Draft, exact CI **5/5 PASS**; Godot decoder smoke **46 PASS / 0 FAIL**. Pally exact-head PASS on `4725060`; it confirms a style-only test change to use `Decoder.QUERY_DEFENSE`. The decoder itself is unchanged from Pally's full PASS + probe/mutation audit on `4a845614`: strict flags, signed ATK/DEF, 336/336 real-core decodes, broad mask rejection, and zero leaks across 1,304 hidden opponent cards. Claude reported PASS with follow-ups. This PR is decoder-only, not live Field wiring.
> - **PR #115** local OCG-data guard and Windows export documentation: current head `e34a5a1b3ec57f9864fa3d06ede672befe9b01fc`, Draft, exact CI **5/5 PASS**; Pally exact-head PASS. The initial FAIL on `e235063` was corrected, then Pally PASSed `786f7b0`; a final no-trailing-slash `bin` ignore pattern on `e34a5a1` also PASSed. Current Windows artifact is one EXE with embedded resources; Windows OCG DLL runtime remains unproven.
> - **PR #116** Field LP unknown-state guard: current head `3c7e197d6cebe896ec50d73dfcc4da2eb7e25d72`, Draft, exact CI **5/5 PASS**. Implementation and regression assertions are unchanged from Pally PASS head `351e305`; this head adds comments only documenting the fault-injection proof and updates the commit message. Missing, malformed, negative and float LP display unknown; valid positive integers and explicit zero display numerically. No live LP source or Field adapter is added.
> - **PR #108** documentation/agent handoff branch: exact current head `52a8a7de5f124a29e7fff49c343eba8bca06d4ee`, documentation-only, Pally PASS and exact CI **5/5 PASS**. All 11 agent/handoff/roadmap files match the current PR heads and outstanding gates. Keep Draft/unmerged.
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
- #114 exact head `4725060ba09ad6e686b9ef48a90256ac9876009c`: exact CI 5/5 PASS; decoder suite 46 PASS / 0 FAIL. Pally exact-head PASS on the style-only fixture change. The unchanged decoder implementation at `4a845614` has full Pally audit/probe/mutation evidence: supported-mask 336/336 real-core decodes, broad mask rejected, zero leaks across 1,304 hidden-opponent cards, and five mutation attempts caught their targets. Claude reported PASS with follow-ups.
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
