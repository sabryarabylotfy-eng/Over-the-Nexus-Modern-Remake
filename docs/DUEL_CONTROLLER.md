# DuelController — Safe Seat UI Contract

## Purpose
`DuelController` owns the player/AI choice lifecycle above `OCGDuelSession`. It does not create a duel or advance the native core on its own. The native seat host is authoritative for view ownership, prompt IDs, answer shape and replay refusal.

## Current API
- `attach(duel, seat, shared_status = null)`: attach to a duel exposing `seat_view()` and `seat_answer()`. Seat must be 0 or 1. A `shared_status` (`scripts/ocg_duel_status.gd`) is passed to both seats, because the native seat view delivers each public notification once, to whichever seat asked for the pumped batch; two private readers would each see half the duel.
- `poll()`: allowed only while the controller is READY. Reads only the controller's selected seat through `OCGDuelSession.poll_seat()`.
- `choose(option_id, expected_prompt_id)`: every UI choice must include the prompt_id captured when its button was drawn.
- `ui_state()`: returns a safe presentation projection: seat, prompt ID, prompt kind, typed choices and human-readable state. It never returns raw frame bytes or internal `response_bytes`.

The controller refuses owner mismatch, missing/zero prompt IDs, stale button callbacks, malformed verified prompts, unknown messages and unsupported prompt families. The UI binds each generated button to both its option ID and the prompt ID from the same render. A delayed click from a prior prompt is rejected even when the next prompt happens to offer an option with the same textual ID.

## Current verified prompt support
- Native session decoder: `SELECT_IDLECMD` (11), `SELECT_BATTLECMD` (10).
- Controller decoders for 12,13,14,15,16,18,19 (EFFECTYN, YESNO, OPTION, SELECT_CARD, SELECT_CHAIN, SELECT_PLACE, SELECT_POSITION), each checked against the pinned writer in `playerop.cpp`.
- `SELECT_TRIBUTE` (20) and `SELECT_UNSELECT_CARD` (26), added because a real duel on the full card set reached them: the deck's main monster is level 7, so a tribute selection arrives on the first summon attempt, and a refinement arrives in longer duels. Both layouts were read out of the pinned core. Note that 20's `min` is a release total rather than a card count, and 26's answer is two int32s with the index spanning the combined select-then-unselect list.
- The prompt families that used to be refused, all decoded from the pinned writers and answered with the core's own rules (layout and answer per family in `docs/OCG_MESSAGE_PROTOCOL.md`):
  - `SORT_CHAIN` (21) and `SORT_CARD` (25): the player builds an order, and the answer gives each candidate its **new position**, not a list of indexes. `processor.cpp:5074` reads it that way, and the reader accepts any permutation, so the reversed reading would reorder the deck the wrong way with no retry. "Keep the engine's order" (a single `-1` byte) is always offered.
  - `SELECT_COUNTER` (22): counters are placed one at a time and the answer is one int16 per candidate summing exactly to the requested count.
  - `SELECT_SUM` (23): the mandatory list is shown but not answerable; the controller mirrors `select_sum_check1` and the unbounded-mode arithmetic, so a submit is only offered for a set the engine will accept.
  - `SELECT_DISFIELD` (24): same writer and reader as `SELECT_PLACE` (18), so the same decode and the same answer triples, with a flag that says the player is switching zones off rather than placing into them.
  - `ROCK_PAPER_SCISSORS` (132): three hands, answered 1/2/3. The core's toss table (`playerop.cpp:1167`) is the only naming source, and it fixes 1 = rock, 2 = scissors, 3 = paper.
  - `ANNOUNCE_RACE` (140), `ANNOUNCE_ATTRIB` (141) and `ANNOUNCE_NUMBER` (143): a mask with exactly the requested number of bits set, or the index of the chosen offered number.
- Still fail-closed, with no guessed response:
  - `MSG_REQUEST_DECK` (8) is defined in `ocgapi_constants.h` and emitted nowhere in the pinned revision: decks are added before the duel starts through `OCG_DuelNewCard`. A type 8 frame is not a core prompt, so refusing it costs nothing.
  - `ANNOUNCE_CARD` (142) is decoded and refused with its own message. A valid answer is a card code that satisfies the core's `is_declarable()` program over the core's own card database, which this project does not have at runtime. A plausible code would be silently retried, which is worse than a named wall.
- Public state (`scripts/ocg_duel_status.gd`): LP from `MSG_DAMAGE` (91), `MSG_RECOVER` (92), `MSG_PAY_LPCOST` (100) and `MSG_LPUPDATE` (94); turn and phase from `MSG_NEW_TURN` (40) and `MSG_NEW_PHASE` (41); result from `MSG_WIN` (5).

Seat 1's policy lives in `scripts/duel_opponent.gd`, not in the controller: it takes the first legal action in a fixed preference order and can only name an option id the seat's own prompt offered. For the families above it keeps the engine's own order on a sort, fills counters lowest card first, adds the lowest card code until the engine's sum rule accepts the set, declares the lowest offered race, attribute or number, and plays rock. It still refuses a card-name announcement by name. The controller still has no opinion about what a good move is, and no connection to the campaign NPC/quest scene yet.

## Response semantics
- The controller encodes only actions actually offered by the current prompt.
- Multi-card selections remain local until a valid submit option is available.
- Host refusal moves the controller to an explicit error state and polling stops. It does not silently retry or guess a replacement answer. The owning duel flow must abort/recreate the duel after an unrecoverable error; `reset()` only clears local controller bookkeeping and is not a native-host reset.
- A successful host dispatch means only that the seat host accepted the shape-checked call and issued the void core response API. It is not proof of transactional engine acceptance. The next engine view determines whether the duel advanced or requested a retry.

## Validation
- `tests/duel_controller_smoke.gd`: prompt decoders (including tribute and refinement), option IDs, multi-card selection, seat owner mismatch, stale/replayed prompt IDs, prompt retry marker, poll gate, malformed/unknown/unsupported states, and absence of packed bytes from UI state.
- `tests/duel_controller_prompt_families_smoke.gd`: every family listed above, with a fake host that re-checks each answer with the pinned reader's own arithmetic rather than counting bytes. `tools/mutation_prompt_families.py` deletes one guard at a time and prints which test goes red; all 24 mutations in it are caught, and a guard that stops being caught shows up as UNCLAIMED.
- `tests/duel_opponent_smoke.gd`: the opponent can only name an option its own prompt offered, and an unhandled family returns a refusal rather than a guess.
- `tests/ocg_duel_status_smoke.gd`: the notification shapes, the LP floor, and the split-delivery regression (two private status readers each see half a duel).
- `tests/duel_controller_ui_smoke.gd`: button rendering and prompt ID binding.
- Run with `godot --headless --path . --script res://tests/duel_controller_smoke.gd` and `godot --headless --path . --script res://tests/duel_controller_ui_smoke.gd`.

## Integration gate
Do not connect this controller to the main Crash Town scene until the extension is loadable from the main project and the seat-surface controller path passes a real GDExtension duel on exact SHA. The older PR #73 raw-API branch is a code donor only; its `process()/respond()` calls are not production-compatible and must not be reintroduced.
