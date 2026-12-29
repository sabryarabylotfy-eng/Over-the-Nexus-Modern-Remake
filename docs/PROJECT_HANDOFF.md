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
- **PR #104** Draft: `claude/duel-field-deck-editor` @ `934573b719cede1fdec439ac325f15d408b94843`. Exact-head 4/4 CI green, includes deck editor smoke, field smoke, Windows demo export. Pally's graphical exact-head review is pending. Field is preview-only; editor does not implement banlist/effect text.
- **PR #73** old controller donor is not safe to merge: it still calls raw `process()/respond()`. Port verified prompt support to seat-scoped API.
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

## 6. Next actions
1. Pally: graphical QA #104 exact SHA, focus on mouse flow, 30-zone layout at 1280×720 and smaller resolution, pause transitions, save/load behavior; attach evidence to PR only.
2. Instinct: create a new branch from latest main and port the #73 controller donor to `poll_seat()/answer()`, fixed seat 0/1, prompt owner and prompt_id, stale/replay/retry handling, poll gating, UI-safe projections, fail-closed unsupported prompts. Do not use raw API.
3. Integrate/load extension in main project (PR #79 workstream); prove exact runtime path.
4. Replace fake driver in #91 with real controller, wire NPC/quest scene flow, prove win/loss/return/save/reload.
5. Windows x86_64 native GDExtension runtime, then offline opponent AI.
