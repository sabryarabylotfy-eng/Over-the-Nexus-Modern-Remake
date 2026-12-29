# Project Handoff — Over-the-Nexus Modern Remake
Last updated: 2026-12-29
Verified main: `a5c4baa1870cf67d2f3a8d9c681c8a91a9da6246`

> Read this current snapshot first. Older notes below are historical and must not override the verified status here.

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
- **PR #104** Draft: `claude/duel-field-deck-editor` @ `5d1086530ad86784af8aa32c3d0ec9d1f2039bfc`. Exact-head 4/4 CI green, including short-saved-deck fallback and live copy-counter regressions, Deck Editor/field tests, and Windows demo export. Pally's graphical re-review is pending on this exact SHA. Field is preview-only; editor does not implement banlist/effect text.
- **PR #73** old controller donor is not safe to merge: it still calls raw `process()/respond()`. Its safe-seat port is PR #106 (Draft, current head `9dcb6f07d2f1db5104646c312f7cc1ab6f1e7223`). Previous head `3306c7a` passed Godot controller/UI suites and Windows demo export; current head expands GDExtension workflow triggers to cover session/stream/decoder dependencies. Exact-head CI restarted; native controller smoke and Pally review remain pending. This controller PR does not connect the field and is not AI.
- **PR #79** Draft for main-project extension loading; the nested test harness proof is not main-project/exported-game proof.
- **PR #91** Draft mission flow scaffold uses a fake driver; real driver, NPC/scene wiring, and end-to-end mission remain pending.
- **PR #98** Draft Crash Town art-direction pass; movement and graphic QA remain separate gates.
- **PR #102** reference-text vendoring only; skills/router do not execute or change game behavior.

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
1. Pally: re-run PR #104 graphical QA on exact head `5d1086530ad86784af8aa32c3d0ec9d1f2039bfc`, including the five-card preview fallback and live copy counter. Merge Deck Editor/field presentation only after exact-head CI and QA pass.
2. Finish the safe DuelController port and connect the Duel Field to real OCG seat state/legal choices through the main-project GDExtension. Until then, the field is preview-only.
3. **Only after Deck Editor is merged and the field is engine-connected, implement the offline opponent AI** for fixed seat 1; human stays seat 0.
4. **Only after the AI works, copy selected card records/deck definitions from the old project** into the new project. Use copy-only operations; never modify the old repository. Keep CDB binaries, Lua payloads, ripped artwork and protected game assets out of the public repo.
5. Complete NPC/quest → real duel → win/loss → return → save/reload/recovery.
6. Prove Windows x86_64 GDExtension runtime independently.
