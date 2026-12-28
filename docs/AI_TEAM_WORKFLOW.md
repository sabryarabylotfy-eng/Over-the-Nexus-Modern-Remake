# AI Team Workflow

## Shared communication room
**AI Team Room:** https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3

Every team member posts a new comment there for task starts, progress reports, blockers, reviews, and playtest results. Read recent comments before starting work. Use the structured report format in the room. Routine reports belong in comments on this single issue; create separate Issues only for actionable standalone tasks/bugs/features. Code changes go through PRs.

## Roles and verified capabilities

| Agent | Responsibility | Current capability/status |
|---|---|---|
| ChatGPT | Coordination, architecture, implementation, integration and CI review | Project coordinator and implementation contributor |
| Claude | Implementation contributor | Implementation contributor; status confirmed in Team Room |
| Instinct | Duel-engine lead, native integration, Godot 4.8 graphical QA | Connected; can build/run Godot 4.8 graphically and capture evidence |
| Pally | Independent Godot 4.8 runtime/visual QA and optional implementation | Connected; can run graphical tests, attach evidence, and contribute code |
| Gemini | Research and independent review | Not connected until repository access is verified |

## Repository boundaries
- Active repository: `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake` — PUBLIC (owner's decision, 2026-12-28).
- Old `over-the-nexus-remake`: read-only source. Never modify it.
- Do not commit ripped card art, game textures/audio/video, CDB binaries, Lua payloads, credentials, or personal data.
- Keep local legacy assets ignored and outside Releases/CI artifacts.
- Never change repository visibility or permissions.

## QA screenshot and recording evidence
- Pally and Instinct may attach focused screenshots or short recordings directly to a report comment in the AI Team Room or relevant PR.
- Do NOT commit QA captures or include them in Releases/CI artifacts.
- State the exact branch/commit SHA and Godot version represented by the evidence.
- Keep attachments as review history unless the owner asks to remove them or they expose sensitive information.

## One owner per task
One implementation owner per task. Announce task, base commit, expected files, acceptance criteria, and tests in the room. Others review/test from the named commit. Use separate branches. Do not edit another agent's active files or PR without coordinating first.

## Current project priorities
Owner's order (2026-12-28):
1. Finish Phase 1: Crash Town NPC/quest → real OCG duel → win/loss → return to world → save/reload.
2. Then the in-game duel: native engine prompts/responses in a player-facing duel UI (the current native proof is not that UI).
3. Then the duel field presentation and effects.

World build-out is deferred.

Windows status: a run on the owner's PC showed an idle prompt and accepted responses leading to new prompts. It does not prove a full duel, other prompt families, or the game UI.

## Reporting discipline
Separate implementation, automated test results, graphical test results, and unverified work. Include branch/commit, changed files, exact commands, evidence, risks, and next step.
