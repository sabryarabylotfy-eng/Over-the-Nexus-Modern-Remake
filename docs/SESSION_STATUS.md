# Session Status — 2026-12-29 (verified update, 23:50 Cairo)

> **Current verified checkpoint — 2026-12-30 (Cairo). This block supersedes stale PR/head statuses in older notes below.**
>
> - Current `main`: `c7691cb34a4d2fe68bd7c8401936d57bb0e60543`. PR #104 Deck Editor + Duel Field presentation and PR #105 workflow/docs are merged. The Duel Field is still preview-only: its 30-zone board accepts generic `set_state(Dictionary)` and does not yet consume live OCG state or issue host-bound actions.
> - **PR #109** native seat privacy/response hardening: head `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`, Draft, exact-head CI **7/7 PASS**. Native Bridge confirms the 53-store bounds audit has 0 unresolved stores, audience/seat/host/shuffle suites pass, and real seat-host duels on seeds 11/22/33 win with zero opponent draw identities exposed to seat 0. GDExtension and Godot/Windows export checks pass. Pally's earlier full source review on `fd3b53b` was PASS/no blocker; the counted-shape audit extension/golden update on `afdaeae` awaits Pally confirmation. Claude's full independent B1/B2/B3 review remains outstanding.
> - **PR #106** seat-aware DuelController: head `9f5b3cafff3cdea4416fbca22a7066a267ee352f`, Draft, exact-head CI **6/6 PASS**. D6 is fixed for optional SELECT_CARD `min=0,max=1`: empty submit is 8 bytes, one-card submit 12 bytes, both covered by regression tests. Real GDExtension smoke passed; it reports 196 prompts, 90 seat-0 answers, 106 seat-1 answers, and stops safely at the first unsupported prompt. Pally's exact-head D6 re-review and Claude's controller review remain pending. D1 full-range/cancel still requires #109 acceptance, rebase, and real native proof.
> - **PR #112** main-project GDExtension path: head `522a4010edc2cfc956bd05c9b9599b6349de467e`, Draft, based directly on current main. Exact-head CI **6/6 PASS**. The main project loaded `res://addons/ocgduel`, opened the real OCG core and two-seat host, seat 0 answered its first offered idle action at `prompt_id=1`, and seat 1's independent `prompt_id=1` was recognized as a new `(seat,prompt_id)` pair; refusals stayed zero and the required main-project success marker printed. This proves first host-bound prompt progression, not a full match or live Field UI. Windows EXE+external PCK export passes; Windows OCG DLL runtime remains unproven. Pally and Claude exact-head integration reviews remain outstanding.
> - **PR #79 is superseded/unsafe**: its stale branch reintroduces raw `process/respond/query_location(viewer,...)` GDScript bindings and must not be merged. Use #112 as the current safe-seat integration path.
> - No AI, legacy data copy, or live Duel Field wiring yet. Do not start AI until reviewed native/controller code is accepted and the Field demonstrably consumes sanitized live OCG state. The old repository remains read-only.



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
- **PR #109 — native privacy/response hardening**: Draft at `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`; exact-head CI 7/7 PASS. Native Bridge audit is 53 stores / 0 unresolved; audience/seat/host/shuffle tests and real seat-host duels on seeds 11/22/33 pass, with zero opponent draw identities exposed to seat 0. Pally's full C/H review on `fd3b53b` applies to byte-identical native code; the new audit parser/golden was regenerated and checked on `afdaeae`. Claude's independent B1/B2/B3 review remains outstanding. Rebase to current main only after reviews.
- **PR #106 — safe-seat DuelController**: Draft at `9f5b3cafff3cdea4416fbca22a7066a267ee352f`; exact-head CI 6/6 PASS including real GDExtension smoke. Pally D6 PASS: zero-of-one SELECT_CARD is 8 bytes and one-of-one is 12 bytes; 191 local tests PASS / 0 FAIL and reverting the fix fails the regression. D1 full-range/cancel needs #109 acceptance/rebase + real host proof; Claude controller review remains outstanding.
- **PR #112 — main-project GDExtension**: Draft at `522a4010edc2cfc956bd05c9b9599b6349de467e`; exact-head CI 6/6 PASS, Pally exact-head PASS. Main project loaded the extension, opened real OCG + seat host, seat 0 answered prompt_id 1, and seat 1's independent prompt_id 1 was recognized as a new `(seat,prompt_id)`; refusal counters stayed zero, success marker printed. This proves first prompt progression, not a full match or live Field UI. Claude review remains outstanding; Windows native DLL runtime unproven.
- **PR #79**: superseded/unsafe; its stale branch reintroduced raw GDScript process/respond/query APIs. Do not merge.
- **PR #91**: fake-driver mission scaffold. Production NPC→duel→result→return/save/reload is not yet wired.
- **PR #98**: Crash Town art pass; movement proof and remaining visual corrections still pending.
- **PR #107**: separate anime-style model, CI green; visual/style review still pending.
- **PR #108**: docs/handoff refresh, Draft. Current head/checks must be read live; do not assume docs CI is green unless the exact-head workflow says so.
- **Windows extension**: Windows demo EXE + external PCK export passes; Windows x86_64 OCG DLL build/load and real-duel runtime remain unproven.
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
7. Separately prove Windows x86_64 GDExtension build/load/real-duel runtime; Windows demo EXE/PCK export alone is insufficient.

## Evidence rules
Always distinguish exact-head code review, automated CI, native C harness, GDExtension load, graphical QA, and end-to-end gameplay. A request is not a completion. Never claim transactional response acceptance because pinned `OCG_DuelSetResponse` returns void.
