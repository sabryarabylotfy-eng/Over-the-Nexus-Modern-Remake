# Duel controller boundary

`DuelController` (`scripts/duel_controller.gd`) is the layer between the OCG
session adapter that #69 added and any player-facing UI. It owns the interaction
lifecycle, renders exactly two prompt types, and refuses everything else out
loud.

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
| `add_deck` | `bool add_deck(int team, PackedInt64Array deck)` | no, the caller builds decks |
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

The controller submits only the four-byte menu response that
`OCGDuelSession` encodes: a little-endian signed `int32` of
`kind | (index << 16)`, which the pinned core reads with
`returns.at<int32_t>(0)` in `field::process(SelectIdleCmd)` and
`field::process(SelectBattleCmd)` (`playerop.cpp`). No other response family is
encoded, and the controller never calls `respond()` with bytes it did not
receive from the session encoder.

## States

| State | Meaning | UI may show actions |
| --- | --- | --- |
| `unavailable` | no duel is attached, or the attached object lacks `process()`/`respond()` | no |
| `ready` | attached, engine state read, no choice requested | no |
| `awaiting_choice` | a verified type 10/11 prompt is on screen | yes, exactly the enumerated options |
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
- `select_card:0`, `select_card:submit`, `select_card:cancel`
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

Four more families are decoded here rather than in `OCGPromptDecoder`, which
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
cancelable.

A prompt that accepts exactly one card is answered in one step: choosing a card
submits type 0 with that single index. A prompt that accepts more than one card
switches to an accumulating selection: each card toggles in or out without
submitting anything, `select_card:submit` appears only once the selection is
inside the engine's range, and submitting sends type 0 with the whole list of
indices in the order they were chosen. A card beyond the maximum is refused
without disturbing the selection, and a range the engine cannot satisfy (a
minimum above the maximum, or a maximum of zero) becomes `unsupported`.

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

- Poll once per engine step, and only from `ready`. `OCG_DuelProcess` is not a
  read: called while the engine is waiting on a prompt it consumes the core's
  default response for that prompt and can advance the duel without the player
  choosing. So `poll()` calls `process()` only in the `ready` state; in
  `awaiting_choice`, `unsupported`, `ended`, `error` and `unavailable` it
  returns the current view untouched.
- A poll in `ready` that comes back with an empty batch keeps the state and
  does not invent a prompt.
- Submit only through `choose()`. Do not call `respond()` directly while a
  controller owns the duel.

## Tests

- `tests/duel_controller_smoke.gd` covers the unavailable, ready,
  awaiting-choice, unsupported, ended and error paths against a fake duel:
  option enumeration from real frame layouts for all nine verified families,
  refusal of unoffered ids and out-of-range indexes, one submission per prompt,
  empty batches, malformed and truncated prompts, a forced chain with no pass
  option, unverified prompt types, unknown message types, and the win path.
  143 assertions, including the accumulating multi-card selection (toggling,
  the submit threshold, the maximum refusal, the encoded index list) and the
  poll gate (a pending prompt, an unsupported prompt and a finished duel all
  leave `process()` uncalled).
- `tests/duel_controller_ui_smoke.gd` covers the scene: one button per
  controller option id, and no buttons for unsupported, unavailable or empty
  states.

Both run headless in the `Godot validation` workflow.
