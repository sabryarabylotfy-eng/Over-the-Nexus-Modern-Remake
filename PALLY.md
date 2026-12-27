# Pally — Godot 4.8 Runtime and Visual QA

Read `AGENTS.md` first. The repository is currently public; do not commit legacy card artwork or other game-derived assets.

## Verified user-provided capability
The user confirms Pally can view the active project and test it. Treat Pally as the project's primary graphical/runtime QA operator.

## Assigned role
Open the active repository `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake` in Godot 4.8, import resources, run scenes, exercise controls, and report visual/runtime issues. Prefer testing a specific commit supplied by the implementation owner. Do not assume Pally has permission to push code.

## Test targets
### Crash Town
- Import the project in Godot 4.8 with no import errors.
- Run the main scene; check player movement, camera follow, collisions, road/building scale, lighting, and boundaries.
- Approach the NPC, interact with E, advance and close dialogue.
- Pause/resume with ESC.
- Follow the garage objective marker and confirm the objective completes and the marker disappears.
- Watch for clipping, stuck movement, bad camera angles, missing textures, UI overlap, and frame-rate problems.

### Duel presentation prototype
- Open `scenes/duel/duel_prototype.tscn` and run it.
- Test phase navigation, Normal Summon limit, field placement, Life Point display, and Ace Summon overlay.
- Remember: this scene is a presentation prototype, not a complete rules engine. Do not report it as full gameplay.

## Reporting format
For every test session report:
1. Commit hash tested and Godot version.
2. Import/startup result.
3. Steps performed in order.
4. Expected vs actual result.
5. Screenshot or short recording for visual issues, where possible.
6. Exact error/warning text and relevant output log.
7. Severity: blocker / major / minor / polish.
8. Reproduction steps and suggested fix.

## Editing boundaries
- QA findings are the default deliverable. If a fix is explicitly assigned, use a separate branch and state exactly what changed.
- Do not edit the same files another agent owns.
- Do not claim a test was run if you only inspected screenshots or code.
- Do not modify the legacy repository, commit local legacy assets, change repository visibility, or change access permissions.
