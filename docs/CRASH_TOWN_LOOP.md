# The Crash Town duel loop

A player in Crash Town walks up to the street challenger, the duel starts from
that NPC, the result comes back to the town, and a save restores where they were
and how the duel went. This document describes what is built, what it proves,
and what it deliberately does not do.

## The three links

1. **Entry.** `scripts/npc_interactable.gd` resolves the challenger from
   `data/content/runtime/crash_town_prototype.json` (`duel_id`), starts the
   quest and shows the dialogue. When the player reads that dialogue to the end,
   `DialogueManager.dialogue_closed(completed)` fires and the NPC calls
   `CrashTownLoop.request_duel(...)`, which records the duel and changes to
   `scenes/duel/duel_field.tscn`. A dialogue closed from outside (a restart, a
   quest completion) reports `completed = false` and starts nothing.
2. **Return.** The field picks the pending duel up in `_ready()` and starts the
   real duel with the seed the town recorded. When the engine reports a result,
   the field resolves it into `CrashTownLoop`; when the session stops without a
   result it resolves nothing and the duel stays pending. "Back to town" routes
   through the loop, and `scripts/town_return.gd` puts the player back at the
   position the duel was accepted from and shows the outcome.
3. **Save and recovery.** `SaveManager` schema 2 persists completed quests, the
   town position, the pending duel, the last result and the durable outcome per
   duel. A reload restores all of it. A duel that was interrupted is recovered by
   talking to the challenger again, which resumes it with the same seed.

## The two decks a duel is played with
A duel record in the content package names both decks and the rules:

```
{"id": "duel.crash_town_challenger", "player_deck": "saved",
 "opponent_deck": "rpg002_0_rd", "rules": "ocg_standard"}
```

`player_deck` is `saved` (the deck in the editor) or a legacy deck name. The
player's deck must pass `DeckModel`: 40 to 60 Main Deck cards, no unknown cards,
no tokens, no more than three copies. If the saved deck fails those rules, the
player falls back to the first legacy deck that passes them and the pair says
which deck is being played.

The opponent's deck is the original game's, taken as the legacy data gives it.
By the owner's decision of 2027-01-01 the 40-card minimum applies to the player's
deck only, so the opponent's deck is never padded, topped up or substituted. A
zero in the legacy data is an empty slot, not a card, so it is skipped. Of the 305
legacy decks, 84 carry such slots and come out between 25 and 39 cards; they are
playable as opponents now, and 221 were already 40. Every non-zero card in all 305
resolves in the shipped card set, so no deck is refused for a missing card today.
What still applies is structure: every card must resolve, and a deck naming a card
this build does not have refuses the duel with the card named rather than dropping
it quietly.

The town resolves both decks before it promises a duel, so a challenge whose
decks cannot be dealt is refused while the player is still in front of the NPC.
The resolved pair travels in the pending record and in the save
(`duel.pending.decks`), which is what makes a reload deal the same two decks
rather than resolving them again against content that may have changed. The
recorded result names the opponent deck and the rules it was played under.

## What an interrupted duel means

The OCG engine keeps no state across a restart, and nothing in this project can
restore a mid-board duel. So "recoverable" means the duel is still the player's:
the marker, the return position and the quest survive, the town says the duel is
unfinished, and the challenger starts it again from the first turn. The town's
notice and the challenger's own dialogue both say that in words, because a player
who expects to continue and is handed turn one will read it as a bug.

## The rules this loop keeps

- **The seat invariant.** The town's duel runs through the same seat-scoped
  `DuelController` the pause menu path uses. Nothing in this loop reads engine
  state or projects cards; the field's seat-0 projection and its redaction
  assertion are untouched.
- **Fail-closed prompts.** No prompt family was added or widened. A prompt the
  controller does not handle still stops the session with a reason, and that
  reason leaves the duel pending rather than inventing an outcome.
- **A save is not a trusted source of places.** The stored position is validated
  against the town's own bounds. A position outside them is refused: the player
  is left where the scene put them and the town says the saved position was
  refused. It is never applied "best effort" and the player is never dropped at
  the origin.
- **A win completes the quest, a loss does not.** A loss records the outcome and
  leaves the quest active, so the duel can be retried.

## Tests

- `tests/crash_town_loop_entry_smoke.gd` — puts the player next to the
  challenger and lets the Area3D notice them, sends real E key events, reads the
  offer, and asserts the recorded duel (id, NPC, quest, seed, return position)
  and that the field opened on it.
- `tests/crash_town_loop_return_smoke.gd` — plays the field's duel to a result
  (a real one when the extension is built, the terminal handler with an
  engine-shaped status otherwise) and asserts the town holds the win, the
  completed quest, the cleared marker, the player's position and the banner.
- `tests/crash_town_loop_save_smoke.gd` — saves and reloads a won duel, saves
  and reloads an interrupted one (then resumes it with the same seed and asserts
  the offer did not replay), refuses an out-of-town position, and loads a real
  schema 1 file.

Each test carries an injected-fault self-check: the guard it relies on is fed a
broken state it must reject and a clean one it must accept, so a guard that stops
discriminating fails the test instead of passing quietly.
