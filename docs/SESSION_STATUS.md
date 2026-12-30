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
- **PR #104 — Deck Editor + Duel Field**, Draft at `5d1086530ad86784af8aa32c3d0ec9d1f2039bfc`.
  - Deck Editor covers Main/Extra/Side, size/copy/alias limits, Token restrictions, saved deck persistence and legacy templates.
  - Duel Field is a 30-zone presentation preview; `set_state()` accepts state but it is not yet connected to OCG rules/state.
  - Coordinator fixes: token import reporting; validate every saved section and card ID before replacing in-memory state; reject malformed/string/fractional/negative IDs; preserve previous state on failed load; save-over-existing regression.
  - Pally's prior graphical report on `d63552e` found a short-hand preview case and stale copy counter; coordinator fixed both and added regressions.
  - Exact-head CI 4/4 PASS on `5d10865`: Deck Editor tests, Duel Field tests, Godot validation, Windows demo export, Workflow lint, Progress table, Team Room page.
  - Pally verified the two follow-up code changes and headless smoke on this exact SHA (`8201117570`), but explicitly did **not** repeat graphical QA because the rendering environment was unavailable. The old 62 PASS / 1 FAIL run was on `d63552e`, not this head. Exact-head graphical QA is still pending; keep Draft.
- **DuelController integration**: PR #73 remains a code donor only; its raw `process()/respond()` API is obsolete. PR #106 is the coordinator's Draft safe-seat port at `348cdd4680297debda54eae921b1ba51f6f82632`. All five exact-head workflows passed (Godot validation, GDExtension, Workflow lint, Progress table, Team Room page). The GDExtension job built and loaded the real extension; native seat-surface duels passed seeds 11/22/33, seat 0 saw zero opponent draw identities, and replay refusal was exercised. The real controller smoke reported 196 prompts, 90 seat-0 answers and 106 seat-1 answers, then stopped at the first unsupported prompt (`ended=false`); it is not a full duel and does not connect the field. Pally's review on old head `3306c7a` was preliminary only; a final independent review on `348cdd4` is pending. The latest commit fixes SELECT_CARD multi-range decoding and has its own exact-head CI. Keep Draft; no AI.
- **PR #79**: Draft main-project extension load path at `fbeb55cdd3c2bdbc4805bb489acf54456932dd31`, still behind/diverged from current main and not yet ported to the merged seat surface. Instinct was asked to rebase it after #106 stabilizes; no confirmed newer implementation proof is recorded. A native extension proof in the nested harness does not prove the main game or exported Windows game loads it.
- **PR #98**: Draft Crash Town art pass at `4928d853c0f72b26d67fa864f0e016bf6b0f9b2e`. Pally rendered street/garage views but did not verify W movement; overview/wide views timed out. Anas was asked to fix road-line intersections and distant grey blocks and provide actual movement proof; no newer exact-head completion is confirmed.
- **PR #107**: Draft anime-style player model at `f5b6a119b56f2ba6fcedb8d18df24bc5ec6e503d`, 4/4 workflows green. It changes `main.tscn` and the player visual; keep separate from #98 and review compatibility with the approved Denim Duelist art direction before merge. CI/headless does not establish graphical model quality.
- **PR #91**: Draft mission seam/challenge/save pending marker uses a fake driver; real driver and production NPC/scene integration remain undone.
- **Windows extension**: Linux native/GDExtension proof and Windows demo export exist, but Windows x86_64 GDExtension real-duel runtime is not proven.
- Offline opponent AI is not included in ocgcore and remains a separate workstream.

## Native engine baseline
Pinned revisions:
- ocgcore: `edo9300/ygopro-core@e09e644dc833a73aec384355e7d2bc9187c4d329`
- CardScripts: `247f3ba97eb1e163a64d8cb7c45262254b7db6a2`
- BabelCDB: `9dca79decba18fb0cdd1fa036867945b6a5c915e`
- godot-cpp: `27d9dd23c83871e0619fca5dc2cddfbfd69e926a`

Full legacy data verification: 4,058 passcodes resolved; 3,827 script-marked cards have matching files; 231 no-script entries are Normal Monsters. File availability does not mean every effect has been executed/tested.

## Next execution order — owner's requested sequence
1. Complete Pally graphical QA on exact #104 head and merge the Deck Editor/presentation only after that gate passes.
2. Obtain Pally's final independent code review of #106 at `348cdd4`; then load the seat-surface GDExtension from the **main game project** via #79 and prove that path on exact head.
3. Connect Duel Field to sanitized live seat state and legal actions through the reviewed controller. A preview dictionary is not a live engine connection.
4. **Only after #104 is merged and the field is engine-connected, implement offline opponent AI** for fixed seat 1. Seat 0 remains human; coin toss selects first player only.
5. **Only after AI works, copy selected legacy card records/deck definitions** from the old project into the new project. Validate passcodes/aliases/scripts; keep old repo read-only.
6. Complete Crash Town NPC/quest → real duel → win/loss → return → save/reload/recovery.
7. Separately prove Windows x86_64 GDExtension build/load/real-duel runtime; Windows demo EXE/PCK export alone is insufficient.

## Evidence rules
Always distinguish exact-head code review, automated CI, native C harness, GDExtension load, graphical QA, and end-to-end gameplay. A request is not a completion. Never claim transactional response acceptance because pinned `OCG_DuelSetResponse` returns void.
