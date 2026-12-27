# Legacy Deck Library

`scripts/legacy_deck_library.gd` gives offline, read-only access to `data/legacy/card_pool.json` and `data/legacy/decks.json`. It checks structure only: it has no banlist, size limits or OCG legality.

## API

| Call | Result |
|---|---|
| `load_from_files()` / `load_data(pool, decks)` | `true` on success. Loads once, all or nothing. On failure read `last_error`. |
| `card_count()`, `deck_count()`, `has_card(passcode)` | Index queries. |
| `get_card(passcode)`, `get_deck(name)` | Deep copies; `{}` if unknown. |
| `deck_names()` | Sorted names. |
| `validate_deck(name)`, `validate_all()` | Reports with per-section `slots`, `cards`, `zero_slots` (positions), plus `invalid_entries`, `missing`, `duplicates` (per passcode, across the whole deck) and `all_resolved`. |

Entries are returned as stored. JSON numbers arrive as floats, so convert with `int()`.

## Open decisions kept as they are

- Zero slots stay as placeholders.
- Different passcodes stay different cards, even with the same name.
- No ROM ID mapping is inferred.

See `LEGACY_CARD_POOL_UNRESOLVED.md`.

## Future deck selection UI

Create one library instance, fill the list from `deck_names()`, and show `validate_deck()` counts for the highlighted deck. Skip zero slots when drawing cards on screen, but do not remove them from the deck data.
