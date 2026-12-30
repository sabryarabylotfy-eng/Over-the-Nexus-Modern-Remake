# Project Handoff — Over-the-Nexus Modern Remake

## Latest independent review override — 2026-12-30
This block supersedes earlier assignments and review statuses in this document.
- #109 Claude PASS at `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`, with medium live-integration follow-ups: preserve distinct hidden SELECT_CARD candidate-to-position mapping; owner Deck identity policy for prompt 23/26 (SORT_CARD remains hidden); fix type-19 owner-code redaction. Pally confirms these are not all native-layer merge blockers, but must close before live Field wiring. Owner decision on 23/26 remains pending.
- #106 Claude conditional PASS at `9f5b3cafff3cdea4416fbca22a7066a267ee352f`; D1 full-range/cancel not proven end-to-end; prompt families 20–26, 132, 140–143 unsupported. Do not call this full-duel ready.
- #112 Claude and Pally re-review FAIL at `522a4010edc2cfc956bd05c9b9599b6349de467e`: its first-prompt smoke did not replace the deleted full-duel proof. PR #117 restores the full-duel path; see its current exact-head test status below. This does not by itself resolve the duplicate controller ownership issue.
- **#114** decoder latest head `9a8f965dcb15a334d7d6426aa72f42d4d8cec798`, Draft, exact CI **4/4 PASS**. Added pre-query `supports_query_request` to deny `QUERY_CODE` for any Deck request (owner or opponent) and added strict position-bit validation while preserving unset non-field positions. Decoder now receives location context so overlay sequence is not interpreted as battle position. Pally exact-head review of `9a8f965` remains pending; do not mark independently reviewed.
- #110 is superseded by Instinct's owner-approved direction on `instinct/tagforce-slab`; do not merge or spend further QA on #110's conflicting Field geometry. Previous #110 graphical-QA assignment is obsolete. No PR closure was performed here.
- **PR #117 — full-duel proof + facedown MZONE coverage follow-up**: current head `8fe9dd3d08a48bc2b1a29d112b45aa39ce4a1e84`, Draft. The prior exact head `5179729` passed GDExtension + lint + Team Room + Progress 4/4 and full-duel seeds 11/22/33, but populated MZONE was proven without a facedown card. The `259127c` telemetry confirmed `opponent_mzone_hidden_card_seen=false` for all three seeds. Current test driver prefers a legal seat-1 MSET action when available; the final test now requires a true facedown, non-public opponent MZONE record (position bits 0x02/0x08, public=false, code absent), and hidden records may contain only POSITION, IS_PUBLIC and END. It exits 10 if MZONE stays empty and 11 if no facedown hidden card is exercised. Exact-head CI run `52763675180` passed 4/4. Full-duel seeds 11/22/33 each exited 0 and confirmed a facedown, non-public opponent MZONE record with no CODE; own draws retained codes, opponent draws had zero codes, replay was refused, and each duel produced a winner. Pally review of exact head `8fe9dd3` remains pending. #106 remains sole owner of `scripts/duel_controller.gd`; #112/#117 remain stacked and must be reconciled before merge. Windows OCG DLL runtime remains unproven.
- AI remains gated. The live Field adapter and NPC → actual OCG result → return/save/reload/recovery loop are still incomplete. Seat 0 = human; seat 1 = opponent; coin toss only chooses first player.

Last updated: 2026-12-30 (PR #108 exact CI 4/4 PASS; PR #117 follow-up head and CI status refreshed)
Verified main includes PR #104 merge; current main `c7691cb34a4d2fe68bd7c8401936d57bb0e60543`

> Read this current snapshot first. Older notes below are historical and must not override the verified status here.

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
- **PR #106 — safe-seat DuelController**: Draft, head `9f5b3cafff3cdea4416fbca22a7066a267ee352f`, exact CI 6/6 PASS including the real GDExtension controller smoke. Pally D6 PASS: `min=0,max=1` emits 8 bytes for zero cards and 12 for one; local tests 191 PASS / 0 FAIL and fault injection proves regression catches revert. D1 full-range/cancel must be validated after #109 acceptance/rebase. Claude reported conditional PASS.
- **PR #112 — main-project seat-only GDExtension path**: Draft, head `522a4010edc2cfc956bd05c9b9599b6349de467e`, exact CI 6/6 PASS. Main project loaded `res://addons/ocgduel`, opened real OCG + host, seat 0 answered prompt 1, then seat 1's independent prompt 1 was recognized as a new `(seat,prompt_id)`; refusal counters zero and required result marker printed. Pally exact-head PASS. This is first-prompt progression only, not a full duel or live Field integration; Claude's independent review remains outstanding. Windows OCG DLL runtime unproven.
- **PR #79** is superseded and unsafe; its stale branch reintroduced raw `process/respond/query_location(viewer,...)` bindings. Do not merge.
- **PR #91** Draft mission flow scaffold still uses a fake driver; real production NPC/scene wiring, outcome and save/recovery remain undone.
- **PR #98** Draft Crash Town art pass at `4928d853c0f72b26d67fa864f0e016bf6b0f9b2e`; street/garage views exist, but movement proof and remaining road/block corrections are still outstanding.
- **PR #107** Draft anime-style player model at `f5b6a119b56f2ba6fcedb8d18df24bc5ec6e503d`; CI green, visual/style review still required. Keep distinct from #98.
- **PR #108** Draft docs/handoff refresh; current branch updates phase gates, retry/prompt identity rules, and exact status. No docs-branch CI result claimed until its current checks complete.
- **Windows native extension**: Windows demo artifact is one EXE with embedded PCK resources. Windows x86_64 OCG DLL build/load and real duel runtime have not been proven.

## 4. OCG architecture/status
Pinned:
- ocgcore `e09e644dc833a73aec384355e7d2bc9187c4d329`
- CardScripts `247f3ba97eb1e163a64d8cb7c45262254b7db6a2`
- BabelCDB `9dca79decba18fb0cdd1fa036867945b6a5c915e`
- godot-cpp `27d9dd23c83871e0619fca5dc2cddfbfd69e926a`

The native/GDExtension Linux x86_64 proof is real and tested; it is not the production Crash Town duel. Main production GDScript uses `OCGDuelSession.poll_seat()/answer()` backed by native `seat_view/seat_answer`. Current session decoder directly supports prompt types 10 and 11; sanitized events for other families are opaque until controller handlers are ported with source-derived validation. Do not reintroduce raw API methods. Prompt owner, prompt_id, retries, and response shape must remain bound to the seat API. The core response function is void; do not claim engine transactional acceptance.

Windows demo artifact is one EXE with embedded PCK resources, but Windows x86_64 native GDExtension build/load and real-duel runtime have not been proven in the exported game.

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
8. Prove Windows x86_64 OCG GDExtension DLL build/load and real-duel runtime independently. The embedded-resource Windows demo EXE alone is insufficient.
