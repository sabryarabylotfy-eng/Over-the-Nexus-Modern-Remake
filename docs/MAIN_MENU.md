# Main menu (entry screen)

`scenes/menu/title_screen.tscn` is the project's `run/main_scene`. It hosts the
menu scene `scenes/menu/main_menu.tscn` (`scripts/menu/main_menu.gd`,
`scripts/menu/menu_badge.gd`) and answers the `menu_action(id)` signal it emits.
The menu keeps its own layout, art and input; the host
(`scripts/menu/title_screen.gd`) owns only what each action does. Both scenes
landed on main in #153 `40d807a`, and the layout and art follow the owner's
reference package that came in with that merge. `scenes/main.tscn` is unchanged
by it, so the town is still the same scene it was.

No player-facing word is written into either scene: every label is a key in
`data/localization/`, so the screen follows the interface language (see
[Language](#language) below). A fresh install reads English.

| Item | Action |
| --- | --- |
| `new_game` (New Game / بدء اللعبة) | Clears in-memory quest and loop state and opens Crash Town (`scenes/main.tscn`). The save file on disk is left alone until the next checkpoint replaces it. |
| `continue` (Continue / متابعة اللعبة) | Disabled (dimmed, skipped by keyboard, cannot be activated) when no `main` save exists. Otherwise loads the save through `SaveManager` and restores progress, position and duel state before opening Crash Town. |
| `duel_log` (Duel Log / سجل المبارزات) | Panel saying duel history is not built in this version. There is no duel history feature in this build. |
| `settings` (Settings / إعدادات اللعبة) | Opens the settings panel (`scripts/menu/settings_panel.gd`), which carries the interface language: English or العربية. Choosing one applies at once, is written to `user://settings.cfg`, and turns the whole interface right to left for Arabic. |
| `about` (About / حول اللعبة) | About panel. |
| `quit` (Quit / خروج) | Quits the game. |

Text panels close on `ui_accept` or `ui_cancel` (A / B / Esc). The settings
panel closes on `ui_cancel` (B / Esc); Up and Down move between the languages
and Enter or A applies the highlighted one.

## Language

`Settings` (`scripts/settings.gd`, autoload) owns the choice and its
persistence; `ContentRegistry` (`scripts/content_registry.gd`) owns the text.
The catalogs are `data/localization/en.json`, which is the source of truth every
content key has to resolve in, and `data/localization/ar.json`, which has to
carry the same keys — `tools/content_validate.py` fails the content workflow if
the two drift apart, and a key missing from Arabic falls back to English at
runtime rather than to a blank line.

English is the default for a fresh install: no settings file, or one naming a
language this build does not ship, resolves to English. The choice lives in
`user://settings.cfg`, not in a save slot, so New Game and deleting the save
leave it alone.

Arabic does not only swap the words. `Settings.is_rtl()` drives the layout: the
menu column moves to the right edge, the row icons change sides, the selection
arrow flips, the tagline moves to the other corner, the dialogue box mirrors its
portrait, name plate, emblem, body column and hint bar, the HUD hint and the
interaction prompt move to the right, and labels take right alignment and RTL
text direction. The one interface font is `Tajawal-Regular` (`gui/theme/
custom_font` in `project.godot`), which covers both scripts, so a control that
takes the default theme font still has the glyphs Arabic needs.

## Tests

`tests/main_menu_smoke.gd` (CI step "Main menu entry screen tests") covers the
boot scene, the disabled Continue state, keyboard skipping, the not-built panel,
New Game and Continue loading a save. `tests/language_settings_smoke.gd` (CI step
"Interface language tests") covers the language: English by default, both rows
in the settings panel, the switch to Arabic, the mirrored layout, the written
choice surviving a reload, the dialogue box and pause menu following it, and a
language this build does not ship being refused. `tools/capture_menu_shot.gd` and
`tools/capture_menu_host_shot.gd` render screenshots; set `MENU_SHOT_DIR` to
choose where the PNGs land (otherwise `user://`). `tools/capture_language_shots.gd`
renders the entry screen, the settings panel, the dialogue box, the town and the
pause panel in both languages at 1280x720 and 1920x1080; it needs a display, so
run it under `xvfb-run`, and set `LANG_SHOT_DIR` for the output directory.

## Asset note

`assets/menu/logo_5ds.png` is the original game's official logo (Konami /
Yu-Gi-Oh! 5D's: Over the Nexus artwork), loaded by `_build_logo()` in
`scripts/menu/main_menu.gd`. It is not an original asset for this project and
must be replaced or cleared before a public release or any build sent outside
the repository. The Crash Town background (`menu_bg.png`) is an illustrated
scene, not a game asset. `assets/menu/yusei_fudo.png` is committed on main with
its `.import` and nothing loads it: no script or scene in the repository
references it. It looks like original character artwork, so treat it the same
way before release, and either use it or remove it.
