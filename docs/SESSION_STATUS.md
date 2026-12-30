# Session Status — 2026-12-30 (verified checkpoint refresh)

## Latest independent review override — 2026-12-30
This block supersedes earlier assignments and review statuses in this document.
- #109 Claude PASS at `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`, with medium live-integration follow-ups: preserve distinct hidden SELECT_CARD candidate-to-position mapping; owner Deck identity policy for prompt 23/26 (SORT_CARD remains hidden); fix type-19 owner-code redaction. Pally confirms these are not all native-layer merge blockers, but must close before live Field wiring. Owner decision on 23/26 remains pending.
- #106 Claude conditional PASS at `9f5b3cafff3cdea4416fbca22a7066a267ee352f`; D1 full-range/cancel not proven end-to-end; prompt families 20–26, 132, 140–143 unsupported. Do not call this full-duel ready.
- #112 Claude/Pally original review FAIL at `522a401`: the first-prompt smoke did not replace full-duel proof. PR #117 later restored full duels and `5179729` passed 4/4, with populated MZONE in all seeds. But `259127c` measured hidden-MZONE telemetry false on all seeds. Current #117 head `8fe9dd3d08a48bc2b1a29d112b45aa39ce4a1e84` now drives seat-1 MSET where legal and requires a facedown, non-public MZONE record with no code or other hidden metadata (exit 11 if absent). Exact-head CI `52763675180` passed 4/4. Full-duel seeds 11/22/33 each exited 0 and confirmed a facedown, non-public opponent MZONE card with no code; own draws retained codes, opponent draws had zero codes, replay was refused, and each duel produced a winner. Pally review remains pending. Pally review pending. #106 remains sole controller owner; reconcile/rebase #112 stack before merge.
- #114 current decoder head `9a8f965dcb15a334d7d6426aa72f42d4d8cec798` passed exact CI 4/4. Added pre-query Deck identity refusal for owner and opponent, strict position-bit validation, and location-aware overlay decoding. Independent review of this follow-up remains pending; keep Draft.
- #110 is superseded by Instinct's owner-approved direction on `instinct/tagforce-slab`; do not merge or spend further QA on #110's conflicting Field geometry. Previous #110 graphical-QA assignment is obsolete. No PR closure was performed here.
- AI remains gated. The live Field adapter and NPC → actual OCG result → return/save/reload/recovery loop are still incomplete. Seat 0 = human; seat 1 = opponent; coin toss only chooses first player.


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



## Repository and scope
- Active repository: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake (PUBLIC by owner decision, 2026-12-28).
- Old `over-the-nexus-remake` remains read-only; never modify it.
- Engine: Godot 4.8. Personal, offline, PC-first single-player fan remake.
- No ripped card art/game assets, CDB binaries, Lua payloads, credentials, or QA captures in Git history/releases/artifacts.

## Project direction
The original 5D's story/world is the spine; expansion is controlled and classified. Third-person exploration, NPCs, dialogue and quests lead into OCG-backed hybrid duels. Monsters are cards, not 3D models. Ace summons may use original 2D/card-led cinematic presentation. Runtime remains offline.

Seat identity invariant: seat 0 is always the human; seat 1 is always the AI/opponent. Coin toss only determines who starts.

## Latest merged work
- PR #100 merged: `adefc943b6b8be309059ba56f86282efa09f0ca5`. Issue #83 closed after all six exact-head workflows passed, Pally independent PASS on the exact SHA, native/GDExtension/Godot real-duel seeds 11/22/33, zero opponent draw identities exposed to seat 0, replay refusal, and removal of raw production GDScript process/respond/query_location(viewer,...) bindings. Four post-merge main workflows passed.
- PR #103 merged: `a5c4baa1870cf67d2f3a8d9c681c8a91a9da6246`. Turn counter increments at each completed six-phase cycle. Pally graphical QA on exact SHA `cf0f734...`: Godot 4.8, 1280×720 and 640×360, 25/25 checks PASS at each resolution, Turns 1–5, next-turn summon reset; no viewport overflow. This remains presentation-only.
- PR #105 merged: `3e2aee1ca660f0718da9cc92dfefefa696a66bbf`. Agent instructions, handoff, session status, dashboard and roadmap were refreshed. This update corrects the #106 head/test status that changed after that merge.

## Current open work
- **PR #109 — native privacy/response hardening**: Draft at `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`; exact-head CI 7/7 PASS. Native Bridge audit is 53 stores / 0 unresolved; audience/seat/host/shuffle tests and real seat-host duels on seeds 11/22/33 pass, with zero opponent draw identities exposed to seat 0. Pally's full C/H review on `fd3b53b` applies to byte-identical native code; the new audit parser/golden was regenerated and checked on `afdaeae`. Claude reported PASS with medium follow-ups. Rebase to current main only after reviews.
- **PR #106 — safe-seat DuelController**: Draft at `9f5b3cafff3cdea4416fbca22a7066a267ee352f`; exact-head CI 6/6 PASS including real GDExtension smoke. Pally D6 PASS: zero-of-one SELECT_CARD is 8 bytes and one-of-one is 12 bytes; 191 local tests PASS / 0 FAIL and reverting the fix fails the regression. D1 full-range/cancel needs #109 acceptance/rebase + real host proof; Claude controller review remains outstanding.
- **PR #112 — main-project GDExtension**: Draft at `522a4010edc2cfc956bd05c9b9599b6349de467e`; exact-head CI 6/6 PASS, Pally exact-head PASS. Main project loaded the extension, opened real OCG + seat host, seat 0 answered prompt_id 1, and seat 1's independent prompt_id 1 was recognized as a new `(seat,prompt_id)`; refusal counters stayed zero, success marker printed. This proves first prompt progression, not a full match or live Field UI. Claude review remains outstanding; Windows native DLL runtime unproven.
- **PR #79**: superseded/unsafe; its stale branch reintroduced raw GDScript process/respond/query APIs. Do not merge.
- **PR #91**: fake-driver mission scaffold. Production NPC→duel→result→return/save/reload is not yet wired.
- **PR #98**: Crash Town art pass; movement proof and remaining visual corrections still pending.
- **PR #107**: separate anime-style model, CI green; visual/style review still pending.
- **PR #108**: docs/handoff refresh, Draft. Current head/checks must be read live; do not assume docs CI is green unless the exact-head workflow says so.
- **Windows extension**: Windows demo artifact is one EXE with embedded PCK resources; Windows x86_64 OCG DLL build/load and real-duel runtime remain unproven.
- **Live Duel Field**: PR #104's 30-zone board is merged but preview-only. It needs a sanitized live adapter for zones, card counts, LP, phase, prompt/actions and result.

## Native engine baseline
Pinned revisions:
- ocgcore: `edo9300/ygopro-core@e09e644dc833a73aec384355e7d2bc9187c4d329`
- CardScripts: `247f3ba97eb1e163a64d8cb7c45262254b7db6a2`
- BabelCDB: `9dca79decba18fb0cdd1fa036867945b6a5c915e`
- godot-cpp: `27d9dd23c83871e0619fca5dc2cddfbfd69e926a`

Full legacy data verification: 4,058 passcodes resolved; 3,827 script-marked cards have matching files; 231 no-script entries are Normal Monsters. File availability does not mean every effect has been executed/tested.

## Next execution order — owner's requested sequence
1. Close Pally/Claude exact-head review for #109, rebase it onto current main, rerun CI and merge only after approval.
2. Rebase #106 onto accepted #109; close D1 full-range/cancel with real host proof and Claude review, then merge only after exact CI.
3. Reconcile #112 with the accepted controller/native base. Its first main-project prompt progression is green and Pally PASS is recorded; Claude review is outstanding.
4. Connect the preview Field to sanitized live OCG state/query projections and seat-0 host-bound actions. Test zones, LP, phase, retry, stale/wrong-seat choices, hidden identities, unsupported prompts and terminal result; obtain graphical QA.
5. Wire NPC/quest → real duel → actual win/loss/draw → return to town → save/reload/recovery. Replace PR #91's fake driver only after the Field/controller gate.
6. **Only after reviewed native/controller code and live Field are accepted, implement offline opponent AI** for fixed seat 1. Seat 0 remains human; coin toss chooses first player only.
7. **Only after AI works, copy selected legacy card records/deck definitions** from the old project into the new project. Copy-only; old repo read-only; no protected binaries/assets.
8. Prove Windows x86_64 OCG GDExtension DLL build/load and real-duel runtime separately.
6. Complete Crash Town NPC/quest → real duel → win/loss → return → save/reload/recovery.
7. Separately prove Windows x86_64 GDExtension build/load/real-duel runtime; The embedded-resource Windows demo EXE alone is insufficient.

## Evidence rules
Always distinguish exact-head code review, automated CI, native C harness, GDExtension load, graphical QA, and end-to-end gameplay. A request is not a completion. Never claim transactional response acceptance because pinned `OCG_DuelSetResponse` returns void.
