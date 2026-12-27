# AI Agent Instructions — Over the Nexus Modern Remake

## Project identity
- Active repository: https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake
- Engine: Godot 4.8.
- This is a personal, offline fan remake inspired by *Yu-Gi-Oh! 5D's: Over the Nexus*.
- Preserve the intended experience: third-person story exploration, recognizable locations and characters, quests/dialogue, and authentic card-first duels. Monsters are represented by card artwork, not 3D monster models. Ace summons may have bespoke cinematic presentation.

## Non-negotiable repository boundaries
1. Work only in this repository. Never make changes to the old `over-the-nexus-remake` repository.
2. The old repository is a read-only source. The user permits copying selected files from it, but never modifying, deleting, renaming, or moving anything in it.
3. This repository is currently PUBLIC. Do not commit card scans, ripped game textures/audio/video, legacy card art, or other game-derived binary assets. Do not remove the `.gitignore` rule for `/assets/local_legacy/`. Do not create commits that expose these files in Git history.
4. Do not change repository visibility or permissions. The user is coordinating access for collaborators.
5. Never commit credentials, tokens, personal data, or local machine paths.
6. Do not overwrite another agent's work. Use a dedicated branch and focused commits; coordinate before touching shared files.

## Current project state
- Crash Town greybox, third-person controller/camera, NPC interaction/dialogue, `find_the_garage` quest, marker/trigger, HUD, and pause menu exist.
- A separate card-first duel presentation prototype exists. It is not a complete rules engine.
- Project Ignis `ocgcore` is the leading offline rules-engine candidate, but recorded core/scripts/database revisions are NOT yet compatibility-validated or integrated.
- ocgcore is a rules engine, not a complete AI opponent. Offline decision logic is a separate task.
- CI has previously passed Godot 4.8 headless validation and Windows export. Always check the current run; do not assume a new change passed.
- Read `docs/ROADMAP.md`, `docs/SESSION_STATUS.md`, and the relevant technical document before proposing substantial changes.

## Engineering rules
- Target Godot 4.8; do not silently downgrade APIs or project settings.
- Preserve existing working exploration and duel scenes.
- Prefer small, testable changes. Explain the problem, files changed, tests run, and known limitations.
- Add/update headless tests for logic changes. A headless pass does not prove visual quality; request a Godot graphical playtest for visual/input/collision changes.
- Do not label the duel prototype as a complete duel engine.
- For ocgcore work, verify the exact core API, matching scripts, database schema, platform/build configuration, and license before integration. Do not mix arbitrary YGOPro forks.
- Keep all runtime content local; the finished game must not require network access.
- Preserve third-party license notices and asset provenance.

## Collaboration protocol
- One implementation owner per task. Other agents should review, research, or test rather than editing the same files concurrently.
- Use separate branches/worktrees for independent implementations.
- Before coding, state the task, expected files, acceptance criteria, and risks.
- After coding, report commit/branch, changed files, exact commands/tests, results, and remaining issues.
- Do not merge or force-push unless explicitly assigned.
- If blocked, return a concise blocker report instead of guessing.
