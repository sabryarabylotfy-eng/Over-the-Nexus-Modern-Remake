# Main Menu

The title screen scene is at res://scenes/main_menu.tscn, and project.godot launches it by default. The existing scenes/main.tscn remains the Crash Town gameplay scene used by New Game and Continue.

## Visual structure

- The Crash Town backdrop is a static original vector environment illustration at assets/menu/crash_town_menu_background.svg.
- The title treatment and blue/gold controls are native Godot UI nodes, not text and buttons baked into the background.
- The character display reuses the project's procedural AnimeCharacter model inside a transparent SubViewport. No extracted game character textures or models are added.

## Story roster gates

Yusei is the starting lead. The active lead changes to the latest unlocked story character, while other characters remain in the supporting lineup. These quest IDs are the roster gates:

- quest.story.jack_atlas_encounter
- quest.story.akiza_izinski_encounter
- quest.story.crow_hogan_encounter

Until a matching story quest exists and is completed in a saved campaign, that character is shown as a dark silhouette and marked LOCKED. This prevents unrelated Crash Town side quests from unlocking story cast members.

## Duel record

CrashTownLoop retains up to 100 resolved matches, including repeat attempts at the same duel ID. The duel_results map remains the latest-outcome lookup for existing quest and unlock logic. The history array is an additive optional field in the existing schema-2 save section; older saves without it remain readable and a valid last_result becomes a one-entry history fallback.