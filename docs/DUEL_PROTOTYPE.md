# Duel presentation prototype

## Purpose
This is the first isolated prototype for the game's card-first duel presentation. It is deliberately separate from the Crash Town exploration scene while the two foundations are evaluated independently.

## Open it
1. Open the project in Godot 4.8.
2. In the FileSystem dock, open `scenes/duel/duel_prototype.tscn`.
3. Press F6 (Run Current Scene).

## Included
- Original placeholder card names and card-slot presentation.
- Player and rival Life Point readouts.
- Draw, Standby, Main 1, Battle, Main 2, and End phase navigation.
- A one-per-turn Normal Summon demonstration.
- A separate Ace Summon presentation overlay designed to be replaced with approved original/licensed card art, effects, and audio.
- Return-to-Crash-Town scene navigation.

## Explicitly not implemented
- Official card text, card database, deck construction, hand/deck/graveyard rules.
- Tribute, Synchro, effect resolution, chain/response windows, battle damage, or win conditions.
- Opponent AI, networking, save data, or production-quality animation/audio.
- Any ripped Yu-Gi-Oh! card art, models, sound, or other proprietary game assets.

## Next acceptance checks
- Verify the layout at 1280×720 and a smaller window.
- Verify phase navigation and one Normal Summon per turn.
- Verify Ace overlay opens once and can be dismissed.
- Decide the rules-engine architecture only after a separate licensing and compatibility audit.
