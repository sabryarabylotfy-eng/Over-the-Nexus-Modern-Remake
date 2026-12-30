# Project Progress Dashboard

## Latest independent review override — 2026-12-30
This block supersedes earlier assignments and review statuses in this document.
- #109 Claude PASS at `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`, with medium live-integration follow-ups: preserve distinct hidden SELECT_CARD candidate-to-position mapping; owner Deck identity policy for prompt 23/26 (SORT_CARD remains hidden); fix type-19 owner-code redaction. Pally confirms these are not all native-layer merge blockers, but must close before live Field wiring. Owner decision on 23/26 remains pending.
- #106 Claude conditional PASS at `9f5b3cafff3cdea4416fbca22a7066a267ee352f`; D1 full-range/cancel not proven end-to-end; prompt families 20–26, 132, 140–143 unsupported. Do not call this full-duel ready.
- #112 Claude and Pally re-review FAIL at `522a4010edc2cfc956bd05c9b9599b6349de467e`: its first-prompt smoke did not replace the deleted full-duel proof. PR #117 restores the full-duel path; see the current exact-head test status below. This does not resolve the duplicate controller ownership issue.
- **#114** decoder latest head `9a8f965dcb15a334d7d6426aa72f42d4d8cec798`, Draft, exact CI **4/4 PASS**. Pre-query guard denies `QUERY_CODE` for Deck requests (owner/opponent), position bits are validated in location context, and overlay sequence is preserved separately from battle position. Pally exact-head review remains pending.
- #110 is superseded by Instinct's owner-approved direction on `instinct/tagforce-slab`; do not merge or spend further QA on #110's conflicting Field geometry. Previous #110 graphical-QA assignment is obsolete. No PR closure was performed here.
- **PR #117 — full-duel proof + facedown MZONE coverage follow-up**: current head `8fe9dd3d08a48bc2b1a29d112b45aa39ce4a1e84`, Draft. The prior exact head `5179729` passed 4/4 CI and full-duel seeds 11/22/33, but only proved populated MZONE. `259127c` reported `opponent_mzone_hidden_card_seen=false` on all seeds. Current test driver prefers a legal seat-1 MSET when available; the final test requires a facedown, non-public opponent MZONE record (position bits 0x02/0x08, public=false, code absent), and rejects any hidden-record metadata beyond POSITION/IS_PUBLIC/END. It exits 10 if MZONE is empty and 11 if no facedown hidden card is observed. Exact-head CI run `52763675180` passed 4/4. Full-duel seeds 11/22/33 each exited 0 and confirmed a facedown, non-public opponent MZONE record with no CODE; own draws retained codes, opponent draws had zero codes, replay was refused, and each duel produced a winner. Pally review of `8fe9dd3` remains pending. #106 remains sole controller owner; #112/#117 stack reconciliation is required before merge. Windows OCG DLL runtime remains unproven.
- AI remains gated. The live Field adapter and NPC → actual OCG result → return/save/reload/recovery loop are still incomplete. Seat 0 = human; seat 1 = opponent; coin toss only chooses first player.


> Tracking-only document. Latest verified update: **2026-12-30**, after PR #108 exact CI 4/4 PASS and PR #117 follow-up head/CI status refresh. This dashboard is not a weighted completion percentage. It must distinguish merged work, open PRs, automated CI, graphical QA, and unverified integration.

> **Current verified checkpoint — 2026-12-30.** This block supersedes older PR/head and review statuses below.
>
> - Current `main`: `c7691cb34a4d2fe68bd7c8401936d57bb0e60543`. PR #104 Deck Editor + 30-zone Duel Field presentation is merged; the Field remains preview-only and has no live OCG state/action adapter.
> - **PR #109** native seat privacy/response hardening: `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`, Draft, exact check-runs **7/7 PASS**. Pally exact-head native/audit review PASS; 53 audited stores / 0 unresolved; native seat-host duels seeds 11/22/33 WIN with zero opponent draw identities in seat 0. Exact-source ASan/UBSan suites also PASS. Claude's independent B1/B2/B3 report remains outstanding.
> - **PR #106** seat-aware DuelController: `9f5b3cafff3cdea4416fbca22a7066a267ee352f`, Draft, exact check-runs **6/6 PASS**. Pally D6 PASS: `min=0,max=1` encodes zero choices in 8 bytes and one in 12; 191 controller tests PASS / 0 FAIL with fault-injection regression. D1 full-range/cancel remains gated on #109 landing on main, rebase, and native-host proof. Claude reported conditional PASS; D1 remains unproven.
> - **PR #112** main-project seat-only GDExtension path: `522a4010edc2cfc956bd05c9b9599b6349de467e`, Draft, exact check-runs **6/6 PASS** and Pally's earlier PASS is superseded by the joint Claude/Pally FAIL: the GDExtension-level full-duel test was deleted. A first-prompt smoke remains, but does not replace multi-prompt WIN/privacy/replay coverage. Claude has announced a repair branch; no repair is verified yet. Windows OCG DLL runtime is unproven.
> - **PR #114** strict seat-scoped location decoder: current head `4725060ba09ad6e686b9ef48a90256ac9876009c`, Draft, exact CI **5/5 PASS**; Godot decoder smoke **46 PASS / 0 FAIL**. Pally exact-head PASS on `4725060`; it confirms a style-only test change to use `Decoder.QUERY_DEFENSE`. The decoder itself is unchanged from Pally's full PASS + probe/mutation audit on `4a845614`: strict flags, signed ATK/DEF, 336/336 real-core decodes, broad mask rejection, and zero leaks across 1,304 hidden opponent cards. Claude reported PASS with follow-ups. This PR is decoder-only, not live Field wiring.
> - **PR #115** local OCG-data guard and Windows export documentation: current head `e34a5a1b3ec57f9864fa3d06ede672befe9b01fc`, Draft, exact CI **5/5 PASS**; Pally exact-head PASS. The initial FAIL on `e235063` was corrected, then Pally PASSed `786f7b0`; a final no-trailing-slash `bin` ignore pattern on `e34a5a1` also PASSed. Current Windows artifact is one EXE with embedded resources; Windows OCG DLL runtime remains unproven.
> - **PR #116** Field LP unknown-state guard: current head `3c7e197d6cebe896ec50d73dfcc4da2eb7e25d72`, Draft, exact CI **5/5 PASS**. Implementation and regression assertions are unchanged from Pally PASS head `351e305`; this head adds comments only documenting the fault-injection proof and updates the commit message. Missing, malformed, negative and float LP display unknown; valid positive integers and explicit zero display numerically. No live LP source or Field adapter is added.
> - **PR #108** documentation/agent handoff branch: last previously reviewed head `52a8a7de5f124a29e7fff49c343eba8bca06d4ee`, documentation-only, Pally PASS and exact CI **5/5 PASS**. Docs were subsequently updated; latest exact head and consistency status are recorded in the authoritative review update above. Keep Draft/unmerged.
> - **PR #79 is superseded/unsafe** because its stale branch reintroduces raw GDScript `process/respond/query_location(viewer,...)` APIs. Use #112's seat-only path.
> - Phase 1 is not complete: live sanitized Field projection/actions and the NPC → real duel → actual win/loss/draw → exact town return → save/reload/recovery loop remain. Keep AI gated until the live Field and mission result path are proven. Seat 0 remains the human and seat 1 the opponent; coin toss only selects who starts. The old repository stays read-only.



## Approved project direction
- Fidelity: expanded; original story/world is the spine.
- World: hybrid; rebuild original areas and add compatible optional expansion.
- Duels: hybrid; authentic OCG rules with modern readable card-first presentation.
- Platform: PC first, offline, single-player.
- No 3D monster models; Ace summons may use original 2D/card-led cinematics.
- Repository is PUBLIC by owner decision (2026-12-28); public visibility does not license redistribution of protected assets.

## Current phase and first milestone
**Formal phase: Phase 1 of 5 — Game Foundation.** The first exit criterion is a real in-game loop:
Crash Town NPC/quest → real OCG duel → actual win/loss → return to world → save/reload/recovery.
Native harness wins, presentation-only UI, and Windows demo export do not satisfy this gate.

## Latest verified baseline

| Area | Status | Evidence / limitation |
|---|---|---|
| OCG per-seat boundary | Merged | PR #100 `adefc943...`; Issue #83 closed. Exact-head CI 6/6, Pally PASS, seeds 11/22/33 through native and GDExtension seat surface, zero opponent draw identities in seat 0, raw production process/respond/query_location(viewer,...) absent. |
| Post-merge main | Passed | Native bridge, GDExtension, Godot validation, Workflow lint all passed after #100 merge. |
| Turn counter prototype | Merged | PR #103 `a5c4baa...`; Pally graphical PASS at 1280×720 and 640×360, 25/25 checks per resolution; Turns 1–5 and demo summon reset. Presentation-only. |
| Deck Editor + Duel Field presentation | Merged / presentation-only | PR #104 merged on current main `c7691cb`. Pally graphical QA: 69 PASS / 0 FAIL at 1280×720 and 640×360; 11 headless/UI checks. Deck Editor saves/loads and validates; the 30-zone Field is still a preview and does not consume live OCG state/actions. |
| Native privacy / response validation | Draft / exact CI 7/7 PASS | PR #109 head `afdaeae`. Native Bridge: 53 audited stores / 0 unresolved; audience, seat, host and shuffle suites pass; real seat-host duels seeds 11/22/33 WIN with no opponent draw identities exposed to seat 0. Pally's full source review on `fd3b53b` applies to byte-identical C/H code; parser/golden addendum confirmed, while exact-head Claude review remains outstanding. |
| Main-project GDExtension | Draft / exact CI 6/6 PASS; first prompt progression proven | PR #112 head `522a401` based on current main. Main project loads the GDExtension, opens the OCG engine + two-seat host, seat 0 answers prompt_id 1, then seat 1 receives its own prompt_id 1 correctly recognized as a new `(seat,prompt_id)` pair; refusals zero. This is not a full duel or live Field UI. Pally earlier PASS reclassified FAIL after test deletion was identified; Claude reported FAIL. #79 is superseded/unsafe. |
| Mission duel seam | Scaffold only | PR #91 still uses a fake driver; NPC challenge → real duel → actual result → town return → save/reload/recovery is not wired. |
| Windows native extension | Not proven | Windows demo EXE/PCK export is not a Windows x86_64 GDExtension real-duel runtime. |
| Legacy data | Verified availability | 4,058 passcodes resolved; 3,827 script-marked entries have file matches. Not exhaustive effect-execution proof. |
| Offline opponent AI | Not implemented / gated | Begin only after reviewed native/controller code is accepted and the live Duel Field consumes sanitized OCG state/actions. Seat 1 stays the opponent; do not swap seat identity on coin toss. |

## Immediate execution order — requested sequence
1. Close Pally/Claude exact-head reviews and rebase/merge #109 native hardening onto current main.
2. Rebase #106 onto the accepted native base, prove D1 full-range/cancel against the real host, then merge only after exact CI + independent review.
3. Complete Pally/Claude review and reconcile #112's main-project GDExtension path with the accepted #109/#106 heads. Its current first-prompt smoke is green, but it does not prove a full duel.
4. Connect the preview-only Duel Field to sanitized live OCG state/query projections and seat-0 host-bound prompts/actions; test privacy, retry, stale IDs, zones, LP, phase, result and graphical behavior.
5. **Only after steps 1–4: build the offline opponent AI** for fixed seat 1. Seat 0 remains the human; coin toss changes only who starts.
6. **Only after AI works: copy selected legacy card records/deck definitions** from the old project into the new project, copy-only; keep the old repository read-only and prohibited binaries/assets out of public history.
7. Finish the Crash Town NPC/quest → actual duel result → town return → save/reload/recovery loop.
8. Validate Windows x86_64 GDExtension DLL build/load + real duel runtime separately.

## Evidence discipline
- Do not infer project completion from number of closed PRs.
- Do not report impression-based percentages.
- A review request is pending until reviewer posts exact-head PASS/FAIL.
- A headless test does not prove visual quality; a C harness does not prove production GDScript integration.
- A successful Windows demo export does not prove native extension support.
- A fake duel driver does not prove real duel flow.
- QA screenshots/recordings belong as PR/Team Room attachments only, not in Git/artifacts/releases.

## Recent verified changes
- 2026-12-30: PR #109 advanced to `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`; exact CI 7/7 PASS. The audit extension covers counted writer layouts t=14/t=31/t=143 and regenerates to 53 stores / 0 unresolved. Pally confirmed the native C/H source tree is byte-identical to its earlier full-reviewed PASS tree; Claude full B1/B2/B3 review remains outstanding.
- 2026-12-30: PR #106 advanced to `9f5b3cafff3cdea4416fbca22a7066a267ee352f`; exact CI 6/6 PASS including real GDExtension controller smoke (196 prompts, 90 seat0 answers, 106 seat1 answers). Pally D6 PASS; local controller tests 191 PASS / 0 FAIL and fault injection shows the regression catches the old 4-byte response. D1 full-range/cancel and Claude review remain.
- 2026-12-30: PR #112 advanced to `522a4010edc2cfc956bd05c9b9599b6349de467e`; exact CI 6/6 PASS, Pally independent PASS. Main project loaded the extension, opened real OCG/seat host, seat0 answered prompt 1, seat1's independent prompt 1 was recognized via `(seat,prompt_id)`, refusal counters zero, result marker printed, duel smoke exit 0. Full match/Field integration and Windows OCG DLL runtime remain unproven.
- 2026-12-29: PR #100 merged; Issue #83 closed after exact-head native/GDExtension/Godot CI and Pally PASS.
- 2026-12-29: PR #103 merged after exact-head CI and Pally graphical PASS at two resolutions.
- 2026-12-29: PR #104 received coordinator fixes for Token imports, malformed saved IDs, five-card fallback for short saved Main Decks, and immediate selected-card copy-count refresh. Current head `5d10865...` passes all four workflows; Pally has confirmed code/headless fixes but has not repeated graphical QA on this exact head.
- 2026-12-29: PR #105 documentation/agent-brief refresh merged as `3e2aee1...`.
- 2026-12-29: PR #106 advanced to `348cdd4...`; all five workflows including GDExtension passed. The bounded real-controller smoke recorded 196 prompts and passed its explicit marker, but ended before a full duel. Pally's final independent review on this exact head is pending.
- 2026-12-29: PR #107 added a separate anime-style player model; its CI is green, but independent visual/style review is pending.
