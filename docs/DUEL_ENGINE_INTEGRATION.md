# Offline Duel Engine Integration

## Engine and pinned dependencies
Use Project Ignis `ygopro-core` (ocgcore), not the EDOPro desktop client.
- ocgcore: `edo9300/ygopro-core@e09e644dc833a73aec384355e7d2bc9187c4d329`
- CardScripts: `247f3ba97eb1e163a64d8cb7c45262254b7db6a2`
- BabelCDB: `9dca79decba18fb0cdd1fa036867945b6a5c915e`
- godot-cpp: `27d9dd23c83871e0619fca5dc2cddfbfd69e926a`

The pinned set passed Linux x86_64 native build, nested Godot 4.8 GDExtension build/load, wrapper validation, and real-duel wins. Legacy checks verified 4,058/4,058 passcodes and 3,827/3,827 script-marked card files. These do not prove exhaustive effect execution.

## Architecture
- Godot owns exploration, UI, input, campaign progression, save files, and local opponent orchestration.
- ocgcore owns authoritative duel state, legal actions, card effects, chains, phases, battle, LP, and results.
- Native GDExtension owns the duel handle and seat-scoped calls.
- Convert only sanitized seat-view messages into UI-safe events/options. Never invent a successful action.
- Runtime card DB and Lua scripts stay local/ignored; no network at runtime.

## Current seat API (PR #100 merged)
PR #100 merged as `adefc943b6b8be309059ba56f86282efa09f0ca5`; Issue #83 is closed.

The GDExtension exposes seat-scoped operations including `seat_open`, `seat_view`, `seat_answer`, and `seat_query_location`. Read current `native/ocg_gdextension/src/ocg_duel.cpp` for exact signatures. Production GDScript must not receive raw `process()`, `respond()`, or caller-selected `query_location(viewer,...)`.

`scripts/ocg_duel_session.gd` currently:
- polls via `poll_seat(duel, seat)` / native `seat_view(seat)`;
- answers via `answer(duel, seat, prompt_id, response)` / native `seat_answer(...)`;
- binds an answer to the host-issued prompt ID and reports refusal codes;
- frames each fresh seat-specific batch;
- decodes verified idle/battle prompts 11/10;
- leaves other sanitized seat-view message families opaque pending an exact writer-derived controller handler.

The agreed model trusts all in-process GDScript. This seat boundary reduces accidental cross-seat leaks/API misuse; it is not a hostile-script sandbox. The native core's `OCG_DuelSetResponse` is void. Host-side shape validation/dispatch is not transactional engine acceptance; observe the next engine process result and fail on retry/error.

## The seat-safe controller (merged)

PR #106 merged as `fee27df`; the controller is `scripts/duel_controller.gd` and its contract is `docs/DUEL_CONTROLLER.md`. It uses `OCGDuelSession.poll_seat()/answer()`, host prompt IDs, owner checks, stale/replay refusal, UI-safe projections and SELECT_CARD display shuffle mapping. PR #109 `a90fd8a` added the per-seat audience filtering and the `SELECT_EFFECTYN` bounds fix. PR #73 was closed unmerged: it still relies on the old raw `process()/respond()` path and must not be wired in.

The behavior below is the contract the merged controller implements, and it stays as written:
1. Seat 0 is the human; seat 1 is AI/opponent. Coin toss never swaps identity.
2. Render only a prompt whose owner matches the selected seat.
3. Bind UI choices to the host-issued prompt_id and seat; reject wrong-seat, stale, duplicate, replayed, and no-prompt responses.
4. Preserve the poll gate: no engine advancement while a choice is outstanding.
5. Project only UI-safe fields. No raw byte arrays, other-seat messages, hidden IDs, or hidden references reach UI.
6. Only implement prompt families with proven writer layout and response encoder. Unknown/unverified/malformed families fail closed.
7. Test owner mismatch, wrong seat, stale/replay prompt ID, retry, malformed frames/responses, and every supported encoder.
8. Verify through GDExtension/Godot exact-head runtime; C-only tests or fake drivers do not prove production integration.

## Remaining integration and platform gates
- **Main-project extension load: proven.** #112 `0f64715`, #117 `050a3c3`, #122 `bd9e9e8`. CI stages the built library into the main game project, runs a real import, asserts the descriptor lands in `.godot/extension_list.cfg`, then answers one prompt per seat and plays full duels to `WIN player=` on seeds 11, 22 and 33. #79 was closed unmerged; it reintroduced the raw API.
- **The field is fed by real sanitized engine state.** #118 `117db4b` projects it through viewer seat 0 and #120 `eea6da5` adds Start Duel and the prompt panel, both proven by real-path tests in CI. #128 `f5a6940` adds the rest of the duel: `scripts/duel_opponent.gd` drives seat 1 through the same controller, and `scripts/ocg_duel_status.gd` reads LP, turn, phase and the winner from the engine's public notifications, so a duel plays to a result. What the field still lacks is mission return and save.
- PR #91 mission flow still uses a fake driver and is not wired from the production NPC/scene.
- Windows: the extension cross-compiles for x86_64 (#80 `344b78d`) and a real Windows machine run on 2026-12-28 registered it, opened a duel, decoded a prompt and had a response accepted. The exported game, a full duel and any UI on Windows are unproven, and the demo artifact carries no DLL.

## Hidden opponent records: what the code enforces

A hidden opponent card is not merely stripped of its code; the surviving record is a fixed shape, and both the native sanitizer and the GDScript decoder enforce it.

- **Native sanitizer** (`native/ocg_bridge/ocg_bridge.c`). The query is forced to request `QUERY_POSITION | QUERY_IS_PUBLIC` (line 369). For a card whose viewer is not the owner and which is not public, the copy loop keeps only fields whose flag is `QUERY_POSITION`, `QUERY_IS_PUBLIC` or `QUERY_END` (line 325) and drops code, stats, counters, targets, overlays and owner. A field length that runs past the buffer returns 0 (line 298), and a card record with no `QUERY_END` returns 0 (line 307), so a malformed batch fails the whole query rather than yielding a partial card.
- **Decoder** (`scripts/ocg_location_decoder.gd`). An unrecognised field id (line 127), a payload size that does not match the field (line 129), a repeated field id (line 134), too many fields (line 137), a missing `QUERY_END` (line 158) and a missing `QUERY_POSITION` or `QUERY_IS_PUBLIC` (line 160) are each an explicit failure. `QUERY_IS_PUBLIC` must be 0 or 1 (line 143). A hidden opponent card that still carries any field beyond position and public state is rejected with "Hidden opponent card contains private fields after seat redaction" (lines 166-167).

So the shape of a hidden MZONE record is position, public state and the terminator, and every deviation fails closed rather than degrading to a partially-identified card.

- **The full-duel driver proves it happens for real** (`tests/ocgduel_full_duel_in_project.gd`). Seat 1 prefers a legal Monster Set, MSET command type 3, index 0, whenever the opponent MZONE holds cards and no hidden card has been seen yet (lines 307 and 328-334). The driver then queries seat 0's view of seat 1's MZONE and requires a facedown hidden record (`query_has_facedown_hidden_card`, line 195). It exits 10 if the opponent MZONE never populates and 11 if no hidden facedown card was ever exercised (lines 664 and 668), so a duel that never reaches the case fails instead of passing quietly.

## Prompt identity and retry

The per-seat prompt counter, the `(seat, prompt_id)` comparison key and the rule that `MSG_RETRY` reopens the same prompt without allocating a new id are documented once, in `docs/duel/SEAT_HOST_DESIGN.md` (the section on `MSG_RETRY` having no seat) and `docs/DUEL_CONTROLLER.md` (the binding and refusal rules). This document does not repeat them; read those two before changing prompt handling.

## Offline opponent
ocgcore is the rules engine, not a complete AI opponent. Start a deterministic local decision layer only after legal seat prompts/responses are integrated. Progress from valid-response baseline to phase-aware, chain/battle, then deck/NPC personalities.

## Licensing and provenance
ocgcore upstream is AGPL-3.0-or-later. Preserve notices and provenance. Public repo visibility and fan-project status do not grant rights to redistribute protected card art, scripts, audio, or database binaries.
