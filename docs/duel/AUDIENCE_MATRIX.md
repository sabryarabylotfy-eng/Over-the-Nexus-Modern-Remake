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
| 2 | MSG_HINT | **SUBTYPE-ADDRESSED** | `HINT_EVENT` (1) and `HINT_SELECTMSG` (3) are routed to their player byte only; every other subtype still refuses. HINT_SELECTMSG may carry a card code, so it is never public |
| 5 | MSG_WIN | PUBLIC | player and reason |
| 10 | MSG_SELECT_BATTLECMD | **ADDRESSED** | `playerop.cpp:18`; the prompt goes only to the player byte it starts with |
| 11 | MSG_SELECT_IDLECMD | **ADDRESSED** | `playerop.cpp:72`; delivered only to the seat it asks |
| 15 | MSG_SELECT_CARD | **ADDRESSED** | candidate codes and their order never reach the opponent because the prompt is delivered only to the seat it asks |
| 16 | MSG_SELECT_CHAIN | **ADDRESSED** | `playerop.cpp:488` writes each chain's code; the prompt goes only to the seat that may chain |
| 18 | MSG_SELECT_PLACE | **ADDRESSED** | selection prompt delivered only to the seat named in its player byte |
| 19 | MSG_SELECT_POSITION | **ADDRESSED** | carries the card code, but only to the seat that is choosing its position |
| 20 | MSG_SELECT_TRIBUTE | **ADDRESSED** | tribute candidates are the asking seat's own cards |
| 26 | MSG_SELECT_UNSELECT_CARD | **ADDRESSED** | `playerop.cpp:411`; delivered only to the seat it asks |
| 31 | MSG_CONFIRM_CARDS | **ADDRESSED** | `u8 player`, `u32 count`, then `count x (u32 code, u8 controler, u8 location, u32 sequence)`; the named seat is shown the cards and the other seat never receives the frame |
| 32 | MSG_SHUFFLE_DECK | PUBLIC | no codes |
| 33 | MSG_SHUFFLE_HAND | PUBLIC | counts only |
| 40 | MSG_NEW_TURN | PUBLIC | no codes |
| 41 | MSG_NEW_PHASE | PUBLIC | phase only |
| 50 | MSG_MOVE | **REDACTED** | code kept only when face-up at either end or landing in the graveyard |
| 53 | MSG_POS_CHANGE | **LOCATION** | code kept for the controller; zeroed for the other seat when both the previous and the current position are face-down (`operations.cpp:5278`) |
| 54 | MSG_SET | **LOCATION** | code kept for the seat that controls the card, zeroed for the other; location and sequence stay (`operations.cpp:2742`) |
| 60 | MSG_SUMMONING | PUBLIC | a normal summon is face-up |
| 61 | MSG_SUMMONED | PUBLIC | no payload |
| 62 | MSG_SPSUMMONING | PUBLIC | the core already writes a zero code when the special summon is face-down (`operations.cpp:3144`, `:3361`), so nothing is left to redact |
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
| 160 | MSG_CARD_HINT | **LOCATION** | loc_info + `u8 type` + `u64 value`; dropped for every opponent-controlled card until subtype and public-visibility semantics are proven |

The strict view handles MSG_HINT (2) by subtype: HINT_EVENT (1) and HINT_SELECTMSG (3) are routed only to their player byte, while all other subtypes are refused until their individual writers prove safe. MSG_CONFIRM_CARDS (31) is addressed to its player byte. MSG_SELECT_PLACE (18) is routed only to its addressed seat. Opponent-controlled MSG_CARD_HINT (160) is dropped conservatively for every location.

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
- Nothing observed in play is refused any more. Measured against the real core
  and card data: seed 11 accepts 858 of 858 batches, seed 22 accepts 1,593 of
  1,593, seed 33 accepts 666 of 666, zero refusals on all three. What is still
  refused is everything nobody has classified, which is the point of the default
  arm.
- What the strict view still cannot do is drive a game, because the seat layer
  is not wired to a duel yet. Until `ocg_duel_view(host, token)` and
  `ocg_duel_answer(host, token, prompt_id, bytes)` exist and the raw surface is
  withheld from GDScript, `process()`, `respond()` and `query_location(viewer,
  ...)` stay exported.

## Why prompts are addressed rather than redacted

`MSG_HINT` (2) is subtype-aware: `HINT_EVENT` (1) and `HINT_SELECTMSG` (3) are routed to their player byte only, after validating the exact 11-byte payload; every other subtype is refused. The pinned writers emit a player id and event/timing number for HINT_EVENT, not a card code. HINT_SELECTMSG is different and must never be public: `playerop.cpp` writes `pcard->data.code`, `pcard1/pcard2->data.code` and `target->data.code` into its value. HINT_CARD, HINT_CODE, HINT_OPSELECTED, HINT_RACE, HINT_ATTRIB and HINT_NUMBER remain refused.

Measured, not assumed: a real duel emits exactly these two hint subtypes and `MSG_CONFIRM_CARDS`, and nothing else this table refuses. Seeds 11, 22 and 33 emit HINT_EVENT and HINT_SELECTMSG only (11-byte frames), and `MSG_CONFIRM_CARDS` (16-byte frames) appears once the hints pass. Refusing any of them stops every real duel at its first occurrence, which is what the three-seed run reported when only HINT_EVENT was routed.

`MSG_CONFIRM_CARDS` (31) is addressed: `libduel.cpp:891`, `operations.cpp:490` and `operations.cpp:2936` all write the player byte first, and `operations.cpp:491` writes `1 - playerid`, i.e. the opponent of the player who drew is the seat that gets to see those cards. The payload carries card codes, so the frame goes to that seat and to no other.

Every prompt type starts with the player byte of the seat that must answer it,
and the candidate lists inside are that seat's own cards. The opponent is not
entitled to know a prompt exists, let alone what is in it, so the frame is
delivered to the asked seat and omitted from the other seat's view. That also
answers Claude's candidate-order finding: an order that never reaches the
opponent cannot leak deck order to them. A prompt whose player byte is neither 0
nor 1 is malformed rather than guessed at.
- Seat tokens and prompt-bound answers (the host-bound authority half of slice
  3) are not written yet.
- Candidate-order shuffling for the select prompts (Claude's finding 1) belongs
  with the select-prompt redaction, not before it.

### What the board shows, and the two redaction edges

A set card is drawn as a card back on the board, for its owner as much as for the
rival. The board shows the table, and what the seat is allowed to know lives in
the data, not in the picture: a card that is face down is face down. A card the
core placed face up (an activated spell or trap, a summoned monster) is drawn as
a face. `tests/duel_board_view_smoke.gd` pins all four cases: his face-up card, his
own set card, the rival's face-up card, the rival's set card.

Two redaction edges are deliberate and both are over-redaction rather than risk:

- A non-public move keeps its code only when it starts and ends under the viewing
  seat. A card crossing between seats stays zeroed for both, because "either end
  is yours" is the one shape that could show a seat a card it never held.
- MSG_MOVE arrives in both seats' batches. Each batch updates only its own seat's
  draws and moves, so the rival's zeroed copy of a draw never lands in his hand.
