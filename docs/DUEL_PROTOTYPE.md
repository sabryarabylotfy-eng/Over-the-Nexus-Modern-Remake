# Duel presentation prototype

## Purpose
This isolated scene is the card-first presentation sandbox. It now reads a small, curated set of real card identities from `data/cards/yusei_starter_pool.json` through `scripts/card_catalog.gd`.

## Open it
1. Open the project in Godot 4.8.
2. In the FileSystem dock, open `scenes/duel/duel_prototype.tscn`.
3. Press F6 (Run Current Scene).

## Included
- Ten real card identities in the initial Yusei starter pool manifest (six Main Deck candidates and four Extra Deck candidates).
- Card passcodes displayed in the selection UI.
- Player and rival Life Point readouts.
- Draw, Standby, Main 1, Battle, Main 2, and End phase navigation.
- A clearly labelled presentation-only summon slot and Stardust Dragon Ace presentation placeholder.
- Return-to-Crash-Town scene navigation.

## Not yet implemented
- Loading live card stats/text from a local CDB database.
- Matching Lua scripts loaded by the native engine script reader.
- Real deck, hand, graveyard, Extra Deck, summon legality, Synchro materials, effects, chains, combat damage, or win conditions.
- Card artwork. No image files are bundled in this initial slice.
- Offline opponent AI or production-quality animation/audio.

Selecting a card and placing its name in the presentation slot is **not** an engine summon. The UI must eventually display state and legal actions returned by ocgcore.

## Validation
- `tests/card_catalog_smoke.gd` checks manifest parsing, passcode uniqueness, the Main/Extra split, selection and presentation flow.
- Run it with `godot --headless --path . --script res://tests/card_catalog_smoke.gd`.
- The existing duel prototype smoke test remains separate.

## Next acceptance checks
- Confirm all ten passcodes resolve in the exact pinned local database.
- Confirm matching scripts exist and load with the selected ocgcore build.
- Demonstrate a real effect/chain message through a reproducible harness.
- Verify the UI at 1280×720 and a smaller window once a graphical Godot runtime is available.
