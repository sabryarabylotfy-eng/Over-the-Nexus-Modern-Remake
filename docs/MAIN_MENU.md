# Main Menu

The title screen is `res://scenes/main_menu.tscn` and is the project's startup scene. New Game and Continue enter the existing Crash Town gameplay scene.

## Layout and navigation

- The static Crash Town environment is an original SVG backdrop at `assets/menu/crash_town_menu_background.svg`.
- Six native Godot buttons are arranged vertically on the left, with a gold selected action and blue secondary actions.
- The game logo and the footer prompts are native UI, not part of the background.
- The right-side character stage uses the project's `AnimeCharacter` model in a transparent SubViewport.
- New Game, Continue, Duel Record, fullscreen settings, About, and Exit are wired to actions.

## Story roster

Yusei is the opening lead. The active lead and supporting characters are driven only by the completed story quest IDs below:

- `quest.story.jack_atlas_encounter`
- `quest.story.akiza_izinski_encounter`
- `quest.story.crow_hogan_encounter`

The latest completed milestone becomes the lead; earlier unlocked characters remain visible as supporting cast members.

## Duel record

Resolved duels are retained in `CrashTownLoop.duel_history`, including repeat attempts at the same duel ID, up to 100 entries. The history is included in the existing schema-2 save section. Older saves without a history field remain readable; when possible, the valid last result becomes the one-entry fallback.
