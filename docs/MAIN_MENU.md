# Main Menu

The startup scene is `res://scenes/main_menu.tscn`. It uses a 1280×720 design canvas scaled uniformly and centred to preserve the 16:9 composition across window sizes.

## Visual layout and navigation

- Crash Town background and the title treatment sit behind the menu canvas.
- Six Arabic actions are arranged vertically on the left, with a gold selected state and blue secondary states.
- The character preview is rendered from the project's existing `AnimeCharacter` model in a transparent SubViewport.
- Keyboard arrows, Enter, mouse hover, and click update and activate the selected row.
- The bottom strip retains the A/B guidance and the English tagline.

## Story cast

Yusei is the opening lead. Completed quest milestones unlock the later cast and determine the active lead:

- `quest.story.jack_atlas_encounter`
- `quest.story.akiza_izinski_encounter`
- `quest.story.crow_hogan_encounter`

Previously unlocked characters remain in the preview as supporting characters. The preview uses the project's procedural character model and palette variants; it does not claim to use the external portrait artwork from the supplied menu package.

## Actions

- New Game confirms before replacing an existing save, then resets campaign and town-loop state.
- Continue restores the existing save and returns to Crash Town.
- Duel Record reads the persisted `CrashTownLoop.duel_history` list.
- Settings toggles fullscreen, About opens the project information, and Exit closes the game.

## Validation

Run `godot --headless --editor --path . --quit`, then `godot --headless --path . --script res://tests/main_menu_smoke.gd`. The CI workflow runs the same smoke test. A Godot-rendered screenshot still needs to be compared against the supplied visual reference before visual parity is signed off.
