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

## Current verified status — 2026-12-29; recheck live PR/CI
- Formal roadmap phase remains **Phase 1 of 5 — Game Foundation** until a real Crash Town NPC/quest → OCG duel → win/loss → return → save/reload loop works in the actual game.
- PR #100 was merged as `adefc943b6b8be309059ba56f86282efa09f0ca5`; Issue #83 is closed. Exact-head CI and Pally independent PASS were recorded, and four post-merge main workflows passed.
- The production GDExtension surface now provides native seat methods (`seat_open`, `seat_view`, `seat_answer`, `seat_query_location`, plus status methods). Raw production GDScript `process()`, `respond()`, and caller-selected `query_location(viewer,...)` are not exposed.
- The GDScript session uses `poll_seat()` / `answer()`. It decodes verified idle/battle prompt types 10/11; additional sanitized seat-view events are still opaque to the session.
- PR #103 was merged as `a5c4baa1870cf67d2f3a8d9c681c8a91a9da6246`. It fixes the presentation prototype turn counter only; it does not add duel rules.
- PR #104 is open/Draft at `5d1086530ad86784af8aa32c3d0ec9d1f2039bfc`. Exact-head CI is 4/4 green (Godot validation incl. Deck Editor and Duel Field regression tests + Windows demo export, Workflow lint, Progress table, Team Room page). Pally graphical re-review on this exact SHA is pending. Pally's prior `d63552e` report was 62 PASS / 1 FAIL; the short-deck preview and live copy-count defects have been fixed and retested. The field is still preview-only; no banlist/effect text.
- PR #73 is an older controller donor that still calls raw `process()/respond()`; it must not be merged or integrated as-is.
- PR #106 is the coordinator's Draft safe-seat DuelController port (`chatgpt/seat-aware-duel-controller`), current head `e646849a9eab7c94330770c42de79c1353188db4`. It uses `poll_seat()/answer()`, binds UI choices to host prompt IDs, shuffles SELECT_CARD presentation order with a private original-index mapping, and removes raw/internal fields from UI projections. Godot 4.8 exposed two source defects in prior heads: a duplicate SELECT_CARD option-builder, then an out-of-scope `body` reference in unsupported-prompt ownership checking. Both were corrected (the latter in `e646849`); exact-head CI for this latest SHA is not yet recorded. Instinct was asked to verify the new head; Pally remains the independent reviewer. This is a controller-layer prerequisite only, not a live Duel Field integration. Do not merge without exact-head CI, independent review, and a real GDExtension duel proof.
- PR #79 is a separate draft for loading the native extension in the main game project; main-project/exported-game GDExtension runtime proof is not yet established.
- Linux x86_64 native/GDExtension real-duel proof exists. Windows demo EXE/PCK export does **not** prove Windows GDExtension runtime support.
- Legacy data checks verified 4,058 passcodes and 3,827 expected script-file matches. This is data availability, not exhaustive card-effect coverage.
- `ocgcore` is a rules engine, not opponent AI.

## Owner-defined execution order (2026-12-29)
1. **Finish and merge Deck Editor + connect the Duel Field to the real OCG engine.** Complete exact-head graphical QA and merge PR #104; then wire the field to sanitized native seat state and legal controller prompts. Do not call the field engine-connected while it is still preview-only.
2. **Build the offline opponent AI only after both gates above are complete.** Seat 0 remains human; seat 1 is always the opponent/AI. Coin toss only selects who starts.
3. **Only after the AI works, add legacy cards by copy-only migration from the old project.** Copy selected card records and deck definitions into the new project; validate IDs and pinned data compatibility. Never modify the old repository.
4. Expand prompt families and production duel flow incrementally with writer-derived layouts, encoders, tests and exact-head QA. Then prove Crash Town NPC/quest → real duel → win/loss → return → save/reload/recovery.
5. Prove Windows x86_64 GDExtension runtime separately; Windows demo export is not extension proof.

The seat-aware controller work is a prerequisite for step 1, not a reason to begin AI early.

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
