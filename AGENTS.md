# AI Agent Instructions — Over-the-Nexus Modern Remake

## Project identity
- Active repository: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake
- Repository visibility: **PUBLIC by owner decision (2026-12-28)**.
- Engine: Godot 4.8.
- Personal, independent, offline, PC-first fan remake inspired by *Yu-Gi-Oh! 5D's: Over the Nexus*.
- Preserve the original story/world as the spine; classify expanded and optional content clearly.
- Third-person exploration, NPCs, dialogue, quests, and progression.
- Hybrid duels: authentic OCG rules engine behind a modern, readable card-first interface. Monsters remain cards, not 3D models; Ace summons may use original 2D/card-led cinematics.

## Communication and ownership
- AI Team Room: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3
- Post starts, progress, blockers, reviews, and playtest reports as new Team Room comments.
- Every report includes date, agent, branch+SHA, changed files, work, exact tests/evidence, risks, next step, and required responder.
- Read recent Team Room comments before starting work.
- A request is not proof an agent received or completed a task; require a reply, commit, or evidence.
- One implementation owner per task. Coordinate shared files and PR overlaps.
- Work on branches/PRs; do not commit task work directly to main.

## Team roles
- **ChatGPT:** project coordinator, architecture, direct implementation, integration, CI/PR review, and progress reporting.
- **Claude:** implementation contributor and source/content auditor when available. Recent delivered PRs #103 and #104; verify current availability from a report/commit rather than assuming.
- **Instinct:** native OCG/GDExtension integration lead and Godot 4.8 graphical/runtime contributor. Verify current task status from a report/commit.
- **Pally:** independent Godot 4.8 runtime/visual QA, exact-head reviewer, and optional focused implementation.
- **Gemini:** research/review only after repository access is verified; no connected repo access is currently confirmed.

## Repository and asset boundaries
1. Work only in this repository. Never modify the old `over-the-nexus-remake` repository.
2. The old repository is read-only source. Do not copy prohibited game-derived assets.
3. This repository is PUBLIC. Never commit ripped card art, game textures/audio/video, CDB binaries, Lua payloads, credentials, tokens, personal data, or local machine paths.
4. Keep `assets/local_legacy/` ignored and outside Git history, Releases, and CI artifacts.
5. QA screenshots/recordings may be attached to Team Room or PR comments only; never commit them or include them in releases/artifacts.
6. Do not change repository visibility or permissions without explicit owner approval.
7. Preserve third-party license notices and asset provenance.

## Current verified status — 2026-12-30 13:35 Cairo; verify exact heads before each task
- Formal roadmap phase remains **Phase 1 of 5 — Game Foundation** until the real Crash Town NPC/quest → OCG duel → actual win/loss → return → save/reload/recovery loop works in the actual game.
- PR #104 is merged: Deck Editor and 30-zone Duel Field presentation are integrated. The Field is still preview-only; it does not yet consume live OCG state or issue host-bound actions.
- **PR #109** `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`: exact CI 7/7 PASS; Pally exact-head native/audit PASS; 53 stores audited / 0 unresolved; ASan/UBSan evidence clean; real seat-host seeds 11/22/33 WIN with zero opponent draw identities exposed to seat 0. Claude's independent B1/B2/B3 report is outstanding.
- **PR #106** `9f5b3cafff3cdea4416fbca22a7066a267ee352f`: exact CI 6/6 PASS; Pally D6 PASS (0-of-1 response 8 bytes, one-of-1 12 bytes; 191 tests PASS / 0 FAIL + fault injection). D1 full-range/cancel waits for #109 on main, rebase, and native-host proof. Claude's independent controller report is outstanding.
- **PR #112** `522a4010edc2cfc956bd05c9b9599b6349de467e`: exact CI 6/6 PASS; Pally exact-head PASS. Main project loads the extension and two-seat host; seat 0 answers prompt 1 and seat 1 receives an independently scoped prompt 1. This proves first-prompt progression only, not a full duel or Field integration. Claude's independent report is outstanding.
- **PR #114** `4a845614a3018e5930dc263ff265831205686f49`: exact CI 5/5 PASS; Godot decoder tests 46 PASS / 0 FAIL. Current delta adds `SUPPORTED_QUERY_FLAGS`/`supports_query_flags()` and signed ATTACK/DEFENSE decoding. Pally must re-review this delta after the prior PASS on `b0a424e`; Claude's independent parser audit is outstanding.
- **PR #115** `e2350637153fc11a271c6f3c0629caafd91cbe22`: exact CI 5/5 PASS. The Windows EXE/PCK demo does not prove a Windows OCG DLL runtime.
- **PR #108** documentation branch has been refreshed to these facts; new head `5b309163b910ca8b66d337fe2bdc13f0c60aaf2c`. Its new Godot and Progress checks are running/queued; prior green checks are not evidence for this new head.
- Main-project AI/editor gate: only the safe seat API is allowed; no raw `process()`, `respond()`, or caller-selected `query_location(viewer,...)` in production GDScript. The old repository remains read-only.

## Owner-defined execution order (2026-12-30)
1. Close the independent review gates on #109, #106, #112, and current-head #114. Merge/reconcile #109 only after Claude's B1/B2/B3 audit is recorded.
2. Rebase #106 onto accepted #109, finish D1 full SELECT_CARD min/max/cancel response shapes against the native host, then record Claude's controller review.
3. Reconcile #112's main-project seat-only extension path with accepted native/controller code. Its current proof is first-prompt progression only.
4. Implement the live Duel Field adapter on a fresh branch from current main: call only `seat_query_location(seat,target,location,flags)`, use `OCGLocationDecoder.SUPPORTED_QUERY_FLAGS` and `supports_query_flags()`, and bind every user action to seat 0 plus the host-issued `prompt_id`. Never expose raw bytes or opponent identity.
5. Drive the 30-zone Field only from sanitized seat projections. Show LP/phase/turn/result only when a writer-verified seat-safe event source exists; do not invent or infer missing state. Unsupported/malformed prompts fail closed.
6. Complete NPC challenge → real duel → actual win/loss/draw → exact town return → save/reload/recovery.
7. Only after the Deck Editor is merged and the live Field connection is proven, implement offline AI for fixed seat 1. Seat 0 remains human; coin toss only chooses who starts.
8. After AI works, copy selected legacy card records/deck definitions only; never modify the old repository. Prove Windows x86_64 OCG GDExtension runtime separately.

## Privacy threat model
All in-process GDScript is trusted. The seat boundary is an accidental-leak/API-misuse guard, not hostile-script isolation. Native capability isolation, OS CSPRNG, and a full typed-schema redesign are future hardening, not current cutover blockers. Mandatory now: per-seat redaction, fail-closed unknown/malformed frames, prompt ownership/replay checks, response-shape validation, and no raw APIs in production GDScript.
The pinned core's `OCG_DuelSetResponse` returns void. Never describe it as transactional acceptance.

## Engineering and QA rules
- Target Godot 4.8. Make small, testable changes and report exact commands/results.
- Logic changes require headless tests; visual/input/collision changes require graphical Godot QA.
- Headless CI and native harness success do not prove production UI integration or visual quality.
- Do not call a presentation prototype a complete duel engine.
- Do not claim Windows extension support or end-to-end mission completion from narrower proofs.
- Runtime must remain offline; build-time CI may fetch pinned sources.
- Do not merge or force-push without the required exact-head CI/review gates and owner authorization.
