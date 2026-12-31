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
- Still fail-closed, with no guessed response: 8, 21-25, 132 and 140-143. None of them is produced by the current deck, and the real-duel test prints a per-family histogram so a new one is named rather than silently refused.
- Public state (`scripts/ocg_duel_status.gd`): LP from `MSG_DAMAGE` (91), `MSG_RECOVER` (92), `MSG_PAY_LPCOST` (100) and `MSG_LPUPDATE` (94); turn and phase from `MSG_NEW_TURN` (40) and `MSG_NEW_PHASE` (41); result from `MSG_WIN` (5).

Seat 1's policy lives in `scripts/duel_opponent.gd`, not in the controller: it takes the first legal action in a fixed preference order and can only name an option id the seat's own prompt offered. The controller still has no opinion about what a good move is, and no connection to the campaign NPC/quest scene yet.

## Response semantics
- The controller encodes only actions actually offered by the current prompt.
- Multi-card selections remain local until a valid submit option is available.
- Host refusal moves the controller to an explicit error state and polling stops. It does not silently retry or guess a replacement answer. The owning duel flow must abort/recreate the duel after an unrecoverable error; `reset()` only clears local controller bookkeeping and is not a native-host reset.
- A successful host dispatch means only that the seat host accepted the shape-checked call and issued the void core response API. It is not proof of transactional engine acceptance. The next engine view determines whether the duel advanced or requested a retry.

## Validation
- `tests/duel_controller_smoke.gd`: prompt decoders (including tribute and refinement), option IDs, multi-card selection, seat owner mismatch, stale/replayed prompt IDs, prompt retry marker, poll gate, malformed/unknown/unsupported states, and absence of packed bytes from UI state.
- `tests/duel_opponent_smoke.gd`: the opponent can only name an option its own prompt offered, and an unhandled family returns a refusal rather than a guess.
- `tests/ocg_duel_status_smoke.gd`: the notification shapes, the LP floor, and the split-delivery regression (two private status readers each see half a duel).
- `tests/duel_controller_ui_smoke.gd`: button rendering and prompt ID binding.
- Run with `godot --headless --path . --script res://tests/duel_controller_smoke.gd` and `godot --headless --path . --script res://tests/duel_controller_ui_smoke.gd`.

## Integration gate
Do not connect this controller to the main Crash Town scene until the extension is loadable from the main project and the seat-surface controller path passes a real GDExtension duel on exact SHA. The older PR #73 raw-API branch is a code donor only; its `process()/respond()` calls are not production-compatible and must not be reintroduced.
