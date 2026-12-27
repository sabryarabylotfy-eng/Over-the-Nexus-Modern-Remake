# Roadmap

## Vision
A personal, offline Godot 4.8 remake inspired by *Yu-Gi-Oh! 5D's: Over the Nexus*. The goal is to replay and enjoy the original experience with modern presentation: third-person story exploration, recognizable locations and characters, and authentic card-first duels. Monsters remain represented by card art; signature Ace summons receive bespoke cinematic presentation. This is a private fan project, not a commercial or public release.

## Milestone 1 — Crash Town exploration slice
- [x] Godot 4 project foundation and third-person placeholder controller.
- [x] Crash Town greybox, road, garage landmark, world boundaries, and basic building collision.
- [x] NPC proximity interaction and multi-line dialogue.
- [x] "Find the old garage" quest, objective marker, completion trigger, and HUD.
- [x] Pause menu: Resume, Restart Demo, Quit Game.
- [x] Headless functional test for pause/dialogue/quest/garage loop (CI Run #70).
- [x] User/Pally graphical review of the current Crash Town and duel prototype reported with screenshots; continue collecting any movement/camera/collision issues found during hands-on play.
- [ ] Refine Crash Town layout, landmarks, lighting, materials, and atmosphere after visual review.
- [ ] Replace generic humanoid placeholders only after the 5D's-inspired character art direction is approved.

## Milestone 2 — Duel presentation and real rules engine
- [x] Separate card-first duel UI scene with original placeholder card names and field slots.
- [x] Life Point readouts and Draw / Standby / Main 1 / Battle / Main 2 / End phase navigation.
- [x] Once-per-turn Normal Summon demonstration.
- [x] Separate Ace Summon presentation overlay.
- [x] Headless tests for scene loading, phase flow, Normal Summon allowance, and Ace overlay (CI Run #70).
- [x] Initial graphical review of duel layout and a Normal Summon reported by Pally.
- [ ] Pin Project Ignis ocgcore, matching card scripts, and card database revisions.
- [ ] Build Windows x86_64 ocgcore and Godot GDExtension bridge.
- [ ] Create/destroy a local duel headlessly using local card/script readers.
- [ ] Prove a deterministic real duel: draw, legal summon, effect/response, battle, LP change, and win/loss.
- [ ] Replace scripted prototype phase/summon state with engine-driven events and legal actions.
- [ ] Add offline local opponent decision-making.
- [ ] Connect story NPC challenges to the offline duel system.

## Milestone 3 — Personal card assets and campaign content
- [ ] Run `tools/import_legacy_assets.ps1` to copy legacy card art, card back, YDK decks, and deck metadata into the ignored local asset folder.
- [ ] Build a card ID/image lookup and validate deck IDs against the selected local database.
- [ ] Approve a coherent 5D's-inspired visual direction for player, NPCs, locations, UI, and Ace presentation.
- [ ] Add save/load, campaign progression, story content, and additional locations.
- [ ] Add historical/anime/game-exclusive card compatibility where required.

## Build and validation
- Godot 4.8 headless CI validates fresh resource import, main-scene startup, exploration flow, and duel prototype flow.
- CI can catch script/scene regressions, but cannot certify visual quality, input feel, or graphical collision behavior.
- Windows export runs only after all validation steps pass.
- The target game runs entirely offline; local card images, card data, scripts, and opponent logic must be available without a network connection.
