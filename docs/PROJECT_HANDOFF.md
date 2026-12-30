# Project Handoff — Over-the-Nexus Modern Remake
Last updated: 2026-12-29 (verified update, 23:50 Cairo)
Verified main includes PR #105 merge `3e2aee1ca660f0718da9cc92dfefefa696a66bbf`

> Read this current snapshot first. Older notes below are historical and must not override the verified status here.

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
- **PR #109 — native seat privacy/response hardening**: Draft, head `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`, exact CI 7/7 PASS. Native Bridge confirms 53 stores audited / 0 unresolved, all audience/seat/host/shuffle suites, and real seat-host duels (seeds 11/22/33) with zero opponent draw identities exposed to seat 0. Pally's full C source PASS on `fd3b53b` transfers to the unchanged C/H tree; Pally re-ran the parser/golden extension exactly and the final GDExtension check is green. Claude's full independent B1/B2/B3 review remains outstanding. Branch is one commit behind current main; rebase only after reviews.
- **PR #106 — safe-seat DuelController**: Draft, head `9f5b3cafff3cdea4416fbca22a7066a267ee352f`, exact CI 6/6 PASS including the real GDExtension controller smoke. Pally D6 PASS: `min=0,max=1` emits 8 bytes for zero cards and 12 for one; local tests 191 PASS / 0 FAIL and fault injection proves regression catches revert. D1 full-range/cancel must be validated after #109 acceptance/rebase. Claude's independent controller review remains outstanding.
- **PR #112 — main-project seat-only GDExtension path**: Draft, head `522a4010edc2cfc956bd05c9b9599b6349de467e`, exact CI 6/6 PASS. Main project loaded `res://addons/ocgduel`, opened real OCG + host, seat 0 answered prompt 1, then seat 1's independent prompt 1 was recognized as a new `(seat,prompt_id)`; refusal counters zero and required result marker printed. Pally exact-head PASS. This is first-prompt progression only, not a full duel or live Field integration; Claude's independent review remains outstanding. Windows OCG DLL runtime unproven.
- **PR #79** is superseded and unsafe; its stale branch reintroduced raw `process/respond/query_location(viewer,...)` bindings. Do not merge.
- **PR #91** Draft mission flow scaffold still uses a fake driver; real production NPC/scene wiring, outcome and save/recovery remain undone.
- **PR #98** Draft Crash Town art pass at `4928d853c0f72b26d67fa864f0e016bf6b0f9b2e`; street/garage views exist, but movement proof and remaining road/block corrections are still outstanding.
- **PR #107** Draft anime-style player model at `f5b6a119b56f2ba6fcedb8d18df24bc5ec6e503d`; CI green, visual/style review still required. Keep distinct from #98.
- **PR #108** Draft docs/handoff refresh; current branch updates phase gates, retry/prompt identity rules, and exact status. No docs-branch CI result claimed until its current checks complete.
- **Windows native extension**: Windows demo EXE/PCK export passes. Windows x86_64 OCG DLL build/load and real duel runtime have not been proven.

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

## 6. Next actions — verified sequence
1. Close exact-head independent review for #109 `afdaeae` (Pally source/audit confirmation; Claude full B1/B2/B3), then rebase it onto current main and merge only after rerun CI.
2. Rebase #106 `9f5b3c` onto the accepted native base; validate D1 full-range/cancel against the real host and close Claude's independent controller review. D6 is already Pally PASS and exact CI is green.
3. Reconcile #112 `522a401` with the accepted native/controller heads. Main-project extension load and first host-bound prompt progression are proven; Pally exact-head PASS is recorded; Claude review remains required.
4. Build the live Duel Field adapter: sanitized seat-scoped query/state projection, public zones/card counts/LP/phase/result, seat-0 legal options bound to `(seat,prompt_id)`, retry handling, fail-closed unsupported state, privacy/stale/wrong-seat tests and graphical QA. No raw stream/query buffers in UI.
5. Wire NPC/quest start to the accepted live duel and actual OCG outcome, then return to town and test save/reload/recovery. PR #91 remains fake-driver scaffold until replaced and tested.
6. **Only after the live Field + reviewed native/controller path is accepted, implement offline opponent AI** for fixed seat 1; human remains seat 0.
7. **Only after AI works, copy selected card records/deck definitions from the old project** into the new project. Copy-only; never edit old repo; keep CDB binaries, Lua payloads, ripped art and protected assets out of public history.
8. Prove Windows x86_64 OCG GDExtension DLL build/load and real-duel runtime independently. Windows demo EXE/PCK export alone is insufficient.
