# AI Agent Instructions — Over-the-Nexus Modern Remake

## Project identity and vision
- Active repository: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake
- Repository visibility: **PUBLIC by the owner's decision (2026-12-28)**.
- Engine: Godot 4.8.
- Personal, independent, offline, PC-first fan remake inspired by *Yu-Gi-Oh! 5D's: Over the Nexus*.
- Preserve the original story/world as the spine; expanded content must be clearly classified and must not contradict required original progression.
- Modern third-person exploration, NPCs, dialogue, quests, and progression.
- Hybrid duels: authentic OCG rules engine with modern card-first UI. Monsters are represented by cards, not 3D models. Signature/Ace summons may use bespoke card-led cinematics; ordinary effects remain restrained and readable.
- Target a complete local experience, not an online client or commercial release.

## Team communication — REQUIRED
- Shared room: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3
- Post task starts, progress, blockers, reviews, and playtest reports as new comments in the AI Team Room.
- Include agent, date, status, branch+SHA, files, work/findings, exact tests/evidence, risks, next step, and who needs to respond.
- Read recent room comments before starting to avoid duplicate/conflicting work.
- A task request is not proof an agent received or completed it. Require a response, commit, or evidence.
- One implementation owner per task. Coordinate before editing shared files.

## Team roles
- ChatGPT: coordinator, architecture, implementation, integration, and CI review.
- Claude: source/content audit and implementation when available; do not assume availability or receipt without a report/commit.
- Instinct: native duel integration, native work, and Godot 4.8 graphical QA when task status is confirmed.
- Pally: independent Godot 4.8 runtime/visual QA and optional implementation; review exact SHAs.
- Gemini: research/review only after repository access is verified.

## Repository and asset boundaries
1. Work only in this repository. Never modify the old `over-the-nexus-remake` repository.
2. The old repository is read-only source. Any permitted copying must be selective and must not include prohibited game-derived assets.
3. This repository is PUBLIC. Never commit ripped card art, game textures/audio/video, CDB binaries, Lua payloads, credentials, tokens, personal data, or local machine paths.
4. Keep `/assets/local_legacy/` ignored and outside Git history, Releases, and CI artifacts.
5. QA captures may be attached to the AI Team Room or relevant PR as review evidence only; never commit them or include them in releases/artifacts.
6. Do not change repository visibility or permissions without explicit owner approval.
7. Preserve third-party license notices and record provenance for every imported asset.

## Current project state — verify live PR/CI
- Formal roadmap phase: Phase 1 of 5 — Game Foundation.
- Crash Town greybox, third-person controller/camera, NPC dialogue/garage quest, objective HUD, pause menu, ContentRegistry, and offline SaveManager foundation exist.
- Native OCG core/bridge/GDExtension has Linux x86_64 build/load and real-duel proof. This does not prove production GDScript seat-surface integration, player-facing duel UI, Windows extension support, or a complete Crash Town loop.
- Legacy data checks verify 4,058 passcodes and 3,827 script-file matches; this is availability/consistency evidence, not exhaustive effect execution.
- ocgcore is a rules engine, not opponent AI. Offline AI decision-making is separate.
- Issue #83 / PR #100 is the active privacy/seat-surface cutover. Check its exact head, CI, comments, and Pally review before relying on status.

## Priority order
1. Complete #83 / #100 with strict per-seat redaction, fail-closed unknown/malformed frames, exact addressed and public frame validation, LOCATION validation, prompt ownership/replay, response shape, host prompt lifecycle, and no raw production GDScript API.
2. Wire the safe seat surface into the production Godot duel session/controller.
3. Complete Crash Town NPC/quest → real duel → win/loss → return → save/reload.
4. Drive player-facing duel UI from real engine prompts/responses/state/legal actions.
5. Prove Windows x86_64 native extension and exported-game runtime.
6. Expand full card/deck UX, offline AI, story/world, and visual polish in controlled increments.

## Duel seat invariant
- Engine seat 0 is always the human player.
- Engine seat 1 is always the AI/opponent.
- Coin toss determines only who starts; it never swaps seat identity or ownership.

## Privacy threat model
All in-process GDScript is trusted. The seat boundary is an accidental-leak/API-misuse guard, not a hostile-script sandbox. Native capability isolation, OS CSPRNG, and full typed-schema redesign are future hardening, not current cutover blockers. Mandatory now: per-seat redaction, fail-closed unknown/malformed frames, prompt ownership/replay checks, response-shape validation, and no raw `process()`, `respond()`, or caller-selected `query_location(viewer,...)` in production GDScript.

The core `OCG_DuelSetResponse` returns void. Do not describe it as transactional acceptance.

## Engineering and QA rules
- Target Godot 4.8; preserve working exploration and duel scenes.
- Make small, testable changes. Report exact commands and honest outcomes.
- Logic changes require headless tests; visual/input/collision changes require graphical Godot QA.
- A native C harness or headless CI does not prove production GDScript integration or visual quality.
- Do not call the duel presentation prototype a complete rules engine.
- Do not claim full duel, Windows support, or end-to-end mission from partial proofs.
- Keep the finished runtime offline; build-time CI may fetch pinned sources.
- Do not merge or force-push without the owner's explicit authorization and required checks/reviews.
