# ocg_bridge — a small C surface over the duel core

This is the layer the game talks to instead of the core's C++ API. It owns the
duel object, the card lookup, the Lua script loading and the message buffer, and
exposes the duel lifecycle, message processing/response, and viewer-relative sanitized location queries.

The core is [ygopro-core](https://github.com/edo9300/ygopro-core) at
`e09e644dc833a73aec384355e7d2bc9187c4d329` (ABI 11.0). This PR's C bridge
build and duel proof are scoped to Linux. A separate Windows build of
`ocgcore.dll` does not establish that this bridge or the Godot extension works
on Windows; Windows bridge support remains unclaimed until it has its own
build, load, and duel proof.

## Viewer-relative location queries

`ocg_duel_query_location(viewer, target, location, flags, &len)` exposes a sanitized view of one player's `OCG_DuelQueryLocation` result. When querying the viewer's own zones other than DECK, requested card fields are retained. For DECK, hidden card identities and private fields are stripped even from the owning viewer, so deck order and composition are not exposed through this query API. In any supported location, cards the core marks public retain their requested identity fields. For non-public cards in the opponent's zones, only position and public-state metadata are retained; card identity, stats, counters, targets, overlay identities, owner and other private fields are stripped. The bridge sanitizes the core-owned buffer in place before returning it; the Godot wrapper copies it immediately into a `PackedByteArray`. The viewer seat and target seat are explicit, but the viewer argument is caller-supplied rather than authenticated. This query sanitizer is not an end-to-end privacy boundary: the shared raw OCG message stream is not filtered per seat, and must not be passed to an untrusted AI or UI. In particular, private identities can still appear in message writers such as MSG_DRAW and MSG_MOVE; per-seat event routing is tracked separately in issue #83. Supported locations are `LOCATION_DECK`, `LOCATION_HAND`, `LOCATION_MZONE`, `LOCATION_SZONE`, `LOCATION_GRAVE`, `LOCATION_REMOVED`, and `LOCATION_EXTRA`; `LOCATION_OVERLAY` and combined/unknown bits are rejected. The returned core pointer is valid only until the next OCG query API call (not merely the next `process()` call).

### Query byte format

The result is `[u32 body_size][body]`, where `body_size == returned_length - 4`. The body contains one entry per slot in the selected location. An empty slot is `int16 0`; a card is a sequence of records `[u16 record_size][u32 query_flag][value bytes]` terminated by `QUERY_END` (`u16 4`, `u32 0x80000000`). `QUERY_IS_PUBLIC` is emitted by the pinned core even when it is not requested; the bridge also forces `QUERY_POSITION` and `QUERY_IS_PUBLIC` so it can safely redact opponent cards. An empty location is still a valid length-prefixed result.

## Why this exists

Calling the core directly from GDScript is impossible and calling it from a
GDExtension class directly spreads the same five hard-won details through every
caller. This file is where they live once.

## Build

```
make OCG_DIR=/path/to/ygopro-core OCG_LIB=/path/to/lib
```

Produces `libocgbridge.so` and a `test_bridge` that plays complete duels with
real cards and real scripts. The test reads `OCG_CARDS_BIN` (default
`/tmp/cards/cards.bin`) and `OCG_SCRIPTS_DIR` (default
`/tmp/scripts/CardScripts-master`).

## The five things that will cost you a day if you rediscover them

1. **The core does not load `utility.lua` itself.** Without it every card script
   dies at `local s,id=GetID()` with *attempt to index a nil value*, and the card
   silently has no effect. `ocg_duel_new` loads `constant.lua` and `utility.lua`
   through `OCG_LoadScript` before anything else, and refuses to create the duel
   if either is missing.
2. **`OCG_NewCardInfo.duelist` is the original owner inside the team, not the
   team.** Setting it to the team index for team 1 puts the cards in a slot that
   does not exist and the duel ends instantly on a deck-out. It must be 0.
3. **Message offsets count from the type byte.** `m[0]` is the message type;
   the player id of a prompt is `m[1]`. Reading `m[0]` as the player silently
   gives you garbage counts.
4. **Card-selection responses are not a bare count.** The shape is
   `int32 type, uint32 count, uint32 indices...` where type 0 means uint32
   indices, -1 means cancel. A bare count as the first int32 is rejected and the
   core answers `MSG_RETRY` forever, with no other symptom.
5. **`MSG_SELECT_PLACE` wants three bytes per place** — player, location,
   sequence — not two. Zone 0x04 is a monster zone, 0x08 a spell/trap zone.

Also useful: the script reader must load the script itself through
`OCG_LoadScript` and return its result. Returning a length without loading
leaves an empty card table behind and `initial_effect` is never a function.

## Prompt layout reference (verified against the source, not guessed)

| message | body after the type byte |
| --- | --- |
| SELECT_IDLECMD | player; five lists with entry sizes 10, 10, 7, 10, 10; chains 19 each; then to_bp, to_ep, can_shuffle bytes |
| SELECT_BATTLECMD | player; chains 19 each; attackable 8 each; then to_m2, to_ep bytes |
| SELECT_CARD / SELECT_TRIBUTE | player, cancelable, min, max, count; entries 14 (card) / 11 (tribute) |
| SELECT_CHAIN | player, spe_count, forced, two hint words, count; entries 14 |
| SELECT_PLACE | player, count, flag word |
| SELECT_POSITION | player, code, positions byte |

## Proof

Historical local proof covered twelve seeds with a real card database
(14,808 cards) and 13,600 Project Ignis scripts: every duel reached a winner,
13 to 28 turns, 6 to 19 activations, 11 to 22 attacks, and zero unrecovered
states. The current CI workflow reruns three fixed seeds (11, 22, 33) against
the immutable inputs pinned in `.github/workflows/native-bridge.yml`. The
expected script misses in the historical run were `c0.lua` (the temp card),
vanilla monsters without scripts, and `proc_unofficial.lua`.

## Wrapping it as a GDExtension

The extension class is a thin shell: hold an `ocg_duel *`, expose `start`,
`process` (returning `PackedByteArray`), `respond(PackedByteArray)` and a
`card_lookup` callback that reads from the project's own card catalog. The card
catalog in `scripts/` already owns identity and provenance, so the lookup should
be fed from there rather than from a second copy of the database.
