# Content architecture (proposal, issue #27)

Content is data. Scenes hold placement and visuals, and refer to records by ID. Nothing here changes the game yet.

## Records

A pack is `{schema_version, records[], strings{locale{key: text}}}`. Every record has `id` (`type.name`), `type`, `class`, and optionally `requires`, a list of `{quest_completed: id}` or `{flag: id}` that must all hold.

| type | fields |
|---|---|
| `area` | `name_key`, `start` |
| `unlock` | `from`, `to` (world links) |
| `npc` | `name_key`, `area`, `dialogue` |
| `dialogue` | `start`, `nodes[]`: `id`, `line_keys`, `choices[{text_key, next}]`, `sets`, `starts_quest` |
| `quest` | `kind` (`main`/`side`), `area`, `title_key`, `objective_key`, `rewards`, `save_id` |
| `encounter` | `area`, `deck` (a name from the legacy deck library) |
| `reward` | `sets` (flags) |
| `flag` | none |

## Classes

- `canon`: from the original game. Needs a `source` note saying where it was verified.
- `expanded`: compatible additions on the main path.
- `optional`: may depend on anything. Nothing non-optional may depend on it.

## Validation (`tools/content_validator.gd`)

Stages run in order and stop at the first failing stage: schema and duplicate IDs; references, text keys and isolation; reachability. Every quest, unlock, NPC and encounter must be reachable, and every main quest must stay reachable with optional content removed. Cycles therefore show up as unreachable.

Not checked yet: whether `deck` exists, whether a quest has a way to be started or completed, and locales other than `en`.

## Runtime responsibilities (future)

- `ContentDB`: load, validate, then expose read-only records. Refuse an invalid pack.
- `QuestManager` stays the owner of quest state; it receives IDs and text from `ContentDB`.
- `DialogueManager` stays the dialogue UI; it gains choices later.
- `SaveManager` stays the only writer of progress.

## Save compatibility

Saves store progress IDs only. A published ID is never renamed or reused. `save_id` maps a record to the ID already in saves (`find_the_garage`). Flags need a save schema change, made in its own PR with a migration test.

## Migration and PR plan

1. This design, example and validator.
2. `ContentDB` loader and CI step, no gameplay change.
3. Move the Crash Town quest text and ID into data, keeping `find_the_garage`.
4. Move NPC dialogue into data with the same two lines.
5. Save schema for flags.
6. Dialogue choices, then area unlocks.

## Run the test

Target engine: Godot 4.8.

```
godot --headless --path . --script res://tests/content_validator_test.gd
```
