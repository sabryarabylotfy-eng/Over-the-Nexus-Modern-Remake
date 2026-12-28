# AI Agent Instructions — Over-the-Nexus Modern Remake

## Project identity
- Active repository: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake
- Repository visibility: PUBLIC by the owner's decision on 28 December 2026; both repositories remain public until the project is finished. Do not change visibility or permissions without the owner's explicit approval.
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

## Team roles
- ChatGPT: coordinator, architecture, implementation, integration and CI review.
- Claude: implementation contributor when quota is available; currently unavailable after exhausting credits.
- Instinct: duel-engine lead, native integration contributor, and Godot 4.8 graphical QA contributor.
- Pally: independent Godot 4.8 runtime/visual QA and optional implementation contributor.
- Gemini: research/review only after its repository connection is verified.

## Non-negotiable repository boundaries
1. Work only in this repository. Never change the old `over-the-nexus-remake` repository.
2. The old repository is read-only source. Selected copying is allowed only when public-repository restrictions permit it; never modify/delete/rename/move its contents.
3. This repository is PUBLIC. Never commit legacy card scans, ripped game textures/audio/video, legacy card art, private card databases, Lua card scripts, or other game-derived binary assets. Keep `/assets/local_legacy/` ignored. Never put these files in public releases or CI artifacts.
4. Do not change repository visibility or permissions.
5. Never commit credentials, tokens, API keys, personal data, or local machine paths.
6. Do not overwrite another agent's work. Use dedicated branches and coordinate shared files.

## Current project state (verify current PR/CI before relying on this snapshot)
- Formal roadmap phase: 1 of 5 — Game Foundation.
- Crash Town greybox, third-person controller/camera, localization-backed registry NPC dialogue/garage side quest, quest marker/trigger, localized quest completion toast, HUD, pause menu, and offline save foundation exist.
- Content architecture (#38), runtime ContentRegistry (#39), Crash Town data migration (#41), quest completion toast (#43), quest prerequisite gate (#47), and runtime localization/source-of-truth plus validator parity (#55) are merged.
- Pinned native OCG core/bridge/GDExtension has a successful Linux x86_64 Godot 4.8 build/load, wrapper-validation, and real-duel CI proof. This is not the player-facing duel UI, and Windows GDExtension support is not claimed.
- The duel presentation sandbox remains presentation-only. CI has verified all 4,058 legacy passcodes against the pinned BabelCDB and all 3,827 legacy entries marked as scripted against the pinned CardScripts file set; 231 no-script entries are Normal Monsters. This proves data/file availability, not exhaustive effect execution or player-facing UI integration.
- ocgcore is a rules engine, not an AI opponent; offline decision logic is a separate later workstream.
- Check live GitHub Actions and the progress dashboard for current status; never infer success from an older run.



## QA screenshot and recording evidence
- Pally and Instinct may attach screenshots or short screen recordings captured during QA directly to a report comment in the AI Team Room or the relevant PR. These attachments are approved review evidence and do NOT need to be committed to the repository.
- Do not commit QA captures to the public repository or include them in releases/CI artifacts. Do not include extracted legacy card artwork, ripped game textures/audio/video, credentials, personal data, or unrelated private information in captures.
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
