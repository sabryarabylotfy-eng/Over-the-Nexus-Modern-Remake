# DuelController — Safe Seat UI Contract

## Purpose
`DuelController` owns the player/AI choice lifecycle above `OCGDuelSession`. It does not create a duel or advance the native core on its own. The native seat host is authoritative for view ownership, prompt IDs, answer shape and replay refusal.

## Current API
- `attach(duel, seat)`: attach to a duel exposing `seat_view()` and `seat_answer()`. Seat must be 0 or 1.
- `poll()`: allowed only while the controller is READY. Reads only the controller's selected seat through `OCGDuelSession.poll_seat()`.
- `choose(option_id, expected_prompt_id)`: every UI choice must include the prompt_id captured when its button was drawn.
- `ui_state()`: returns a safe presentation projection: seat, prompt ID, prompt kind, typed choices and human-readable state. It never returns raw frame bytes or internal `response_bytes`.

The controller refuses owner mismatch, missing/zero prompt IDs, stale button callbacks, malformed verified prompts, unknown messages and unsupported prompt families. The UI binds each generated button to both its option ID and the prompt ID from the same render. A delayed click from a prior prompt is rejected even when the next prompt happens to offer an option with the same textual ID.

## Current verified prompt support
- Native session decoder: `SELECT_IDLECMD` (11), `SELECT_BATTLECMD` (10).
- Controller donor decoders retained for 12,13,14,15,16,18,19 (EFFECTYN, YESNO, OPTION, SELECT_CARD, SELECT_CHAIN, SELECT_PLACE, SELECT_POSITION). These must continue to be checked against the pinned writer and actual seat-filtered messages before being advertised as production-complete.
- Unsupported families are fail-closed; there is no guessed response for tribute, sum, sort, select-unselect or other unverified messages.

This initial controller does not yet implement a separate offline AI policy for seat 1 or connect to the campaign NPC/quest scene. Seat 0 remains the human and seat 1 the opponent; coin toss only determines the first player.

## Response semantics
- The controller encodes only actions actually offered by the current prompt.
- Multi-card selections remain local until a valid submit option is available.
- Host refusal moves the controller to an explicit error state.
- A successful host dispatch means only that the seat host accepted the shape-checked call and issued the void core response API. It is not proof of transactional engine acceptance. The next engine view determines whether the duel advanced or requested a retry.

## Validation
- `tests/duel_controller_smoke.gd`: prompt decoders, option IDs, multi-card selection, seat owner mismatch, stale/replayed prompt IDs, prompt retry marker, poll gate, malformed/unknown/unsupported states, and absence of packed bytes from UI state.
- `tests/duel_controller_ui_smoke.gd`: button rendering and prompt ID binding.
- Run with `godot --headless --path . --script res://tests/duel_controller_smoke.gd` and `godot --headless --path . --script res://tests/duel_controller_ui_smoke.gd`.
- `tests/duel_opponent_select_smoke.gd`: the opponent policy's card-selection branch. It chooses cards until the engine's minimum is met and then submits, because answering with a card id for ever is a toggle loop, not a decision.
- `native/ocg_bridge/test_host.c`: the seat host refuses a view that carries a prompt with no prompt id (`OCG_SEAT_UNBOUND_PROMPT`), counts it, and takes the frame off the queue instead of handing it over twice.

## Integration gate
Do not connect this controller to the main Crash Town scene until the extension is loadable from the main project and the seat-surface controller path passes a real GDExtension duel on exact SHA. The older PR #73 raw-API branch is a code donor only; its `process()/respond()` calls are not production-compatible and must not be reintroduced.

- `docs/duel/PITFALLS.md`: the traps in the duel path, with how each one bites and what catches it.
