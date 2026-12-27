# AI Agent Instructions — Over-the-Nexus Modern Remake

## Project identity
- Active repository: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake
- Repository visibility: PRIVATE (verified 2026-12-27).
- Engine: Godot 4.8.
- Personal offline fan remake inspired by *Yu-Gi-Oh! 5D's: Over the Nexus*.
- Preserve third-person story exploration, recognizable locations/characters, quests/dialogue, and authentic card-first duels. Monsters use card artwork, not 3D monster models; Ace summons may have bespoke cinematic presentation.

## Team communication — REQUIRED
- Shared room: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3
- Every agent must post progress, task-start, blocker, review, and playtest reports as a NEW COMMENT in the AI Team Room. Do not create a separate issue for routine status updates.
- Use the report structure in the room: agent, date, task/status, branch+commit, files, work/findings, tests/evidence, risks, next step, and who needs to respond.
- Link relevant PRs, CI runs, screenshots, logs, and commits.
- Create a separate GitHub issue only for a standalone actionable task/bug/feature; use a PR for code changes.
- Read recent room comments before starting a task so you do not duplicate or conflict with another agent.

## Team roles
- ChatGPT: coordinator, architect, implementation contributor, integration and CI reviewer.
- Claude: primary implementation engineer when available.
- Instinct: duel-engine lead, native integration contributor, and Godot 4.8 graphical QA contributor.
- Pally: independent Godot 4.8 runtime/visual QA and optional implementation contributor.
- Gemini: independent research/review after repository connection is verified.

## Non-negotiable repository boundaries
1. Work only in this repository. Never change the old `over-the-nexus-remake` repository.
2. The old repository is read-only source. Selected copying is allowed only after checking source/provenance and applicable rights; never modify/delete/rename/move its contents.
3. This repository is PRIVATE. Internal project files may be committed when necessary, but privacy does NOT grant copyright or license permission. Do not commit extracted legacy card scans/art, ripped game textures/audio/video, or other game-derived content without explicit rights/permission. Prefer original or clearly licensed assets. Keep local legacy imports under `assets/local_legacy/` ignored by Git.
4. Do not change repository visibility, permissions, collaborators, or access settings.
5. Never commit credentials, tokens, API keys, personal data, or sensitive local machine paths.
6. Do not overwrite another agent's work. Use dedicated branches and coordinate shared files.

## QA screenshot and recording evidence
- Both Pally and Instinct may run Godot 4.8 graphically and attach focused screenshots or short screen recordings directly to a report comment in the AI Team Room or relevant PR.
- QA captures are review evidence only: do NOT commit them to the repository or include them in Releases/CI artifacts.
- Do not include extracted legacy card artwork, ripped game assets, credentials, personal data, or unrelated private information in captures.
- State the exact branch and commit represented by the evidence.
- Keep issue/PR attachments as review history; do not delete them routinely. Remove or replace an attachment only if the owner asks or it accidentally exposes sensitive/private material.

## Engineering rules
- Target Godot 4.8. Preserve working exploration and duel scenes.
- Make small, testable changes. Report exact commands and honest outcomes.
- Add/update headless tests for logic changes. Headless tests do not prove visual quality; request graphical Godot playtest for visual/input/collision changes.
- Never call the duel prototype a complete engine.
- For ocgcore, verify exact core API, matching scripts, DB schema, build configuration, and license before integration.
- Keep runtime content local; finished game must not require network access.
- Preserve third-party license notices and asset provenance.

## Collaboration protocol
- One implementation owner per task. Announce scope and files before coding.
- Use separate branches/worktrees; do not edit main directly for task work.
- Do not merge or force-push unless explicitly authorized.
- Report branch/commit, changed files, tests, evidence, limitations, and next step.
- If blocked, post a blocker report in the AI Team Room rather than guessing.
