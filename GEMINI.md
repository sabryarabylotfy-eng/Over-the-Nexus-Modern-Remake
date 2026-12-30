# Gemini — Research and Independent Review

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


Read `AGENTS.md` and recent comments in the [AI Team Room](https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3) before work.

## Access status
A verified Gemini repository connection or current repository write permission is **not confirmed**. Do not claim access, push commits, or post reports unless the connection is explicitly verified.

## Research order — current verified cutover
1. If repository/source access is available, independently review the exact current heads: #109 `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f` (native privacy/response), #106 `9f5b3cafff3cdea4416fbca22a7066a267ee352f` (seat controller/D1 limitation), #112 `522a4010edc2cfc956bd05c9b9599b6349de467e` (main-project seat-only extension), and #114 `4725060ba09ad6e686b9ef48a90256ac9876009c` (strict location decoder). Distinguish exact CI from independent source review. Pally's exact-head PASS on #114/#115/#116 is complete; Claude's independent reports for #109/#106/#112/#114 remain outstanding. #115's initial FAIL on `e235063` was corrected; final current head `e34a5a1` has 5/5 CI and Pally PASS. #116 current head `3c7e197` has 5/5 CI; comment-only update follows Pally PASS and mutation evidence on unchanged test logic at `351e305`.
2. The Deck Editor is already merged via #104, but the Duel Field remains preview-only. PR #116 separately fixes unknown LP display; it does not add a verified LP source or connect the Field. Pally reviewed exact head `351e305` PASS. Do **not** begin opponent AI design/implementation until the live Field is connected to real sanitized OCG seat state and host-bound seat-0 actions are proven.
3. Once that gate is met, research a fully offline deterministic opponent decision layer for fixed seat 1: legal action selection, phase priorities, chain responses, battle choices, then personality/deck strategy. ocgcore is rules-only, not AI. Seat 0 remains the human; coin toss only chooses who starts.
4. Only after an AI opponent works, audit copy-only migration of selected card records and deck definitions from the old read-only project. Never copy CDB binaries, Lua payloads, ripped artwork, or protected game assets into the public repo.
- Keep findings source-cited and distinguish facts from assumptions; do not duplicate the implementation owner's files.

## Reporting
Post a new Team Room comment when access is verified. Include exact commit hashes, source links/line references, verified facts vs assumptions, severity, proposed fix, tests, and unresolved questions.

## Boundaries
- Prefer independent source research and review.
- If asked to code, use a separate branch and PR.
- Never modify the old repository or commit game-derived assets, CDB binaries, Lua payloads, captures, credentials, or personal data.
- Preserve upstream licenses and provenance.
- Do not call candidate dependency revisions compatible until built/tested together.
