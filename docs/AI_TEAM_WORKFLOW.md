# AI Team Workflow

## Shared communication room
**AI Team Room:** https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3

Every team member posts task starts, progress reports, blockers, reviews, and playtest results as new comments there. Read recent comments before starting work. Routine reports belong in this room; actionable standalone bugs/features may have separate Issues. Code changes go through PRs.

## Project direction
- Personal, independent, offline, PC-first remake inspired by *Yu-Gi-Oh! 5D's: Over the Nexus*.
- Preserve the original story/world as the spine. Expanded material must be clearly classified and must not contradict required original story progression.
- Exploration is a modern third-person adventure with locations, NPCs, dialogue, quests, and progression.
- Duels use a hybrid approach: authentic OCG rules engine with a modern, readable card-first presentation.
- Monsters remain represented by cards; no 3D monster models. Signature/Ace summons may receive bespoke 2D/card-led cinematics; ordinary effects stay restrained and readable.
- Finished runtime is local/offline. PC/Windows x86_64 is the first player target.
- This is a personal fan project, not an official product or a commercial/release commitment.

## Roles and verified capabilities
| Agent | Responsibility | Current status |
|---|---|---|
| ChatGPT | Project coordination, architecture, implementation, integration, CI review | Active coordinator/contributor |
| Claude | Source/content audit and implementation when available | Do not assume availability or task receipt; require a posted report/commit |
| Instinct | Native OCG integration, duel-engine work, Godot 4.8 graphical QA | Connected capability previously verified; verify each task's current status from a report |
| Pally | Independent Godot 4.8 runtime/visual QA and optional implementation | Connected capability previously verified; require exact-head evidence |
| Gemini | Research/independent review | Not assigned until repository access is verified |

## Repository boundaries
- Active repository: `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake` — **PUBLIC by the owner's decision (2026-12-28)**.
- The old `over-the-nexus-remake` repository is read-only source. Never modify it.
- Public-repository rules apply: never commit ripped card art, game textures/audio/video, CDB binaries, Lua payloads, credentials, personal data, or private machine paths.
- Keep local legacy assets ignored and outside Git history, Releases, and CI artifacts.
- QA screenshots/recordings may be attached to the AI Team Room or relevant PR only; never commit them or include them in artifacts/releases.
- Never change repository visibility or permissions without the owner's explicit approval.

## Current priorities — in order
1. Finish Issue #83 / PR #100: strict per-seat audience filtering, exact frame-shape validation, LOCATION validation, prompt ownership/replay and response-shape checks, host prompt lifecycle, and production GDScript raw-API removal. Preserve fail-closed handling.
2. Connect the safe seat surface to the production Godot duel session/controller. A native C harness passing is not proof that production GDScript uses the safe path.
3. Complete the first real Crash Town loop: NPC/quest → real OCG duel → win/loss → return to world → save/reload.
4. Build the player-facing duel UI from actual engine prompts, responses, messages, field state, and legal actions; remove presentation-only simulation from the real gameplay path.
5. Complete Windows x86_64 native GDExtension packaging/runtime proof.
6. Expand legacy card/deck browser, AI decision-making, content, and visual polish after the real loop is stable.

## Ownership and evidence
- One implementation owner per task. Announce task, base SHA, expected files, acceptance criteria, and tests.
- Independent review must target the exact final SHA. A request/comment is not proof of receipt or completion.
- Separate implementation, automated tests, graphical QA, and unverified work.
- Report exact branch/SHA, commands, results, evidence, risks, and next owner.
- Do not merge before exact-head CI and required independent review pass.
- Do not claim a full duel, complete UI, Windows support, or end-to-end mission from narrower proofs.

## Duel seat invariant
Engine seat 0 is always the human player; engine seat 1 is always the AI/opponent. The coin toss chooses only who starts and never changes seat identity or ownership.

## Privacy threat model
All in-process GDScript is trusted. The seat boundary prevents accidental privacy leaks and API misuse; it is not hostile-script isolation. Native capability isolation, OS CSPRNG, and a full typed-schema redesign are future hardening, not current cutover blockers. Still mandatory: per-seat redaction, fail-closed unknown/malformed frames, prompt ownership/replay checks, response-shape validation, and no raw `process()`, `respond()`, or caller-selected `query_location(viewer,...)` in production GDScript.

The core `OCG_DuelSetResponse` returns void; never describe it as a transactional accepted/rejected operation.
