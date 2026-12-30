# Offline Duel Engine Integration

## Authoritative checkpoint override — 2026-12-30 14:05Z

This block supersedes older PR/head/status summaries below. Always verify the live PR head and exact-head CI before acting.

- **PR #117** (branch `claude/pr112-full-duel-test`) current head: `8fe9dd3d08a48bc2b1a29d112b45aa39ce4a1e84`, Draft. The prior exact head `5179729` passed all four workflows and full-duel seeds 11/22/33, but only proved a populated opponent MZONE. The later telemetry head `259127c` showed no facedown/non-public MZONE card on any seed. Current test driver explicitly prefers a legal seat-1 Monster Set (MSET type 3, index 0), then requires a genuinely facedown opponent MZONE record: POSITION has a POS_FACEDOWN bit (0x02/0x08), IS_PUBLIC=false, CODE absent. Hidden records must contain only POSITION, IS_PUBLIC and QUERY_END; duplicate fields, malformed lengths and extra private metadata fail closed. The test exits 10 if opponent MZONE stays empty, 11 if no facedown hidden card is exercised. Exact-head CI run `52763675180` passed; all four workflows are green. Full-duel seeds 11/22/33 each exited 0 and reported `opponent_mzone_facedown_card_seen=true`; own draws retained codes, opponent draws had zero codes, replay was refused, and each duel produced a winner. Pally independent review remains pending.* Pally exact-head review is pending.
- **PR #114** (`chatgpt/live-field-query-decoder`) current head: `9a8f965dcb15a334d7d6426aa72f42d4d8cec798`, Draft, exact CI **4/4 PASS**. It adds a pre-query policy denying QUERY_CODE for Deck locations (owner or opponent), strict position-bit validation in location context, and overlay sequence handling so overlay loc-info is not misread as battle position. Exact-head Pally/Claude review is still pending.
- **PR #108** docs branch current head: `48824ef3a6dabd686b77c850c61da40a8852994b`, Draft. Its previous docs head `c1b857f` passed 4/4, but no exact-head result is yet claimed for `48824ef`; the docs runs are still in progress/queued.
- **PR #109** native privacy/response hardening: `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`, Draft, exact CI passed. Medium integration follow-ups remain: SELECT_CARD hidden candidate-to-position mapping, owner Deck identity policy for prompt 23/26 (SORT_CARD stays hidden), and type-19 owner-code redaction. Owner policy for 23/26 remains undecided.
- **PR #106** seat-aware DuelController: `9f5b3cafff3cdea4416fbca22a7066a267ee352f`, Draft. D6 PASS; D1 full-range/cancel and unsupported prompt families remain incomplete. Keep #106 as the single owner of `scripts/duel_controller.gd`; #112/#117 are a stacked integration path and must be reconciled/rebased rather than independently merging a duplicate controller.
- **Phase-one gates remain closed for live Field wiring and AI** until native/controller source review and reconciliation are done, the sanitized live Field snapshot/action path is proven, and NPC → actual OCG result → return/save/reload/recovery works. Seat 0 is always human; seat 1 is opponent; coin toss only chooses first player. Windows OCG DLL build/load/runtime is not proven.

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

### Prompt identity and retry rules
- The host keeps an independent `prompt_id` counter for each seat. A valid comparison key is `(seat, prompt_id)`, never a global prompt-id counter across both seats.
- `MSG_RETRY` reopens the same seat's existing prompt; it does not allocate a new prompt ID. The next seat view carries the same ID with the retry indicator set. Treat this as a retry of the outstanding choice, not a new prompt.
- Keep last-seen IDs separately for seat 0 and seat 1. Reject zero, stale, replayed, and wrong-seat pairs. Do not pump the engine while either seat is still waiting for its answer.
- The UI must receive only controller projections. Raw/sanitized frame buffers used internally for decoding or native preflight must not be copied into presentation state.

## Live location-query contract (PR #114 parser draft)

Pinned core: `edo9300/ygopro-core@e09e644dc833a73aec384355e7d2bc9187c4d329`.

- The only approved card-location read is `OCGDuel.seat_query_location(seat, target, location, flags)`; the seat token is resolved natively before the query. The viewer argument is the bound seat, not a caller-supplied identity.
- The bridge forces `QUERY_POSITION | QUERY_IS_PUBLIC` and applies `sanitize_location_view`. For `viewer != target` and `is_public == false`, only position, public-state and QUERY_END survive. The decoder must refuse any code/stat fields in that case.
- `OCG_DuelQueryLocation` format: uint32 payload-byte count; then ordered location slots. Empty slot = uint16 zero. Card field = uint16 byte length (following uint32 field ID + payload), then that field payload; `QUERY_END` terminates each card.
- PR #114 adds `OCGLocationDecoder` with an explicit field allowlist/exact widths, strict header/bounds/duplicate/terminator checks, and the hidden-opponent invariant. Current exact head `4725060ba09ad6e686b9ef48a90256ac9876009c`; exact CI 5/5 PASS and the Godot 4.8 decoder smoke is 46 PASS / 0 FAIL. Pally exact-head PASS confirms the supported mask, rejection of the broad `AI_QUERY_FLAGS`, signed 32-bit ATTACK/DEFENSE, and the full pinned-core privacy/format audit. The decoder code is unchanged from fully reviewed `4a845614`: 336/336 real-core mask decodes, broad mask refused, 1,304 hidden opponent cards with zero identity leaks, and mutation checks detected the targeted regressions. The only change in `4725060` is a test fixture using `Decoder.QUERY_DEFENSE` instead of a literal. Claude's independent parser audit remains outstanding. This is still decoder-only: no Field rendering/actions or LP/phase/result bridge are claimed.
- Never use unfiltered `OCG_DuelQueryField` in GDScript/UI: the pinned core's raw field snapshot includes active-chain handler codes/descriptions and has no viewer parameter. Never copy query bytes to UI state; decode them into whitelisted dictionaries only.
- Location queries do not provide LP/turn/phase/result. Those require a separately source-verified per-seat event reducer or a dedicated native public-state API; do not infer them from card locations.

## Active next step: live Duel Field integration after reviewed controller/host cutover
PR #73 has useful controller/prompt-family code but still relies on old raw `process()/respond()`; do not merge or wire it unchanged.

PR #106 is the coordinator's Draft safe-seat controller port, current head `9f5b3cafff3cdea4416fbca22a7066a267ee352f`. Exact-head CI is 6/6 PASS, including real Linux GDExtension load/controller smoke (196 prompts; 90 seat-0 answers; 106 seat-1 answers; stopped safely before the first unsupported prompt). Optional SELECT_CARD `min=0,max=1` now encodes zero choices as 8 bytes and one choice as 12 bytes, with regression tests. Pally's D6 exact-head re-review is PASS; Claude's independent controller review remains outstanding. D1 full-range/cancel is gated on #109 native acceptance and rebase.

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
- PR #112 is the current Draft main-project GDExtension path based directly on current main. Head `522a4010edc2cfc956bd05c9b9599b6349de467e` has exact-head CI 6/6 PASS: Linux GDExtension build/load, main-project extension load, real duel host open, seat 0 first response, and seat 1's independently scoped prompt_id 1 recognized as a new `(seat,prompt_id)` pair; required success marker printed, refusal counters zero. Windows EXE + external PCK export passes. This is first-prompt progression only, not a full match or live Field integration. Pally exact-head review is PASS; Claude's independent main-project integration review remains outstanding. Windows OCG DLL runtime is unproven.
- PR #79 is superseded and unsafe to merge: its diverged branch reintroduced raw GDScript `process/respond/query_location(viewer,...)` bindings.
- PR #91 mission flow still uses a fake driver and is not wired from the production NPC/scene. Replace the fake only after the real controller and Field are accepted.
- Linux x86_64 native/GDExtension proof exists. Windows EXE/PCK export does not prove a Windows x86_64 OCG DLL build/load or real-duel runtime inside the exported game.
- A player-facing Field must be fed by real sanitized engine state; the #104 Field remains preview-only and currently exposes a generic `set_state(Dictionary)` rather than a live adapter.

## Offline opponent
ocgcore is the rules engine, not a complete AI opponent. Start a deterministic local decision layer only after legal seat prompts/responses are integrated. Progress from valid-response baseline to phase-aware, chain/battle, then deck/NPC personalities.

## Licensing and provenance
ocgcore upstream is AGPL-3.0-or-later. Preserve notices and provenance. Public repo visibility and fan-project status do not grant rights to redistribute protected card art, scripts, audio, or database binaries.
