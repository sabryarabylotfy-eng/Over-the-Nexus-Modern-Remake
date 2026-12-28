# Duel controller boundary

`DuelController` (`scripts/duel_controller.gd`) is the protocol interaction
boundary between the OCG session adapter from #69 and a future player-facing
flow. It currently handles nine verified prompt families (10, 11, 12, 13, 14,
15, 16, 18 and 19) and refuses other response-bearing prompts explicitly.

**This is not a complete playable duel UI.** Several core prompt families remain
unsupported, the controller is not wired into the main gameplay flow, and no
AI opponent is included.

Layers, bottom to top:

1. `OCGDuel` (native GDExtension) exposes `process()` and `respond()`.
2. `OCGMessageStream` frames each batch. `OCGPromptDecoder` decodes verified
   type 10/11 prompts. `OCGDuelSession` exposes both and encodes verified menu
   responses.
3. `DuelController` turns session events into an explicit UI state and is the
   only place that may submit a response.
4. `DuelControllerUI` (`scripts/duel_controller_ui.gd`,
   `scenes/duel/duel_controller_ui.tscn`) renders that state and nothing else.

The presentation prototype in `scripts/duel_prototype.gd` stays separate. Its
demo summon and phase buttons are presentation only and are not engine actions;
this controller does not touch it and does not reuse its state.

## GDExtension surface this layer calls

From `native/ocg_gdextension/src/ocg_duel.cpp` `_bind_methods()` on the pinned
revision `60228b6ab81b255f49f2b5e3222ae19a724f1b83`:

| Method | Signature | Used here |
| --- | --- | --- |
| `open` | `bool open(int seed, String scripts_dir, String cards_bin)` | no, the caller opens the duel |
| `add_deck` | `bool add_deck(int team, PackedInt32Array deck)` | no, the caller builds decks |
| `start` | `void start()` | no, the caller starts the duel |
| `process` | `PackedByteArray process()` | yes, through `OCGDuelSession.poll()` |
| `respond` | `void respond(PackedByteArray data)` | yes, and only from `choose()` |
| `script_misses` | `int64_t script_misses()` | no |
| `missing_cards` | `int64_t missing_cards()` | no |
| `last_error` | `String last_error()` | no |

`process()` returns the whole message batch for one core process cycle: the
bridge calls `OCG_DuelProcess` (which clears the core buffer) and then exactly
one `OCG_DuelGetMessage`, and copies the bytes. Reading is not draining, an
unread batch is lost at the next process call, and a batch may hold more than
one message. `docs/OCG_MESSAGE_PROTOCOL.md` carries the measurement.

## Response contract

The response is prompt-family-specific and was checked against the pinned
`playerop.cpp` implementation:

- Idle/battle menus (10/11): four-byte little-endian signed `int32`, packed as
  `kind | (index << 16)` by `OCGDuelSession`.
- Chain, effect-yes/no, yes/no, option and position (12/13/14/16/19):
  four-byte little-endian signed `int32` with the verified value/index.
- Card selection (15): type 0 with a `uint32` count followed by that many
  32-bit candidate indices; the optional cancel response is a four-byte
  `int32 -1`. Multi-card selections are staged as UI toggles and submitted
  only after the engine's minimum/maximum range is satisfied.
- Single-place selection (18): one three-byte player/location/sequence tuple.

The controller submits only responses built for the active option. It does
not guess response layouts for unsupported prompt families.

## States

| State | Meaning | UI may show actions |
| --- | --- | --- |
| `unavailable` | no duel is attached, or the attached object lacks `process()`/`respond()` | no |
| `ready` | attached, engine state read, no choice requested | no |
| `awaiting_choice` | one of the nine verified prompt families is on screen | yes, exactly the enumerated options |
| `unsupported` | the engine is waiting on a prompt type this layer has no verified layout for, or sent an unrecognised message type | no |
| `ended` | `MSG_WIN` was seen | no |
| `error` | the session rejected a batch, for example a malformed verified prompt | no |

## Option ids

Every option the UI can submit carries an id the controller built for the
prompt currently on screen:

- `idle:summon:0`, `idle:special_summon:0`, `idle:reposition:0`,
  `idle:set_monster:0`, `idle:set_spell_trap:0`, `idle:activate:0`
- `idle:to_battle:0`, `idle:to_end:0`, `idle:shuffle:0`
- `battle:activate:0`, `battle:attack:0`, `battle:to_main2:0`, `battle:to_end:0`
- `chain:activate:0`, `chain:pass`
- `yesno:yes`, `yesno:no`
- `effectyn:yes`, `effectyn:no`
- `option:select:0`
- `select_card:0`, `select_card:submit`, `select_card:cancel` (submit is
  available only after the selected count reaches the prompt's minimum)
- `place:0_mzone_1`, `place:0_szone_7`, `place:1_mzone_0` (player, zone kind, sequence)
- `position:faceup_attack`, `position:facedown_attack`, `position:faceup_defense`, `position:facedown_defense`

The phase, end-phase, shuffle, Main Phase 2 and attack ids exist only when the
prompt's own flags and lists offer them. `choose()` rejects any id that is not
in the current prompt's index, rejects an index outside the offered list, and
clears the prompt after a successful submit so the same prompt cannot be
answered twice. A UI therefore cannot display an action the engine did not
offer, and cannot submit one either.

Entry payloads are decoded only to the extent the pinned core's writer in
`playerop.cpp` defines them: a 32-bit card code, controller, location, and a
sequence that is 32-bit except in the 7-byte reposition list and the 8-byte
attack list, where it is one byte. Chains also carry the effect description and
client mode. Nothing is resolved into a card identity or a rules claim.

## Unsupported prompts

These message types make the engine wait for a response and have no verified
layout or encoder in this layer: 8, 20, 21, 22, 23, 24, 25, 26,
132, 140, 141, 142, 143. Any of them produces `unsupported` with the type
number in the message, no options, and no submission.

Any message type outside both the verified prompts and the known
non-interactive set from `ocgapi_constants.h` also produces `unsupported`
rather than being ignored, so an unknown message cannot leave the controller
looking ready while the engine waits.


## Verified prompt families beyond idle and battle

Seven more families are decoded here rather than in `OCGPromptDecoder`, which
stays limited to types 10 and 11. Each arrives as a raw message event from the
session and is decoded from its body, which excludes the leading type byte.

**`MSG_SELECT_CHAIN` (16), kind `chain`.** Body: player id, `spe_count`,
`forced`, one `uint32` hint timing per player, a `uint32` entry count, then that
many entries. Each entry is **23 bytes**: a `uint32` card code, a `loc_info`
(controller, location, `uint32` sequence, `uint32` position), a `uint64`
description, and the client-mode byte. This is not the 19-byte chain entry used
by the idle and battle prompts: `playerop.cpp` writes those field by field,
while this one writes `get_info_location()`, whose writer emits four fields.
The response is a `int32` entry index, or `-1` to pass, and `-1` is accepted
only when the prompt is not forced.

**`MSG_SELECT_EFFECTYN` (12), kind `effectyn`.** Body: player id, card code,
the card's `loc_info` and a `uint64` description, 23 bytes in all. The response
is the same 1 or 0 as a plain yes/no prompt.

**`MSG_SELECT_YESNO` (13), kind `yesno`.** Body: player id and a `uint64`
description. Response: `int32` 1 or 0.

**`MSG_SELECT_OPTION` (14), kind `option`.** Body: player id, a one-byte count,
then that many `uint64` descriptions. Response: `int32` index inside the count.

**`MSG_SELECT_CARD` (15), kind `select_card`.** Body: player id, a cancelable
byte, a minimum, a maximum, a `uint32` entry count, then that many entries of a
card code and a `loc_info`, 14 bytes each. The response is the core's card
selection grammar: an `int32` selection type, then for types 0, 1 and 2 a
`uint32` count followed by indices in 32, 16 or 8 bits, or for type 3 a bitmask
starting at bit 32. A `-1` type cancels and is accepted only when the prompt is
cancelable. For a single-card prompt, choosing a candidate sends type 0 with
count 1 and its 32-bit index. When the maximum is greater than one, candidate
options are selection toggles: the controller tracks selected indices, exposes
the selected list only to the owning seat, refuses selections above the maximum,
and exposes `select_card:submit` only when the minimum/maximum range is met.
The pending selection and its indices are projected only to the prompt-owning seat; the other seat receives no candidate options, selection state, or input authority. Submission sends type 0, the selected count, and each 32-bit index. A malformed
range (`max < 1` or `min > max`) becomes `unsupported`; no partial response
is submitted. The optional cancel action is offered only when the prompt is
cancelable.

**`MSG_SELECT_PLACE` (18), kind `place`.** Body: player id, a one-byte
placement count, and a `uint32` zone mask. The mask uses bits 0-7 for the
prompting player's monster zones, 8-15 for their spell and trap zones, and the
same two ranges again at +16 for the other player. The response is not an
integer: it is `count` three-byte triples of player, location and sequence, and
the core rejects a triple that is out of range, names a zone that is not a
monster or spell/trap zone, or repeats a zone already set in the mask. This
controller answers single-placement prompts only. A prompt asking for more than
one placement becomes `unsupported` with the count in the message rather than a
partial selection.

**`MSG_SELECT_POSITION` (19), kind `position`.** Body: player id, `uint32` card
code, one position bit mask byte. Response: `int32` with exactly one of
`0x1`, `0x2`, `0x4`, `0x8`, and only a bit the mask offers.

Every decoder rejects a body whose length does not match the verified layout
exactly, and a rejected body becomes `error` with no options and no submission
rather than a partial prompt.

`MSG_SELECT_TRIBUTE` (20), `MSG_SELECT_SUM` (23), `MSG_SORT_CARD` (25) and
`MSG_SELECT_UNSELECT_CARD` (26) are still unsupported. They share the card
selection grammar but add their own rules: tribute counts by release parameter
rather than by card, sum selection adds an accumulator, sorting needs a
permutation of every card, and the select/unselect pair answers a two-stage
question. Each needs its own verification before it is answered here.

## Lifecycle rules the caller must follow

- Call `poll()` only while the controller is `ready`. While it is
  `awaiting_choice`, `unsupported`, `error` or `ended`, repeated calls are
  pure state reads and must not advance the core. An extra
  `OCG_DuelProcess()` while the core awaits a response can consume its default
  response (including an implicit pass on an optional chain).
- After `choose()` successfully submits a response, the controller returns to
  `ready`; then the caller may poll for the next engine batch.
- `MSG_RETRY` is surfaced as an explicit error because the core rejected the
  prior response and is waiting for a replacement. This controller does not
  reconstruct a prompt or invent a replacement response.
- Submit only through `choose()`. Do not call `respond()` directly while a
  controller owns the duel.

## Fixed seat ownership and coin toss

`scripts/duel_seat_router.gd` defines the fixed 1v1 ownership policy:

- Engine player/seat **0 is always the human user**.
- Engine player/seat **1 is always the opponent** (future offline AI).
- The opening coin toss changes **who takes the first turn only**. It never
  swaps seat identity or ownership. The OCG core remains authoritative for
  turn order; the seat router does not simulate or override the coin toss.

`DuelController` enforces prompt ownership at its own API boundary, not
only in the UI:

- `ui_state(viewer_seat)` returns prompt/options/flags only when that viewer
  owns the active prompt. The other seat sees only a generic
  `opponent_turn` marker. Invalid viewer ids receive no prompt or options.
- Status messages are scoped to the seat that owns the current/most recent prompt; the other seat receives generic text, so submitted option ids and prompt-specific status do not cross seats. Invalid viewers receive neither a prompt marker nor a player id.
- `option_ids(viewer_seat)` follows the same ownership check.
- `choose()` is permanently bound to human seat 0.
  `choose_for_seat(seat, option_id)` accepts only the seat that owns the
  current engine prompt. The future AI must use seat 1 explicitly.
- Raw OCG events are omitted from every viewer state until a writer-by-writer
  audience/privacy filter is implemented and audited.
- `SELECT_CARD` candidate card codes are redacted from both the prompt payload
  and viewer options. Only the 10-byte `loc_info` is retained for presentation.
  The response is index-based, so removing the code does not alter response bytes.

The controller's internal event batch is not a safe AI input. Claude's
2026-12-28 audit identified potential cross-seat data in raw OCG messages and
candidate codes in selection prompts. The separate location-query sanitizer
does not protect these raw message payloads. No AI or raw-message consumer may
be connected until the pinned-core message writers have been audited and a
fail-closed audience filter with hidden-information metamorphic tests exists.

This is only the ownership and initial data-minimization gate. The opponent AI
is not connected yet, and there is no complete playable duel flow.

## Tests

- `tests/duel_controller_smoke.gd` covers the unavailable, ready,
  awaiting-choice, unsupported, ended and error paths against a fake duel:
  option enumeration from real frame layouts for all nine verified families,
  refusal of unoffered ids and out-of-range indexes, one submission per prompt,
  empty batches, malformed and truncated prompts, a forced chain with no pass
  option, unverified prompt types, unknown message types, and the win path, repeated-poll
  safety, sticky unsupported/error states, and explicit `MSG_RETRY` handling.
  Assertion totals are emitted by the test run; a failed script preload exits non-zero before any test can report a false green.
- `tests/duel_controller_ui_smoke.gd` covers the scene: malformed/null prompt
  values fail closed without a script error, one button per
  seat-0 controller option id, sanitized opponent-turn presentation with no
  seat-1 payload/buttons, and no buttons for unsupported, unavailable or empty
  states.
- The controller suite also checks viewer ownership, hidden prompt suppression,
  raw-event omission, invalid viewer rejection, and SELECT_CARD candidate-code
  redaction. These tests require a fresh Godot 4.8 run on the current PR head.
- `tests/duel_seat_router_smoke.gd` covers fixed seat ownership and fail-closed
  handling of missing, malformed and unknown player ids.

The controller, UI and seat-router suites run headless in the `Godot validation` workflow. The real-extension controller smoke runs only after the native `.so` is built and loaded in the `GDExtension` workflow.
