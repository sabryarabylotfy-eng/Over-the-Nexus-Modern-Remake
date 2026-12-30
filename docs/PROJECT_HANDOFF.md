# Project Handoff — Over-the-Nexus Modern Remake
Last updated: 2026-12-29 (verified update, 23:50 Cairo)
Verified main includes PR #105 merge `3e2aee1ca660f0718da9cc92dfefefa696a66bbf`

> Read this current snapshot first. Older notes below are historical and must not override the verified status here.

> **Current verified checkpoint — 2026-12-30 (Cairo). This block supersedes stale PR/head statuses in older notes below.**
>
> - Current `main`: `c7691cb34a4d2fe68bd7c8401936d57bb0e60543`. PR #104 Deck Editor + Duel Field presentation and PR #105 workflow/docs are merged. The Duel Field is still preview-only: its 30-zone board accepts generic `set_state(Dictionary)` and does not yet consume live OCG state or issue host-bound actions.
> - **PR #109** native seat privacy/response hardening: head `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`, Draft, exact-head CI **7/7 PASS**. Native Bridge confirms the 53-store bounds audit has 0 unresolved stores, audience/seat/host/shuffle suites pass, and real seat-host duels on seeds 11/22/33 win with zero opponent draw identities exposed to seat 0. GDExtension and Godot/Windows export checks pass. Pally's earlier full source review on `fd3b53b` was PASS/no blocker; the counted-shape audit extension/golden update on `afdaeae` awaits Pally confirmation. Claude's full independent B1/B2/B3 review remains outstanding.
> - **PR #106** seat-aware DuelController: head `9f5b3cafff3cdea4416fbca22a7066a267ee352f`, Draft, exact-head CI **6/6 PASS**. D6 is fixed for optional SELECT_CARD `min=0,max=1`: empty submit is 8 bytes, one-card submit 12 bytes, both covered by regression tests. Real GDExtension smoke passed; it reports 196 prompts, 90 seat-0 answers, 106 seat-1 answers, and stops safely at the first unsupported prompt. Pally's exact-head D6 re-review and Claude's controller review remain pending. D1 full-range/cancel still requires #109 acceptance, rebase, and real native proof.
> - **PR #112** main-project GDExtension path: head `522a4010edc2cfc956bd05c9b9599b6349de467e`, Draft, based directly on current main. Exact-head CI **6/6 PASS**. The main project loaded `res://addons/ocgduel`, opened the real OCG core and two-seat host, seat 0 answered its first offered idle action at `prompt_id=1`, and seat 1's independent `prompt_id=1` was recognized as a new `(seat,prompt_id)` pair; refusals stayed zero and the required main-project success marker printed. This proves first host-bound prompt progression, not a full match or live Field UI. Windows EXE+external PCK export passes; Windows OCG DLL runtime remains unproven. Pally and Claude exact-head integration reviews remain outstanding.
> - **PR #79 is superseded/unsafe**: its stale branch reintroduces raw `process/respond/query_location(viewer,...)` GDScript bindings and must not be merged. Use #112 as the current safe-seat integration path.
> - No AI, legacy data copy, or live Duel Field wiring yet. Do not start AI until reviewed native/controller code is accepted and the Field demonstrably consumes sanitized live OCG state. The old repository remains read-only.



## 1. Mandatory boundaries
- Work only in https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake (PUBLIC by owner decision 2026-12-28).
- Never modify the old `over-the-nexus-remake` repository.
- Keep the runtime offline and PC-first; target Godot 4.8.
- Do not commit ripped game/card art, game textures/audio/video, CDB binaries, Lua payloads, QA screenshots/recordings, credentials, personal data, or local machine paths.
- QA screenshots/recordings are PR/Team Room attachments only, never repo files or release/CI artifacts.

## 2. Vision and seat invariant
Personal single-player fan remake; original story/world stays central, compatible expanded/optional content is classified. Modern third-person exploration + NPC/quest systems lead into real OCG-backed card-first duels. Monsters stay represented by cards, not 3D models; Ace summons may have original 2D/card-led sequences.
- Seat 0 always belongs to the human player.
- Seat 1 always belongs to AI/opponent.
- Coin toss selects only who starts; it never changes seat ownership.

## 3. Current verified state (2026-12-29)
### Merged
- **PR #100** → `adefc943b6b8be309059ba56f86282efa09f0ca5`; **Issue #83 closed**. The exact PR head `179e367cdfb0a3eceb41623a93f386dc869803bf` passed 6/6 CI and Pally independent PASS. Native host-bound and Godot 4.8 GDExtension seat-surface real duels passed seeds 11/22/33; seat 0 received zero opponent draw identities; replay was refused; production raw process/respond/query_location(viewer,...) GDScript bindings were absent. Four post-merge main workflows passed.
- **PR #103** → `a5c4baa1870cf67d2f3a8d9c681c8a91a9da6246`; turn counter fixed in the presentation prototype. Pally exact-head graphical PASS at 1280×720 and 640×360 (25/25 checks each); Turns 1–5 correct; next-turn demo summon availability resets. This is not duel rules.

### Open
- **PR #104** Draft: `claude/duel-field-deck-editor` @ `5d1086530ad86784af8aa32c3d0ec9d1f2039bfc`. Exact-head 4/4 CI green, including short-saved-deck fallback and live copy-counter regressions, Deck Editor/field tests, and Windows demo export. Pally verified code/headless behavior on this SHA but explicitly did not rerun graphical QA; the earlier 62 PASS / 1 FAIL report was on older `d63552e`. Exact-head graphical QA remains a merge gate. Field is preview-only; editor does not implement banlist/effect text.
- **PR #73** old controller donor is not safe to merge: it still calls raw `process()/respond()`. Its safe-seat port is PR #106 (Draft, current head `9dcb6f07d2f1db5104646c312f7cc1ab6f1e7223`). Previous head `3306c7a` passed Godot controller/UI suites and Windows demo export; current head expands GDExtension workflow triggers to cover session/stream/decoder dependencies. Exact-head CI restarted; native controller smoke and Pally review remain pending. This controller PR does not connect the field and is not AI.
- **PR #79** Draft for main-project extension loading at `fbeb55cdd3c2bdbc4805bb489acf54456932dd31`; it is behind/diverged from current main. Instinct was asked to port it onto merged #100's seat surface; no newer main-project runtime proof is confirmed. The nested test harness proof is not main-project/exported-game proof.
- **PR #91** Draft mission flow scaffold uses a fake driver; real driver, NPC/scene wiring, and end-to-end mission remain pending.
- **PR #98** Draft Crash Town art-direction pass at `4928d853c0f72b26d67fa864f0e016bf6b0f9b2e`; street/garage views rendered, but W movement was not verified and overview/wide views timed out. Road-line intersections and distant grey blocks still need correction.
- **PR #102** reference-text vendoring only; skills/router do not execute or change game behavior.
- **PR #107** Draft anime-style player model at `f5b6a119b56f2ba6fcedb8d18df24bc5ec6e503d`; 4/4 CI green. Review its visual fit with the approved art direction and the separate #98 player-scene changes before merge.
- **PR #105** documentation/agent-brief refresh merged as `3e2aee1ca660f0718da9cc92dfefefa696a66bbf`.

## 4. OCG architecture/status
Pinned:
- ocgcore `e09e644dc833a73aec384355e7d2bc9187c4d329`
- CardScripts `247f3ba97eb1e163a64d8cb7c45262254b7db6a2`
- BabelCDB `9dca79decba18fb0cdd1fa036867945b6a5c915e`
- godot-cpp `27d9dd23c83871e0619fca5dc2cddfbfd69e926a`

The native/GDExtension Linux x86_64 proof is real and tested; it is not the production Crash Town duel. Main production GDScript uses `OCGDuelSession.poll_seat()/answer()` backed by native `seat_view/seat_answer`. Current session decoder directly supports prompt types 10 and 11; sanitized events for other families are opaque until controller handlers are ported with source-derived validation. Do not reintroduce raw API methods. Prompt owner, prompt_id, retries, and response shape must remain bound to the seat API. The core response function is void; do not claim engine transactional acceptance.

Windows demo EXE/PCK export has passed, but Windows x86_64 native GDExtension build/load and real-duel runtime have not been proven in the exported game.

## 5. Phase-one finish line
Phase 1 remains in progress until all of these happen in the actual game:
1. Player interacts with Crash Town NPC and accepts the quest.
2. Mission flow creates a real OCG duel through the safe seat API.
3. Player-facing controller/UI presents real legal prompts and validated responses.
4. Duel resolves an actual win or loss.
5. Player returns to Crash Town with correct quest/progression result.
6. Save/reload and pending-duel recovery preserve the correct outcome.

A C harness, native proof, a headless UI prototype, or Windows demo export alone is not completion.

## 6. Next actions — requested order
1. Pally: complete exact-head graphical QA for #104 (`5d1086530ad86784af8aa32c3d0ec9d1f2039bfc`) including short-deck fallback and live copy counter; merge only after PASS.
2. Pally: finish independent code review for #106 at `348cdd4680297debda54eae921b1ba51f6f82632`; all five CI workflows and bounded real GDExtension controller smoke are green, but this is not full duel/field proof.
3. Port/rebase #79 onto current main and prove main-project GDExtension load/real duel through the production seat surface.
4. Connect Duel Field to sanitized live OCG state/prompts through the reviewed controller; until then, it is preview-only.
5. **Only after Deck Editor merge and live field connection, implement offline opponent AI** for fixed seat 1; human stays seat 0.
6. **Only after AI works, copy selected card records/deck definitions from the old project** into the new project. Copy-only; never edit old repo; keep CDB binaries, Lua payloads, ripped art and protected assets out of public history.
7. Complete NPC/quest → real duel → win/loss → return → save/reload/recovery.
8. Prove Windows x86_64 GDExtension runtime independently.
