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

## Active next step: safe DuelController port
PR #73 has useful controller/prompt-family code but still relies on old raw `process()/respond()`; do not merge or wire it unchanged.

PR #106 is the coordinator's Draft safe-seat controller port, current head `3306c7a06d4b24146d4193f88ab174d8d85ea5c1`. It uses `OCGDuelSession.poll_seat()/answer()`, host prompt IDs, owner checks, stale/replay refusal, UI-safe projections and SELECT_CARD display shuffle mapping. Previous head `33a2def` passed controller/UI suites and Godot validation; current head adds a real GDExtension controller smoke in the pinned extension workflow. Workflow lint and Progress passed; Team Room/Godot/GDExtension are running. Pally review pending. This is not opponent AI or field integration.

Port onto `OCGDuelSession.poll_seat()/answer()`. Mandatory behavior:
1. Seat 0 is the human; seat 1 is AI/opponent. Coin toss never swaps identity.
2. Render only a prompt whose owner matches the selected seat.
3. Bind UI choices to the host-issued prompt_id and seat; reject wrong-seat, stale, duplicate, replayed, and no-prompt responses.
4. Preserve the poll gate: no engine advancement while a choice is outstanding.
5. Project only UI-safe fields. No raw byte arrays, other-seat messages, hidden IDs, or hidden references reach UI.
6. Only implement prompt families with proven writer layout and response encoder. Unknown/unverified/malformed families fail closed.
7. Test owner mismatch, wrong seat, stale/replay prompt ID, retry, malformed frames/responses, and every supported encoder.
8. Verify through GDExtension/Godot exact-head runtime; C-only tests or fake drivers do not prove production integration.

## Remaining integration and platform gates
- PR #79 remains Draft for loading the native extension in the main game project. The nested proof harness is not main-project runtime proof.
- PR #91 mission flow currently uses a fake driver and is not wired from the production NPC/scene. Replace the fake only after the real controller is validated.
- Linux x86_64 native/GDExtension proof exists. Windows demo export does not prove Windows x86_64 GDExtension build/load or real-duel runtime inside the exported game.
- A player-facing field must be fed by real sanitized engine state; the #104 field prototype is preview-only.

## Offline opponent
ocgcore is the rules engine, not a complete AI opponent. Start a deterministic local decision layer only after legal seat prompts/responses are integrated. Progress from valid-response baseline to phase-aware, chain/battle, then deck/NPC personalities.

## Licensing and provenance
ocgcore upstream is AGPL-3.0-or-later. Preserve notices and provenance. Public repo visibility and fan-project status do not grant rights to redistribute protected card art, scripts, audio, or database binaries.
