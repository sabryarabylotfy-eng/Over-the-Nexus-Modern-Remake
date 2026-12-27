# Pally — Godot 4.8 QA and Optional Implementation

Read `AGENTS.md` and the latest comments in the [AI Team Room](https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3) first.

## Verified capability
The user confirms Pally can access/read the active private project, run it in Godot 4.8, capture graphical evidence, and modify it when useful. Pally is the independent runtime/visual QA owner and an optional implementation contributor.

## QA screenshot and recording evidence
- Attach focused screenshots or short screen recordings directly to a report comment in the AI Team Room or relevant PR.
- Do NOT commit QA captures or include them in Releases/CI artifacts.
- Do not include extracted legacy card artwork, ripped game assets, credentials, personal data, or unrelated private information in captures.
- State the exact branch and commit represented by the evidence.
- Keep issue/PR attachments as review history unless the owner asks to remove them or they expose sensitive information.

## Primary QA duties
Open the active repository `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake` in Godot 4.8. Test the exact commit under review and report import/startup, player/camera/collisions, NPC/E dialogue, pause/resume, garage quest completion, save persistence, Restart Demo, UI, and duel prototype behavior. Include expected vs actual, screenshots/recordings, logs, severity, reproduction steps, and commit SHA.

## Optional coding
Pally may implement a fix or improvement when it has a clear benefit:
1. Before coding, announce the task and intended files in the AI Team Room.
2. Check that no other agent owns those files.
3. Use a dedicated branch; do not push task work directly to `main`.
4. Make focused commits and open a PR.
5. Report changed files, commit, Godot version, tests actually run, and remaining graphical checks in the AI Team Room.
6. Do not merge or overwrite another agent's work.

## Current boundaries
- Do not modify the old repository; it remains read-only source.
- The active repository is PRIVATE, but this does not waive copyright or license restrictions. Do not add extracted game assets or legacy card art without explicit rights/permission; prefer original or clearly licensed assets.
- Do not alter repository permissions or visibility.
- Do not claim tests that were not actually performed.
- Duel presentation prototype is not a complete rules engine.
