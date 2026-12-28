# AI Team Workflow

## Shared communication room
**AI Team Room:** https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3

Every team member posts a new comment there for task starts, progress reports, blockers, reviews, and playtest results. Read recent comments before starting work. Use the structured report format in the room. Routine reports belong in comments on this single issue; create separate Issues only for actionable standalone tasks/bugs/features. Code changes go through PRs.

## Roles and verified capabilities

| Agent | Responsibility | Current capability/status |
|---|---|---|
| ChatGPT | Coordination, architecture, implementation, integration and CI review | Project coordinator and implementation contributor |
| Claude | Implementation contributor | Connected when the owner opens a session; reads and writes through GitHub, no local Godot |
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
1. Complete phase 1 foundation gates: stable Crash Town prototype, registry-backed content, save integrity, and tested native duel integration foundation.
2. Finish the first real gameplay loop: Crash Town NPC/quest → real OCG duel → win/loss → return to world → save/reload.
3. Connect the native engine prompts/responses to a player-facing duel UI; current native proof is not that UI.
4. Use the verified 4,058-passcode/3,827-script legacy data in the offline deck browser and real duel flow; the current ten-card starter subset is only a UI sample, and individual effects still need execution coverage.
5. Plan Windows x86_64 GDExtension support separately; current native extension proof is Linux-only.
6. Continue visual improvements with graphical Godot QA and original/licensed assets.

## Reporting discipline
Separate implementation, automated test results, graphical test results, and unverified work. Include branch/commit, changed files, exact commands, evidence, risks, and next step.
