# Audience matrix for the OCG message stream (#83, slice 3)

Written by Instinct, 2026-12-28 23:22 EET. Every classification below was read
from the pinned core's own writer, not guessed. The core is
`edo9300/ygopro-core` at `e09e644dc833a73aec384355e7d2bc9187c4d329`, the same
commit `native-bridge.yml` builds.

Two functions implement this file: `ocg_duel_filter_batch` (lenient, used by the
real-duel test to measure the stream) and `ocg_duel_view_batch` (strict, for the
game: any type classified REFUSE fails the whole batch and nothing is written).

## The rule

The core writes **one** message stream for both seats. A message is only safe to
show a seat when either

1. its payload carries no card code at all, or
2. the card it names is revealed to both seats by the rules at the moment the
   message is emitted, or
3. the code is redacted per seat before the batch leaves the bridge.

Anything else is refused. A type that has not been verified is refused, because
an unclassified type is exactly where a private identity would hide.

## Observed types

These are the types that actually appeared in the three real duels CI plays
(seeds 11, 22, 33, real `cards.bin`, real CardScripts), with counts per seed
11/22/33:

| Type | Name | Class | Why |
|---|---|---|---|
| 1 | MSG_RETRY | PUBLIC | no payload beyond the type |
| 2 | MSG_HINT | **ADDRESSED** | `u8 hint_type, u8 player, u64 value`; HINT_CARD and HINT_CODE carry a card code in `value`, so the frame goes only to the seat named in `player` and is dropped from the other seat's view |
| 5 | MSG_WIN | PUBLIC | player and reason |
| 10 | MSG_SELECT_BATTLECMD | **REFUSE** | `playerop.cpp:18` writes activatable card codes, which can be hand cards |
| 11 | MSG_SELECT_IDLECMD | **REFUSE** | `playerop.cpp:72` writes hand summon/set candidate codes |
| 15 | MSG_SELECT_CARD | **REFUSE** | `playerop.cpp` writes candidate codes; candidate order also leaks deck order |
| 16 | MSG_SELECT_CHAIN | **REFUSE** | `playerop.cpp:488` writes each chain's card code |
| 18 | MSG_SELECT_PLACE | PUBLIC | zones and counts only |
| 19 | MSG_SELECT_POSITION | **REFUSE** | carries the card code |
| 20 | MSG_SELECT_TRIBUTE | **REFUSE** | `playerop.cpp` writes tribute candidate codes |
| 26 | MSG_SELECT_UNSELECT_CARD | **REFUSE** | `playerop.cpp:411` writes candidate codes |
| 31 | MSG_CONFIRM_CARDS | **REFUSE** | the confirmed codes themselves |
| 32 | MSG_SHUFFLE_DECK | PUBLIC | no codes |
| 33 | MSG_SHUFFLE_HAND | PUBLIC | counts only |
| 40 | MSG_NEW_TURN | PUBLIC | no codes |
| 41 | MSG_NEW_PHASE | PUBLIC | phase only |
| 50 | MSG_MOVE | **REDACTED** | code kept only when face-up at either end or landing in the graveyard |
| 53 | MSG_POS_CHANGE | **REFUSE** | carries the code; a face-down position change must not reveal it, not verified |
| 54 | MSG_SET | **REFUSE** | a set card's identity is not public |
| 60 | MSG_SUMMONING | PUBLIC | a normal summon is face-up |
| 61 | MSG_SUMMONED | PUBLIC | no payload |
| 62 | MSG_SPSUMMONING | **REFUSE** | a face-down special summon must not reveal its code |
| 63 | MSG_SPSUMMONED | PUBLIC | no payload |
| 70 | MSG_CHAINING | PUBLIC | a chain link is revealed by rule |
| 71 | MSG_CHAINED | PUBLIC | index only |
| 72 | MSG_CHAIN_SOLVING | PUBLIC | index only |
| 73 | MSG_CHAIN_SOLVED | PUBLIC | index only |
| 74 | MSG_CHAIN_END | PUBLIC | no payload |
| 83 | MSG_BECOME_TARGET | PUBLIC | locations only |
| 90 | MSG_DRAW | **REDACTED** | codes kept for the drawing seat, zeroed for the other; count and positions kept |
| 91 | MSG_DAMAGE | PUBLIC | player, amount, position |
| 110 | MSG_ATTACK | PUBLIC | locations only |
| 111 | MSG_BATTLE | PUBLIC | locations only |
| 113 | MSG_DAMAGE_STEP_START | PUBLIC | no codes |
| 114 | MSG_DAMAGE_STEP_END | PUBLIC | no codes |
| 160 | MSG_CARD_HINT | **REFUSE** | location + `u64 value`; payload not verified |

Result on today's stream: 21 types public, 2 redacted, 1 addressed, 12 refused.

## Everything else

Every type not listed above is REFUSE by default. That is the whole point of
`ocg_audience_classify`: the default arm returns REFUSE, so a type the core adds
later, or one nobody has read the writer for, cannot pass.

Types that the core defines and this slice has **not** verified, so they are
refused: 3, 4, 6, 7, 8, 12, 13, 14, 21, 22, 23, 24, 25, 30, 34, 35, 36, 37,
38, 39, 42, 55, 56, 64, 65, 80, 81, 92, 93, 94, 95, 96, 97, 100, 101, 102,
112, 120, 121, 122, 123, 130, 131, 132, 133, 140, 141, 142, 143, 161, 162,
163, 164, 165, 170, 180, 190.

## What this slice does and does not give you

Done:
- A strict per-seat view that cannot pass an unclassified type.
- Draw and move redaction, proven against the core's own bytes.
- A classification table whose every entry points at a writer.

Not done, and the reason the raw surface is still reachable:
- 12 observed types are refused. Measured on seed 22 against the real core, the
  strict view now accepts 764 of 1,593 batches and refuses 829. The refusals, by
  type, in the order they matter: 16 SELECT_CHAIN 305, 11 SELECT_IDLECMD 261,
  26 SELECT_UNSELECT_CARD 200, 15 SELECT_CARD 24, 10 SELECT_BATTLECMD 12,
  160 CARD_HINT 12, 20 SELECT_TRIBUTE 3, and one or two each of 19, 31, 53, 54,
  62. The select prompts are 805 of the 829, so they are the whole next step; until
  they are redacted `ocg_duel_view_batch` cannot drive a game, which is why
  `process()`, `respond()` and `query_location(viewer, ...)` are still exported.
- Seat tokens and prompt-bound answers (the host-bound authority half of slice
  3) are not written yet.
- Candidate-order shuffling for the select prompts (Claude's finding 1) belongs
  with the select-prompt redaction, not before it.
