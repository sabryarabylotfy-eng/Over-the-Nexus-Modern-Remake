# AI Agent Instructions — Over-the-Nexus Modern Remake

## Project identity
- Active repository: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake
- Engine: Godot 4.8.
- Personal offline fan remake inspired by *Yu-Gi-Oh! 5D's: Over the Nexus*.
- Preserve third-person story exploration, recognizable locations/characters, quests/dialogue, and authentic card-first duels. Monsters use card artwork, not 3D monster models; Ace summons may have bespoke cinematic presentation.

## Team communication — REQUIRED
- Shared room: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3
- Every agent must post progress, task-start, blocker, review, and playtest reports as a NEW COMMENT in the AI Team Room issue. Do not create a separate issue for routine status updates.
- Use the report structure in the room: agent, date, task/status, branch+commit, files, work/findings, tests/evidence, risks, next step, and who needs to respond.
- Link relevant PRs, CI runs, screenshots, logs, and commits.
- Create a separate GitHub issue only for a standalone actionable task/bug/feature; use a PR for code changes.
- Read recent room comments before starting a task so you do not duplicate or conflict with another agent.

## Non-negotiable repository boundaries
1. Work only in this repository. Never change the old `over-the-nexus-remake` repository.
2. The old repository is read-only source. Selected copying is allowed only when public-repository restrictions permit it; never modify/delete/rename/move its contents.
3. This repository is PRIVATE. Do not commit legacy card scans, ripped game textures/audio/video, legacy card art, or other game-derived binary assets. Keep `/assets/local_legacy/` ignored. Do not put these files in releases or CI artifacts.
4. Do not change repository visibility or permissions.
5. Never commit credentials, tokens, API keys, personal data, or local machine paths.
6. Do not overwrite another agent's work. Use dedicated branches and coordinate shared files.

## Current project state
- Crash Town greybox, third-person controller/camera, NPC dialogue, `find_the_garage` quest, marker/trigger, HUD, and pause menu exist.
- Separate card-first duel presentation prototype exists; it is not a complete rules engine.
- Pinned core, BabelCDB, CardScripts, and godot-cpp revisions have been used in native bridge/GDExtension CI proofs. PR #14 (native bridge) remains open with review gates; PR #16 (Godot GDExtension) currently aborts during Godot import. No complete duel UI integration or in-game engine flow has been demonstrated.
- ocgcore is a rules engine, not an AI opponent; offline decision logic is separate.
- Prior Godot 4.8 headless validation and Windows export passed; always check the current CI run.



## QA screenshot and recording evidence
- Pally may attach screenshots or short screen recordings captured during QA directly to a report comment in the AI Team Room or the relevant PR. These attachments are approved review evidence and do NOT need to be committed to the repository.
- Do not commit QA captures to the private repository or include them in releases/CI artifacts. Do not include extracted legacy card artwork, ripped game textures/audio/video, credentials, personal data, or unrelated private information in captures.
- Prefer a small set of focused captures showing the tested behavior. State the exact branch and commit represented by the evidence.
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
