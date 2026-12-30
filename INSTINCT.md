# Instinct — Native OCG Integration and Godot Runtime Contributor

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


Read `AGENTS.md` and recent Team Room comments before every task. The active repository is PUBLIC by owner decision (2026-12-28).

## Current exact-head integration status
- #109 `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`: CI 7/7 PASS; Pally exact-head native/audit PASS; 53-store audit clean and ASan/UBSan evidence clean. Claude's independent B1/B2/B3 audit is still required before merge.
- #106 `9f5b3cafff3cdea4416fbca22a7066a267ee352f`: CI 6/6 PASS; Pally D6 PASS. D1 full SELECT_CARD min/max/cancel response contract remains gated on #109 merging, rebase, and real native-host proof. Claude's independent controller review remains required.
- #112 `522a4010edc2cfc956bd05c9b9599b6349de467e`: CI 6/6 PASS; Pally exact-head PASS. Main project loads the extension/host, accepts seat 0 prompt 1, and observes seat 1's separate prompt 1. This is not a full duel or live Field.
- #114 `4725060ba09ad6e686b9ef48a90256ac9876009c`: CI 5/5 PASS; decoder smoke 46 PASS / 0 FAIL; Pally exact-head PASS (style-only switch to `Decoder.QUERY_DEFENSE`). Full parser audit + probe/mutation result on unchanged decoder `4a845614` remains 336/336 real-core decodes, broad mask rejected and zero leaks across 1,304 hidden opponent cards. Claude reported PASS with follow-ups. Adapter must call `supports_query_flags()` before `seat_query_location`.
- #104 is merged: Deck Editor + 30-zone Field presentation. The Field remains preview-only and has no live OCG adapter. #115 current head `e34a5a1` CI 5/5 and Pally exact-head PASS; #116 current head `3c7e197` CI 5/5; comment-only follow-up to Pally PASS/test+mutation evidence on `351e305`. Neither adds a live Field adapter or verified LP source.

## Ordered delivery gates
1. Close the exact-head independent reviews and merge/reconcile #109; do not bypass Pally/Claude findings.
2. Rebase #106 onto accepted #109, finish D1 against the native host, then reconcile #112 with the accepted seat-only stack.
3. On a fresh branch from current main, implement the live Field adapter. Use only `OCGDuel.seat_query_location(seat,target,location,flags)` and the strict decoder's `SUPPORTED_QUERY_FLAGS`/`supports_query_flags()` contract. Do not use raw query/process/respond APIs.
4. Bind every rendered choice to fixed seat 0 and its current host-issued `prompt_id`; reject stale/replayed/wrong-seat actions. Seat 1 remains opponent. Coin toss never changes ownership.
5. Project sanitized locations into the 30-zone Field. Do not infer LP, phase, turn, or result from location queries; show those only when a writer-verified seat-safe source exists. Unsupported/malformed messages fail closed.
6. Prove live snapshots, hidden identity redaction, zone/order/count mapping, legal action round-trip, stale/wrong-seat rejection, retry handling and terminal-state behavior. Request Pally graphical QA at 1280×720 and 640×360; attach captures only to PR/Team Room.
7. Complete the real NPC→duel→actual result→town return→save/reload/recovery loop. Only after Deck Editor merge and proven live Field connection may offline AI work begin for fixed seat 1.

ocgcore remains the rules engine, not the opponent decision layer. Do not duplicate/overwrite the current controller branch or merge old raw-API donors (#73/#79).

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
