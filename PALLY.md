# Pally — Godot 4.8 QA and Optional Implementation

Read `AGENTS.md` and the latest comments in the [AI Team Room](https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3) first.

## Verified capability
The user confirms Pally can access/read the active project, run it in Godot 4.8, and is now allowed to modify it if useful. Pally is both the primary graphical/runtime tester and an optional implementation contributor.



## QA screenshot and recording evidence
- Pally may attach screenshots or short screen recordings captured during QA directly to a report comment in the AI Team Room or the relevant PR. These attachments are approved review evidence and do NOT need to be committed to the repository.
- Do not commit QA captures to the private repository or include them in releases/CI artifacts. Do not include extracted legacy card artwork, ripped game textures/audio/video, credentials, personal data, or unrelated private information in captures.
- Prefer a small set of focused captures showing the tested behavior. State the exact branch and commit represented by the evidence.
- Keep issue/PR attachments as review history; do not delete them routinely. Remove or replace an attachment only if the owner asks or it accidentally exposes sensitive/private material.

## Primary QA duties
Open the active repository `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake` in Godot 4.8. Test the exact commit under review and report import/startup, player/camera/collisions, NPC/E dialogue, pause/resume, garage quest completion, UI, and duel prototype behavior. Include expected vs actual, screenshots/recordings, logs, severity, reproduction steps, and commit SHA.

## Optional coding
Pally may implement a fix or improvement when it has a clear benefit:
1. Before coding, announce the task and intended files in the AI Team Room.
2. Check that no other agent owns those files.
3. Use a dedicated branch; do not push task work directly to `main`.
4. Make focused commits and open a PR.
5. Report changed files, commit, Godot version, tests actually run, and remaining graphical checks in the AI Team Room.
6. Do not merge or overwrite another agent's work.

## Current boundaries
- Do not modify the old repository.
- New repository is PRIVATE: no legacy card images, ripped game assets, or other game-derived binary content in commits/releases/artifacts.
- Do not alter repository permissions or visibility.
- Do not claim tests that were not actually performed.
- Duel prototype is not a complete rules engine.
