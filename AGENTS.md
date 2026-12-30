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

**Current verified checkpoint — 2026-12-30.** This block supersedes older PR/head and review statuses below.
>
- Current `main`: `c7691cb34a4d2fe68bd7c8401936d57bb0e60543`. PR #104 Deck Editor + 30-zone Duel Field presentation is merged; the Field remains preview-only and has no live OCG state/action adapter.
- **PR #109** native seat privacy/response hardening: `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`, Draft, exact check-runs **7/7 PASS**. Pally exact-head native/audit review PASS; 53 audited stores / 0 unresolved; native seat-host duels seeds 11/22/33 WIN with zero opponent draw identities in seat 0. Exact-source ASan/UBSan suites also PASS. Claude's independent B1/B2/B3 report remains outstanding.
- **PR #106** seat-aware DuelController: `9f5b3cafff3cdea4416fbca22a7066a267ee352f`, Draft, exact check-runs **6/6 PASS**. Pally D6 PASS: `min=0,max=1` encodes zero choices in 8 bytes and one in 12; 191 controller tests PASS / 0 FAIL with fault-injection regression. D1 full-range/cancel remains gated on #109 landing on main, rebase, and native-host proof. Claude's independent controller report remains outstanding.
- **PR #112** main-project seat-only GDExtension path: `522a4010edc2cfc956bd05c9b9599b6349de467e`, Draft, exact check-runs **6/6 PASS** and Pally exact-head PASS. Main project loads the extension and opens a two-seat host; seat 0 answers prompt 1, then seat 1's independent prompt 1 is recognized as a new `(seat,prompt_id)` pair. This is first-prompt progression only, not a full duel or Field integration. Claude's independent report remains outstanding; Windows OCG DLL runtime is unproven.
- **PR #114** strict seat-scoped location decoder: `4a845614a3018e5930dc263ff265831205686f49`, Draft, exact check-runs **5/5 PASS**; Godot decoder smoke **46 PASS / 0 FAIL**. Pally exact-head PASS confirms the strict flag mask, signed ATK/DEF, 336/336 real-core decodes across the three accepted masks, rejection of the broad mask, and zero leaks across 1,304 hidden opponent cards. Five mutation attempts detected the targeted regressions (the missing-public-field mutant raised an error that CI rejects). Only a low style note remains: one defense flag in a fixture is literal. Claude's independent parser audit remains outstanding. This PR is decoder-only, not live Field wiring.
- **PR #115** local OCG-data guard and Windows export documentation: corrected head `786f7b00bfe44e24d239daec0030c03d01294596`, Draft, exact check-runs **5/5 PASS**. Pally's previous FAIL applied to `e235063` and was not waived; README/Playtest Guide and symlink ignore fixes are now on this head. Fresh Pally re-review is pending. Current Windows artifact is one EXE with embedded resources; Windows OCG DLL runtime remains unproven.
- **PR #116** Field LP unknown-state guard: `586c02e7633e60fed933d3c4f923b44612cbd6d3`, Draft, exact check-runs **5/5 PASS**. Missing, malformed and negative LP display as unknown; explicit zero remains `0 LP`. This does not add a verified LP source or live adapter. Independent review is pending.
- **PR #108** documentation/agent handoff branch: last verified head `c9190f5deb96160e5c5aed0c12dbf1ca6f51205b`, exact checks **5/5 PASS**. This checkpoint refresh will move the branch again; do not carry the old green checks to the next SHA. Keep Draft/unmerged.
- **PR #79 is superseded/unsafe** because its stale branch reintroduces raw GDScript `process/respond/query_location(viewer,...)` APIs. Use #112's seat-only path.
- Phase 1 is not complete: live sanitized Field projection/actions and the NPC → real duel → actual win/loss/draw → exact town return → save/reload/recovery loop remain. Keep AI gated until the live Field and mission result path are proven. Seat 0 remains the human and seat 1 the opponent; coin toss only selects who starts. The old repository stays read-only.

## Owner-defined execution order (2026-12-30)
1. Close Claude's independent exact-head reviews for #109 (native B1/B2/B3), #106 (controller including the D1 limitation), #112 (main-project seat-only extension), and #114 (current strict decoder). Pally has completed #109/#106/#112 reviews and the current-head #114 PASS.
2. Merge/reconcile #109 only after its independent review gate closes. Rebase #106 onto accepted #109; finish D1 full SELECT_CARD min/max/cancel against the native host and re-prove exact head.
3. Reconcile #112's main-project extension/host path with the accepted native/controller stack.
4. Implement the live Duel Field adapter on a fresh branch from then-current main: call only `seat_query_location(seat,target,location,flags)`, use `OCGLocationDecoder.SUPPORTED_QUERY_FLAGS` and `supports_query_flags()`, bind viewer to the exact querying seat, and bind every action to seat 0 plus the host-issued `prompt_id`.
5. Drive the 30-zone Field only from sanitized seat projections. Show LP/phase/turn/result only if a writer-verified seat-safe source exists; never infer missing state from location queries. Unsupported/malformed prompts fail closed.
6. Complete the real NPC challenge → duel → actual win/loss/draw → exact town return → save/reload/recovery loop.
7. Only after Deck Editor is merged and the live Field connection is proven, implement offline AI for fixed seat 1. Seat 0 remains human; coin toss only decides who starts.
8. Only after AI works, copy selected legacy card records/deck definitions; never modify the old repository. Prove Windows x86_64 OCG GDExtension runtime separately.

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
