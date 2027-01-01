# Main menu (entry screen)

`scenes/menu/title_screen.tscn` is the project's `run/main_scene`. It hosts the
menu scene `scenes/menu/main_menu.tscn` (`scripts/menu/main_menu.gd`,
`scripts/menu/menu_badge.gd`) and answers the `menu_action(id)` signal it emits.
The menu keeps its own layout, art and input; the host
(`scripts/menu/title_screen.gd`) owns only what each action does. Both scenes
landed on main in #153 `40d807a`, the only commit that has touched either one,
and the layout and art follow the owner's reference package that came in with
that merge. `scenes/main.tscn` is unchanged by it, so the town is still the same
scene it was.

| Item | Action |
| --- | --- |
| `new_game` (بدء اللعبة) | Clears in-memory quest and loop state and opens Crash Town (`scenes/main.tscn`). The save file on disk is left alone until the next checkpoint replaces it. |
| `continue` (متابعة اللعبة) | Disabled (dimmed, skipped by keyboard, cannot be activated) when no `main` save exists. Otherwise loads the save through `SaveManager` and restores progress, position and duel state before opening Crash Town. |
| `duel_log` (سجل المبارزات) | Panel saying duel history is not built in this version. There is no duel history feature in this build. |
| `settings` (إعدادات اللعبة) | Panel saying settings are not built in this version. |
| `about` (حول اللعبة) | About panel. |
| `quit` (خروج) | Quits the game. |

Panels close on `ui_accept` or `ui_cancel` (A / B / Esc).

## Tests

`tests/main_menu_smoke.gd` (CI step "Main menu entry screen tests") covers the
boot scene, the disabled Continue state, keyboard skipping, the not-built panel,
New Game and Continue loading a save. `tools/capture_menu_shot.gd` and
`tools/capture_menu_host_shot.gd` render screenshots; set `MENU_SHOT_DIR` to
choose where the PNGs land (otherwise `user://`).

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
