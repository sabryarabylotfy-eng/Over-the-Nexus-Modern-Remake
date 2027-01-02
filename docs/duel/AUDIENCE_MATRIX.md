# Audience matrix for the OCG message stream (#83, slice 3)

Written by Instinct, 2026-12-28 23:22 EET. Every classification below was read
from the pinned core's own writer, not guessed. The core is
`edo9300/ygopro-core` at `e09e644dc833a73aec384355e7d2bc9187c4d329`, the same
commit `native-bridge.yml` builds.

Revised 2027-01-02 for #156 `7eecb5a`. That merge routed the three announce answers (see the MSG_HINT row), classified `MSG_ADD_COUNTER` (101), `MSG_REMOVE_COUNTER` (102), `MSG_TOSS_COIN` (130) and `MSG_TOSS_DICE` (131) as public with shape checks, and is why the "not verified" list further down was rewritten: it had drifted from the switch and still named types this table itself classifies. Nothing dated is deleted; the sections below keep what was true when they were written.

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

Anything classified REFUSE is refused. A type that has not been verified must
remain refused; an ADDRESSED type is not fully safe until its complete frame
shape is validated as well as its player byte.

## Observed types

These are the types that actually appeared in the three real duels CI plays
(seeds 11, 22, 33, real `cards.bin`, real CardScripts), with counts per seed
11/22/33:

| Type | Name | Class | Why |
|---|---|---|---|
| 1 | MSG_RETRY | PUBLIC | no payload beyond the type |
| 2 | MSG_HINT | **SUBTYPE-ADDRESSED** | `HINT_EVENT` (1), `HINT_SELECTMSG` (3), `HINT_RACE` (6), `HINT_ATTRIB` (7) and `HINT_NUMBER` (9) are routed to their player byte only; every other subtype still refuses. HINT_SELECTMSG may carry a card code, so it is never public; the three announce answers carry only the value the addressed seat just chose. HINT_RACE, HINT_ATTRIB and HINT_NUMBER were routed in #156 `7eecb5a` |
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
| 33 | MSG_SHUFFLE_HAND | **HAND-SHUFFLE REDACTED** | `u8 player`, `u32 count`, then `count x u32 code`; codes are retained only for the hand owner and zeroed for the opponent (`field.cpp:970`) |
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
| 75 | MSG_CHAIN_NEGATED | PUBLIC | one `u8` chain count (`operations.cpp:37`); the core clamps it to 1..chain size before writing |
| 76 | MSG_CHAIN_DISABLED | PUBLIC | one `u8` chain count (`operations.cpp:59`, `processor.cpp:4176`) |
| 83 | MSG_BECOME_TARGET | PUBLIC | locations only |
| 90 | MSG_DRAW | **REDACTED** | codes kept for the drawing seat, zeroed for the other; count and positions kept |
| 91 | MSG_DAMAGE | PUBLIC | `u8 player`, `u32 amount` (`operations.cpp:603`) |
| 93 | MSG_EQUIP | PUBLIC | two `loc_info` frames (`card.cpp:1557-1559`); both cards are on the field, so any other location is refused rather than shown |
| 96 | MSG_CARD_TARGET | PUBLIC | two `loc_info` frames (`card.cpp:2351-2352`), same field-zone rule |
| 110 | MSG_ATTACK | PUBLIC | locations only |
| 111 | MSG_BATTLE | PUBLIC | locations only |
| 113 | MSG_DAMAGE_STEP_START | PUBLIC | no codes |
| 114 | MSG_DAMAGE_STEP_END | PUBLIC | no codes |
| 160 | MSG_CARD_HINT | **LOCATION** | loc_info + `u8 type` + `u64 value`; dropped for every opponent-controlled card until subtype and public-visibility semantics are proven |

The strict view validates every allowlisted PUBLIC frame against its pinned writer layout before copying it. `MSG_SHUFFLE_HAND` (33) is not public: its card codes are kept for the owner and zeroed for the opponent. The strict view handles MSG_HINT (2) by subtype: HINT_EVENT (1) and HINT_SELECTMSG (3) are routed only to their player byte, while all other subtypes are refused until their individual writers prove safe. MSG_CONFIRM_CARDS (31) is addressed to its player byte. MSG_SELECT_PLACE (18) is routed only to its addressed seat. Opponent-controlled MSG_CARD_HINT (160) is dropped conservatively for every location.

## Additional public state events verified from pinned writers (B3)

Pally's live-field design review identified that strict fail-closed handling also
needs common public LP and battle-state messages. The following writer layouts
are now allowlisted only after exact type-inclusive frame validation:

| Type | Message | Pinned writer | Frame length | Validation |
|---|---|---|---:|---|
| 55 | MSG_SWAP | `field.cpp:401` | 29 | Two independent `code + loc_info` pairs. Each code is retained for its original controller or when face-up; a facedown code is zeroed for the other seat. Both loc_info controllers, field locations, sequence bounds and position bits are validated. |
| 64 | MSG_FLIPSUMMONING | `operations.cpp:2373` | 15 | Code + loc_info; the writer sets the card face-up attack before sending. Require controller 0/1, MZONE, sequence 0..6 and face-up attack position. |
| 65 | MSG_FLIPSUMMONED | `operations.cpp:2408` | 1 | Type only. |
| 92 | MSG_RECOVER | `operations.cpp:674` | 6 | Player 0/1 and non-zero u32 amount. |
| 94 | MSG_LPUPDATE | `libduel.cpp:48`, `field.cpp:1243` | 6 | Player 0/1 and resulting u32 LP (zero is valid). |
| 100 | MSG_PAY_LPCOST | `operations.cpp:749` | 6 | Player 0/1 and non-zero u32 cost. |
| 112 | MSG_ATTACK_DISABLED | `processor.cpp:2174` | 1 | Type only. |

Types 92/94/100 are numeric public state only; they contain no card identity.
Type 55 is **not** copied as a public raw frame: its two identities are sanitized
independently because a swap can exchange facedown cards across seats. The strict
view refuses malformed frame lengths or impossible controller/location/position
values before copying any of these events.

This is still a source-audited partial allowlist, not a claim that every
message in every possible duel is implemented. New or unverified message types
remain REFUSE by default.

## Everything else

Every type not listed above is REFUSE by default. That is the whole point of
`ocg_audience_classify`: the default arm returns REFUSE, so a type the core adds
later, or one nobody has read the writer for, cannot pass.

Types that the core defines and this slice has **not** verified are refused, because `ocg_audience_classify` falls through to REFUSE for anything the switch does not name. On main the switch classifies the types in the table above plus 101, 102, 130 and 131 (added in #156 `7eecb5a`), redacts 53, 54 and 160 by location and 2 and 33 per seat or hand, and refuses the rest. Two of the refused ones are worth naming because other documents talk about them: 8 `MSG_REQUEST_DECK` has no writer in the pinned core at all, and 132 `MSG_ROCK_PAPER_SCISSORS` is an interactive prompt the duel controller decodes and can answer, but the view refuses the frame before the controller ever sees it, so a duel that reaches the toss stops at the audience filter.

## Hidden identities inside addressed selection prompts

Addressing a whole prompt to one seat is not sufficient: some candidate lists
can contain cards controlled by the opponent. Before an addressed prompt is
copied to a seat, the strict view now redacts candidate codes in these writer-
verified families:

- `MSG_SELECT_CARD` (15): each 14-byte candidate is code + loc_info. An
  opponent-controlled candidate whose position is not face-up has its code
  zeroed. Face-up opponent candidates and the selecting seat's own candidates
  retain their codes. The candidate count, location, sequence and position
  fields are retained for engine index mapping.
- `MSG_SELECT_TRIBUTE` (20): each 11-byte candidate has a controller but no
  position field, so opponent-controlled candidate codes are conservatively
  zeroed; own candidate identities remain.
- `MSG_SELECT_UNSELECT_CARD` (26): both selectable and unselectable 14-byte
  lists are checked. Opponent-controlled facedown candidate codes are zeroed;
  face-up and own candidate identities remain.

This runs both for the immediate view and for the host's cached prompt copy.
The cache is later returned while a seat is waiting, so storing raw prompt
bytes and sanitizing only the first view would leave a replay/poll privacy
bypass. A native regression confirms the cached prompt remains redacted on
the initial and repeated seat reads. Candidate order is not rewritten at the
native boundary; the seat-aware DuelController shuffles the presented
SELECT_CARD options and keeps the original response-index map private.

### Separate private preflight copy from the redacted seat view

Redaction must not destroy native rule metadata needed to determine whether an
answer is legal. The host therefore retains two distinct prompt copies:
- `prompt_copy`: sanitized per-seat frame, returned by `seat_view` and on
  repeated polls; this is the only prompt buffer that can reach GDScript.
- `prompt_raw_copy`: original native prompt, stored only inside the native
  host and used exclusively by `ocg_seat_check_answer_shape`. It is not
  returned by the view API or exposed through GDExtension bindings.

This matters for `SELECT_COUNTER` (22) and `SELECT_TRIBUTE` (20): the
redacted UI view zeroes opponent-controlled counter/release metadata, but the
engine may permit the answering player to distribute counters or tribute an
opponent's card (e.g. effects that allow opponent cards). Preflight must use
the original per-candidate amounts while the UI continues to see zeroed hidden
metadata. Native host regressions verify that both a legal mixed-seat counter
assignment and selecting an opponent tribute candidate pass preflight without
restoring the hidden values in either the immediate or cached seat view.

### Battle/idle/chain candidate fields and exact sequence

The addressed candidate audit now also covers the three command/chain prompts
whose writers carry card references:
- `MSG_SELECT_BATTLECMD` (10): both chain candidates (19-byte entries) and
  attack candidates (8-byte entries) are scanned. Because these records do not
  include a position bit, opponent-controlled or Deck candidates have their
  code hidden; hidden chain descriptions/client mode are also zeroed.
- `MSG_SELECT_IDLECMD` (11): all six count-prefixed groups are scanned using
  the pinned entry widths `10, 10, 7, 10, 10, 19`. Opponent-controlled and Deck
  candidate codes are hidden; hidden activation descriptions/client mode are
  zeroed.
- `MSG_SELECT_CHAIN` (16): each 23-byte candidate has a loc_info position, so
  opponent-facedown and Deck identities are hidden; associated description and
  client mode are also zeroed for hidden candidates.

The exact sequence field is zeroed in all scanned command/selection candidate
records, even when the card code is legitimately visible. The per-seat display
path therefore does not carry the engine's candidate sequence. Original order,
counts and indexes are retained for response semantics; the controller's
presentation mapping remains private. The native-only raw preflight copy keeps
the original prompt for validating the submitted response.

## Response-shape preflight against the pinned readers

`ocg_seat_check_answer_shape` now follows the response readers in
`edo9300/ygopro-core@e09e644dc833a73aec384355e7d2bc9187c4d329` rather than
assuming a fixed byte count per prompt:
- `SELECT_OPTION` is a 4-byte signed index; `ANNOUNCE_RACE` is an 8-byte
  mask; `ANNOUNCE_ATTRIB` is a 4-byte mask.
- `SELECT_COUNTER` is one signed 16-bit value per candidate, bounded by each
  candidate's available counter count, with the sum exactly equal to the
  requested count.
- `SELECT_CARD`, `SELECT_TRIBUTE` and `SELECT_SUM` accept the core's four
  index encodings (u32 list, u16 list, u8 list, or bitset), validate exact
  lengths, candidate bounds and duplicates, and apply each prompt's own
  cancel/count/release constraints. SELECT_SUM's sum equation remains
  authoritative in the pinned core and is not duplicated by the host.
- `SELECT_UNSELECT_CARD` accepts the exact 4-byte finish/cancel response or
  an 8-byte selection-and-index response. `SORT_CHAIN`/`SORT_CARD` accept
  the one-byte skip value or a complete candidate permutation.
- Place/disfield responses are exact triples with field-zone and duplicate-
  occupancy checks; position answers must be one of the offered POS_* values.
  Boolean and index prompts are bounded against their respective choices.

The native seat tests cover these response forms and rejected counterexamples.
The host still cannot claim transactional engine acceptance: the pinned
`OCG_DuelSetResponse` returns void. This preflight only proves the buffer
matches the prompt's response contract before dispatch.

### Deck identity/order: hidden, except the addressed player's own Deck in two prompts

A player's Deck identity/order is hidden from the other seat, and hidden from
its owner in most prompt families. Two owner decisions define the exceptions:

- An effect-search `SELECT_CARD` (15) prompt shows its eligible candidate
  identities to the addressed player.
- `SELECT_SUM` (23) and `SELECT_UNSELECT_CARD` (26) show the addressed player
  the identities of cards in **its own** Deck, in both of their candidate
  lists (owner decision, 2026-12-30: when an effect makes you pick from your
  own Deck, you see the cards). The sum parameter stays with the identity: it
  is shown when the identity is shown and hidden when it is hidden.

That second exception is scoped to the seat that is reading, not to the card.
A prompt addressed to the opponent that lists those same Deck cards still gets
them zeroed, so nothing here relaxes the seat privacy contract; it decides what
a player may see of their own cards.

Every other family keeps Deck identity hidden:
- `SELECT_EFFECTYN` (12) hides the code when loc_info identifies DECK even
  if the addressed player is the card's controller.
- `SELECT_TRIBUTE` (20) hides opponent-controlled candidates and any candidate
  whose location is DECK, plus its release value.
- `SELECT_COUNTER` (22) hides opponent-controlled candidates and Deck
  candidates, including their counter amount.
- `SORT_CARD` (25) hides all Deck candidate codes regardless of controller,
  including the addressed player's own Deck; the 2026-12-30 decision does not
  touch it. Other opponent-controlled codes are hidden because this writer
  carries no position field.

Native tests cover the owner-visible Deck identity in both lists of SELECT_SUM
and SELECT_UNSELECT_CARD, the same cards redacted when the prompt is addressed
to the other seat, the unchanged SORT_CARD redaction, and the explicit
SELECT_CARD effect-search exception. This preserves response indices and engine
candidate order.

### Effect and position prompts without safe visible identity

Two additional addressed prompts now receive explicit identity handling:

- `MSG_SELECT_EFFECTYN` (12) includes a single code + loc_info + description.
  If its controller differs from the addressed seat and the position is not
  face-up, the code is zeroed; a face-up opponent card remains visible.
- `MSG_SELECT_POSITION` (19) carries a card code and allowed positions but no
  loc_info. The frame cannot prove the card's controller or current visibility,
  so the code is zeroed for both seats while the addressed player still receives
  the legal position mask. This is intentionally conservative rather than
  guessing ownership from the prompt's player byte.

Native tests cover hidden and face-up SELECT_EFFECTYN, plus both-seat
SELECT_POSITION redaction. The position control remains usable because its
response is determined by the permitted position bits, not by the card code.

### Additional addressed candidate redaction

The B1 review was extended to two more candidate-bearing prompt families and a
sort prompt whose writer carries no position field:

- `MSG_SELECT_COUNTER` (22): candidate entries contain code, controller,
  location, sequence and counter amount, but no position. Opponent-controlled
  codes and counter amounts are zeroed conservatively; the owner's candidates
  remain visible.
- `MSG_SELECT_SUM` (23): both mandatory and optional lists are inspected.
  Opponent-controlled facedown entries have both card code and sum parameter
  zeroed; face-up and own candidates retain the fields. Response indexes and
  candidate ordering are unchanged.
- `MSG_SORT_CARD` (25): entries have controller/location/sequence but no
  position, so opponent-controlled card codes are conservatively zeroed.
  `MSG_SORT_CHAIN` (21) remains separate because the chain link is already
  revealed by rule.

Native tests assert the redaction of these extra families and hidden metadata.
As before, a candidate's native index and count are not rewritten, so the
engine still receives the original response index. Unknown families remain
REFUSE.

## Host prompt lifecycle

The host now validates the complete native batch before mutating prompt state. It captures at most one pending prompt per seat from a batch; if the same seat is addressed by multiple prompts in one batch, it refuses the batch rather than overwriting one prompt in its single-frame slot. When both seats receive a prompt in the same batch, each seat can retrieve its own stored frame even while the other seat is waiting. The new `test_host` native harness exercises the two-seat batch, duplicate same-seat refusal, malformed response preservation and the order of native response dispatch versus local prompt consumption.

Important API limitation: the pinned core's `OCG_DuelSetResponse` returns void. The host validates the response shape before dispatch and only then consumes local prompt state, but it cannot claim transactional engine acceptance or distinguish a silent core-side rejection.

## Exact PUBLIC and hand-shuffle frame arithmetic

The strict view checks the type-inclusive frame length before copying any allowlisted public message:

| Type | Writer | Required frame length |
|---|---|---:|
| 1 RETRY | retry sites in `playerop.cpp` | 1 |
| 5 WIN | `processor.cpp:4420-4430`, `:4712-4727` | 3 |
| 32 SHUFFLE_DECK | `field.cpp:990` | 2 |
| 33 SHUFFLE_HAND | `field.cpp:970-975` | (6 + 4n), redacted by owner |
| 40 NEW_TURN | `processor.cpp:3334` | 2 |
| 41 NEW_PHASE | `processor.cpp:2787` and other phase writers | 3 |
| 60 SUMMONING | `operations.cpp:2239` | 15 |
| 61 SUMMONED | `operations.cpp:2309` | 1 |
| 62 SPSUMMONING | `operations.cpp:3143`, `:3360` | 15 |
| 63 SPSUMMONED | `operations.cpp:3223`, `:3454` | 1 |
| 70 CHAINING | `processor.cpp:3700` | 33 |
| 71 CHAINED | `processor.cpp:3893` | 2 |
| 72 CHAIN_SOLVING | `processor.cpp:4113` | 2 |
| 73 CHAIN_SOLVED | `processor.cpp:4279` | 2 |
| 74 CHAIN_END | `processor.cpp:4339` | 1 |
| 75 CHAIN_NEGATED | `operations.cpp:37` | 2 |
| 76 CHAIN_DISABLED | `operations.cpp:59`, `processor.cpp:4176` | 2 |
| 83 BECOME_TARGET | `operations.cpp:93` | (5 + 10n) |
| 91 DAMAGE | `operations.cpp:603` | 6 |
| 93 EQUIP | `card.cpp:1557-1559` | 21 |
| 96 CARD_TARGET | `card.cpp:2351-2352` | 21 |
| 110 ATTACK | `processor.cpp:2118`, `:2886` | 21 |
| 111 BATTLE | `processor.cpp:2444` | 39 |
| 113 DAMAGE_STEP_START | `processor.cpp:2296` | 1 |
| 114 DAMAGE_STEP_END | `processor.cpp:2720` | 1 |

All variable-count arithmetic uses a wider integer type before comparing against the frame length. Player/controller fields are bounded to valid seats; phase values are checked against the pinned core's defined phase constants; location-bearing public frames validate their location/controller fields. The per-seat view refuses the complete batch on the first malformed frame.

## LOCATION field validation

The bridge checks writer-sized frames before redaction. `MSG_POS_CHANGE` (53) requires a controller in 0..1, an MZONE/SZONE location, sequence 0..7, and previous/current positions in the four defined position values. `MSG_SET` (54) requires controller 0..1, MZONE/SZONE, sequence 0..7, and a facedown position. `MSG_CARD_HINT` (160) requires a valid controller, one of the eight defined card locations, and a position mask no wider than the four position bits before the conservative opponent drop is applied. The layouts are grounded in `operations.cpp:5278`, `operations.cpp:2742`, `operations.cpp:2804`, `operations.cpp:2925`, `field.cpp:981`, and `duel.cpp:167`.

## What this slice does and does not give you

Done in the current cutover branch:
- A strict per-seat view that refuses unclassified message types and validates every allowlisted PUBLIC frame shape.
- MSG_SHUFFLE_HAND (33) is redacted by owner: the opponent never receives hand card codes.
- Draw and move identity redaction, with native regression coverage.
- Seat-bound view/answer/query entry points are wired through the GDExtension.
- All 21 addressed prompt message types have exact frame-length/count validation (the nine original checks plus twelve added in the current follow-up).
- Raw `process()`, `respond()` and `query_location(viewer, ...)` are not part of
the production GDScript binding.

Still open:
- Adversarial host prompt-lifecycle tests remain open; exact public-frame shape checks are now implemented but require exact-head CI and independent review.
- The seat API is an accidental-leak/API-misuse guard under the owner's
  trusted-in-process-GDScript decision below. It is not a hostile-script
  authentication boundary.

## Why prompts are addressed rather than redacted

`MSG_HINT` (2) is subtype-aware: `HINT_EVENT` (1), `HINT_SELECTMSG` (3), `HINT_RACE` (6), `HINT_ATTRIB` (7) and `HINT_NUMBER` (9) are routed to their player byte only, after validating the exact 11-byte payload; every other subtype is refused. The pinned writers emit a player id and event/timing number for HINT_EVENT, not a card code. HINT_SELECTMSG is different and must never be public: the pinned core writes card codes into its value at `operations.cpp` 1271, 1287, 2876, 4536, 4932 and 4984 and through `Duel.Hint` at `libduel.cpp:3476`. The ten `playerop.cpp` sites that emit HINT_SELECTMSG write 0 there, so an earlier version of this line cited the wrong file; the conclusion (never public, seat-routed) is unchanged. The three announce answers were added in #156 `7eecb5a`: each is written by `playerop.cpp` at the end of its own processor, addressed to the player who answered, and carries only the value that player was already offered in its own prompt (a race mask, an attribute mask, the chosen number), so routing one reveals nothing that seat did not just choose for itself. HINT_CARD (10), HINT_CODE (8) and HINT_OPSELECTED remain refused, and HINT_CODE is the one that matters: it carries a card code.

Measured, not assumed: a real duel emits exactly these hint subtypes and `MSG_CONFIRM_CARDS`, and nothing else this table refuses. Seeds 11, 22 and 33 emit HINT_EVENT and HINT_SELECTMSG only (11-byte frames), and `MSG_CONFIRM_CARDS` (16-byte frames) appears once the hints pass. Refusing any of them stops every real duel at its first occurrence, which is what the three-seed run reported when only HINT_EVENT was routed. Those three seeds reach no announce prompt, so they say nothing about HINT_RACE, HINT_ATTRIB or HINT_NUMBER; those three are routed on the writer's own account, not on an observed frame, and `tests/ocgduel_prompt_family_probe.gd` is where a duel that does reach an announce prompt reports it.

`MSG_CONFIRM_CARDS` (31) is addressed: `libduel.cpp:891`, `operations.cpp:490` and `operations.cpp:2936` all write the player byte first, and `operations.cpp:491` writes `1 - playerid`, i.e. the opponent of the player who drew is the seat that gets to see those cards. The payload carries card codes, so the frame goes to that seat and to no other.

Every prompt type starts with the player byte of the seat that must answer it,
and the candidate lists inside are that seat's own cards. The opponent is not
entitled to know a prompt exists, let alone what is in it, so the frame is
delivered to the asked seat and omitted from the other seat's view. That also
answers Claude's candidate-order finding: an order that never reaches the
opponent cannot leak deck order to them. A prompt whose player byte is neither 0
nor 1 is malformed rather than guessed at.
- The current seat API accepts seat-selectable calls and exposes the seat token
  accessor to trusted GDScript. This is accepted for the approved in-process
  threat model, not a claim of authentication against hostile scripts.
- Candidate-order shuffling remains a separate hardening item if a future
  untrusted consumer or cross-seat projection is introduced.

## What this surface does and does not defend against

Stated once, plainly, because everything else here can be misread without it.

The owner explicitly approved this threat model on 29 Dec 2026: all GDScript
running in this process is trusted. The seat surface is an API contract intended
to prevent accidental privacy leaks and API misuse by the game's own code. It is
not intended to isolate hostile scripts running in the same process. `seat_view(seat)` returns a
seat-filtered batch, `seat_answer(seat, prompt_id, data)` only accepts an answer
to the prompt that seat was actually handed, and an answer of the wrong shape is
refused before the prompt is spent.

Any GDScript holding the duel object can ask for either seat, and
`seat_token(seat)` exposes the corresponding token. `seat_open(entropy)` also
accepts caller-supplied deterministic entropy. These are not authentication
controls against a hostile in-process script; that threat is explicitly out of
scope under the owner's decision. Native capability isolation, an OS CSPRNG and
full native typed schemas may be considered as future hardening, but are not
blockers for this cutover. Per-seat redaction, fail-closed unknown/malformed
frames, prompt ownership and response-shape validation remain mandatory.

### Payload shapes for the addressed prompts

All addressed prompt types classified below have exact payload-shape checks
derived from the pinned core writers on the current branch. The latest additions
cover SELECT_IDLECMD, SELECT_PLACE/DISFIELD, SORT_CHAIN/SORT_CARD,
SELECT_COUNTER, SELECT_SUM, SELECT_UNSELECT_CARD and all four ANNOUNCE types. The shapes are read off `playerop.cpp` (with the line
in the code) and `duel.cpp:167`, which writes `loc_info` field by field, so it is
10 bytes on the wire and not `sizeof`.

Exact validation now covers all addressed types: `MSG_SELECT_BATTLECMD`,
`MSG_SELECT_IDLECMD`, `MSG_SELECT_EFFECTYN`, `MSG_SELECT_YESNO`,
`MSG_SELECT_OPTION`, `MSG_SELECT_CARD`, `MSG_SELECT_CHAIN`, `MSG_SELECT_PLACE`,
`MSG_SELECT_POSITION`, `MSG_SELECT_TRIBUTE`, `MSG_SORT_CHAIN`,
`MSG_SELECT_COUNTER`, `MSG_SELECT_SUM`, `MSG_SELECT_DISFIELD`, `MSG_SORT_CARD`,
`MSG_SELECT_UNSELECT_CARD`, `MSG_CONFIRM_CARDS`, and `MSG_ANNOUNCE_RACE`,
`MSG_ANNOUNCE_ATTRIB`, `MSG_ANNOUNCE_CARD`, `MSG_ANNOUNCE_NUMBER`.

## Deliberately unreached types

Four classified types are not reached by any deck this build ships. They are
closed on the writer, with unit tests and the red proofs recorded in the PRs
that added them, and their in-play demonstration is a deliberate stopping
point rather than an open gap. The reason is the same for each: producing the
frame needs a seat that plays one specific card line, which proves nothing
about the decks a player is dealt.

| Type | Name | Class | Why nothing reaches it | What would |
|---|---|---|---|---|
| 96 | MSG_CARD_TARGET | PUBLIC, field zones only | Written only by `Card.SetCardTarget` (`libcard.cpp:1021-1025`), the Lua API that creates a card relation. Ordinary targeting goes through `Duel.SelectTarget` and writes MSG_SELECT_CARD (15), which is classified. A trap activation therefore never emits 96 - Trap Hole destroys without a relation. | A deck whose card scripts call `Card.SetCardTarget` (union and relation cards). |
| 132 | MSG_ROCK_PAPER_SCISSORS | PUBLIC, 2-byte frame; addressed prompt | No card in the pool and no deck carries the scripts that emit it. | A card whose script starts the hand game. |
| 133 | MSG_HAND_RES | PUBLIC, 2-byte frame; notification, never answered | Same as 132: nothing in this build emits it. | The same card as 132, at the moment the result is written. |
| 21 | MSG_SORT_CHAIN | ADDRESSED | Every deck tried plays to a result without it: the prompt only exists when the turn player controls two or more triggers that resolve in the same window, and the seat policies used here never keep that board. | Two Sangan controlled by the turn player, with a Dark Hole resolving under that player, so both triggers are that seat's to order. |
| 22 | MSG_SELECT_COUNTER | ADDRESSED | `playerop.cpp:738` answers a lone candidate without writing a message, so the frame only exists when the removal can choose between two or more cards carrying the counter at resolve time. Breaker-only and Breaker-plus-Dishenchanter decks both complete without asking. | A counter removal with two or more candidates at resolve time, for example two Breakers carrying Spell Counters plus a Disenchanter whose effect is actually activated. |

If a shipped deck ever produces one of these, the strict view already accepts
it and the seat already answers it; `native/ocg_bridge/test_audience.c` and
`test_seat.c` are where a regression in either would show.
