# Offline save foundation

## First-slice behavior

- Save files are stored locally under Godot's `user://saves/` directory.
- The default slot is `main`; named slots may contain only 1–32 ASCII letters, digits, underscores, or hyphens.
- Completed quest IDs are saved automatically when `QuestManager.quest_completed` is emitted during normal gameplay.
- The default slot is loaded during startup when it exists.
- Automated functional tests explicitly disable automatic checkpoints, reset only in-memory quest state, and verify that the player's existing `main` save file is unchanged byte-for-byte (or remains absent).
- The save schema is versioned. Unknown versions and malformed quest data are rejected without partially replacing current progress.
- This first slice deliberately persists completed quest IDs only. Active dialogue, active objectives, player position, and temporary scene state are not persisted.

## Restart behavior

Restart Demo continues to reload the current scene while retaining completed quest progress. The save layer extends that durable progress across application launches; it does not turn Restart into New Game and does not restore transient scene state.

## API

The `SaveManager` autoload exposes:

- `save_game(slot_name = "main") -> Error`
- `load_game(slot_name = "main") -> Error`
- `has_save(slot_name = "main") -> bool`
- `delete_save(slot_name = "main") -> Error`
- `get_save_slots() -> PackedStringArray`
- `automatic_saves_enabled: bool` — controls only quest-completion auto-checkpoints; explicit save/load calls remain available.

The dedicated save smoke test uses an isolated temporary slot and deletes it after verification. The functional exploration test is run in both first-run (no default save) and existing-save (sentinel file) modes, and confirms the default slot remains unchanged.
