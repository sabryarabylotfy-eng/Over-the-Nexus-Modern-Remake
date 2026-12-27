# Roadmap

## Vision
A modern PC remake inspired by *Yu-Gi-Oh! 5D's: Over the Nexus*: third-person 3D story exploration, recognizable locations and characters, and card-first duels. Monsters remain represented by card art; signature Ace summons receive bespoke 2D/cinematic presentation. Use original or properly licensed assets only.

## Milestone 1 — Crash Town exploration slice
- [x] Godot 4 project foundation and third-person placeholder controller.
- [x] Crash Town greybox, road, garage landmark, world boundaries, and basic building collision.
- [x] NPC proximity interaction and multi-line dialogue.
- [x] "Find the old garage" quest, objective marker, completion trigger, and HUD.
- [x] Pause menu: Resume, Restart Demo, Quit Game.
- [x] Headless functional test for pause/dialogue/quest/garage loop (verified in CI Run #70).
- [ ] Graphical/editor playtest of the complete loop on a desktop.
- [ ] Verify camera obstruction, movement feel, building collision, and Area3D behavior in graphical play.
- [ ] Refine Crash Town layout, landmarks, lighting, materials, and atmosphere after visual review.
- [ ] Replace generic humanoid placeholders only after the 5D's-inspired character art direction is approved.

## Milestone 2 — Duel presentation foundation
- [x] Separate card-first duel UI scene with original placeholder card names and field slots.
- [x] Life Point readouts and Draw / Standby / Main 1 / Battle / Main 2 / End phase navigation.
- [x] Once-per-turn Normal Summon demonstration.
- [x] Separate Ace Summon presentation overlay.
- [x] Headless tests for scene loading, phase flow, Normal Summon allowance, and Ace overlay (verified in CI Run #70).
- [ ] Graphical review at 1280×720 and a smaller window.
- [ ] Connect an exploration interaction/transition to the duel scene after the exploration slice is graphically verified.
- [ ] Define a rules-engine architecture and card-data format before implementing real card effects.
- [ ] Add deck, hand, field, graveyard, summon rules, battle resolution, and win conditions in testable increments.
- [ ] Add opponent behavior after deterministic duel rules are stable.

## Milestone 3 — Production direction
- [ ] Approve a coherent 5D's-inspired visual direction for player, NPCs, locations, UI, and Ace presentation.
- [ ] Establish original/licensed character, environment, animation, VFX, and audio pipelines with provenance records.
- [ ] Add save/load, progression, story content, and additional locations.
- [ ] Run the exported Windows build on a desktop and complete the graphical playtest.

## Build and validation
- Godot 4.8 headless CI validates fresh resource import, main-scene startup, exploration flow, and duel prototype flow.
- CI can catch script/scene regressions, but it cannot certify visual quality, input feel, or graphical collision behavior.
- Windows export runs only after all validation steps pass. A successful headless run is not a substitute for a desktop playtest.
