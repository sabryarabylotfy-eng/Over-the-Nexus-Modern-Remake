# Offline save foundation

## First-slice behavior

- Save files are stored locally under Godot's `user://saves/` directory.
- The default slot is `main`; named slots may contain only 1–32 ASCII letters, digits, underscores, or hyphens.
- Completed quest IDs are saved automatically when `QuestManager.quest_completed` is emitted.
- The default slot is loaded during startup when it exists.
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

The initial automated test uses an isolated temporary slot and deletes it after verification. It never overwrites the player's default slot.
