# Roadmap

## Completed foundation
- [x] Godot 4 project skeleton.
- [x] Third-person placeholder movement and follow camera.
- [x] Crash Town greybox.
- [x] NPC proximity detection.
- [x] Multi-line dialogue UI and interaction prompt (first implementation).
- [x] Central quest-state manager and objective HUD (first implementation).
- [x] First NPC starts the "Find the old garage" objective.
- [x] Garage destination trigger and visible objective marker added to the Crash Town scene.
- [x] Garage objective marker is hidden until the quest is active and hidden again after completion.
- [x] Godot 4.8 GitHub Actions headless validation: fresh resource import and 120-frame main-scene smoke test passed.
- [x] Add matching box collision shapes to both Crash Town buildings so the player cannot walk through their walls (graphical verification still pending).
- [x] Add invisible collision boundaries around the 50×50 test area to keep the player inside the playable block.
- [x] Add a first marked asphalt main road and cross street to make the route from the player start toward the garage more readable.
- [x] Give Building_B a dark garage door and an `OLD GARAGE` sign so the objective destination is easier to identify.
- [x] Add and pass a headless integration test for pause/resume, NPC dialogue, quest start/completion, and objective-marker visibility (Run #32).
- [x] Add an on-screen control hint for WASD movement, E interaction, and ESC pause; Godot 4.8 import and headless integration test passed in Run #35.
- [x] Remove an accidental duplicate Building_B collision shape; Godot 4.8 headless smoke test passed afterward (Run #15).
- [x] Implement pause overlay with ESC, Resume, Restart Demo, and Quit Game; main-scene CI verification pending.

## Duel presentation prototype
- [x] Add an isolated card-first duel UI scene with original placeholder cards, Life Points, phase navigation, a once-per-turn Normal Summon demonstration, and a distinct Ace Summon presentation overlay.
- [x] Add a headless test for duel scene loading, phase flow, Normal Summon allowance, and Ace presentation availability.
- [ ] Review duel prototype layout in Godot at 1280×720 and a smaller window.
- [ ] Replace placeholder card frames with approved original/licensed visual assets after art direction review.
- [ ] Design and validate the duel rules-engine boundary before implementing card effects or combat.

## Next: playable exploration slice
- [ ] Graphical/editor playtest of the full NPC → objective → garage trigger → completion loop.
- [ ] Verify Area3D collision/layers, player movement, building collision, and camera behavior in-game.
- [ ] Improve player acceleration, camera obstruction, and movement feel.
- [ ] Add a recognizable road layout, boundaries, and town landmarks.
- [ ] Verify pause/resume/restart behavior in a graphical playtest; add basic settings if needed.
- [ ] Add a clean transition from exploration into a duel test scene.

## Then: duel presentation prototype
- [ ] Build a readable duel board UI with placeholder card frames.
- [ ] Implement a scripted turn/phase demo.
- [ ] Add normal summon and Ace summon presentation variants.
- [ ] Audit the legacy duel code and its licensing before deciding on reuse.

## Later production
- [ ] Establish original/licensed character, environment, animation, and audio pipelines.
- [ ] Add save/load and progression.
- [ ] Expand story locations and content in testable batches.
- [x] Add a Windows x86_64 export preset and GitHub Actions build-artifact job; first Windows executable exported successfully in Run #42.
- [x] Add a Crash Town Windows playtest guide.
- [ ] Run the exported build on a Windows desktop and complete the graphical playtest.

## Validation note
The current CI is headless. It checks project import and main-scene startup stability; it does not replace a graphical playtest or prove that keyboard interactions and the quest loop work end-to-end.
