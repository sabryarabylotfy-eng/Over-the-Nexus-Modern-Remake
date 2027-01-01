# OCG message framing

`OCGDuel.process()` exposes the bridge's raw message bytes. The C bridge contract in
`native/ocg_bridge/ocg_bridge.h` defines each frame as:

1. A little-endian `uint32` byte count.
2. Exactly that many bytes: one message-type byte followed by the message body.

`OCGMessageStream` is the first, deliberately narrow integration layer.
It accepts arbitrary chunks, retains an incomplete trailing frame, and emits
complete frames without interpreting message-specific body layouts. It rejects
zero-length and over-16-MiB frames and exposes a diagnostic instead of silently
continuing.

## Scope boundary

This is **not** a duel controller and does not decode prompts, legal actions,
card state, or response payloads. Those layouts must be implemented from the
pinned OCG protocol definitions and covered by dedicated fixtures before the
player-facing UI sends `OCGDuel.respond()` data. The isolated native
proof project remains separate from the main game until the extension is
explicitly built and loaded there.

## Verified menu prompt decoding

`OCGPromptDecoder` decodes only message types 11 (SELECT_IDLECMD) and 10
(SELECT_BATTLECMD), using layouts checked against the pinned `ygopro-core` revision
`e09e644dc833a73aec384355e7d2bc9187c4d329`. Each activation (chain) entry
is 19 bytes (`code`, controller, location, sequence, 64-bit description,
client-mode byte), and each attack entry is 8 bytes (code, controller,
location, sequence, direct-attackable byte). The five idle lists before chains
have widths 10, 10, 7, 10, and 10 bytes respectively. Each choice entry is
preserved as opaque bytes; this layer does not invent card identities or legal
actions. Player ids outside 0/1, truncated lists, excessive counts, and
non-binary or malformed trailing flags are rejected. Other prompt types still require their own
verified layouts and response encoders before a player-facing controller can
use them.

## Verified idle/battle menu response contract

For the same pinned core revision, `field::process(SelectIdleCmd)` and `field::process(SelectBattleCmd)` read `returns.at<int32_t>(0)`. The low 16 bits select the command kind and the high 16 bits carry the selected entry index:

- Idle command kinds 0–5 select an entry from summon, special-summon, reposition, monster-set, spell/trap-set, and activation lists respectively.
- Idle kinds 6, 7, and 8 request Battle Phase, End Phase, and shuffle; each is accepted only when the corresponding prompt flag permits it.
- Battle command kinds 0 and 1 select an activation or attack entry.
- Battle kinds 2 and 3 request Main Phase 2 or End Phase; each is accepted only when its prompt flag permits it.

`OCGDuelSession` packs this as a little-endian signed 32-bit value `kind | (index << 16)`. It checks the decoded prompt kind, list bounds, and phase/end/shuffle flags before returning four response bytes. Phase/end/shuffle flags must be literal booleans (`true`); truthy strings, numbers, arrays, and other coercible values are rejected. It does not submit the response automatically; the caller must bind a real user choice to a currently displayed prompt. These menu responses do not cover chain selection, card selection, yes/no, option, place, or other prompt types; those remain unsupported until separately decoded and tested.

## Process-buffer lifetime

`OCG_DuelGetMessage()` does not consume anything. On the pinned revision
`e09e644dc833a73aec384355e7d2bc9187c4d329` it appends any newly queued messages
to the same buffer and returns that whole buffer with its total size; only the
next `OCG_DuelProcess()` clears it, at the top of that call. So each non-empty
`OCGDuel.process()` result is a fresh batch, not a cumulative history, and a
batch may hold more than one message: feed each returned batch once into
`OCGMessageStream`.

Measured on that revision with repeated real calls (a C harness linked against
the core built from it, four seeds, 240 process cycles): three consecutive
`OCG_DuelGetMessage()` calls with no `OCG_DuelProcess()` between them returned
identical length, identical bytes and the identical pointer in 240 of 240
cycles; before the first process call the length was 0 and the pointer null;
and a second process call replaced the buffer entirely, leaving the earlier
batch unreadable.

Consequences: poll exactly once per process call; never loop until the length
is zero, because that loop never terminates; treat an unread batch as lost at
the next process call; do not assume a batch holds exactly one message. The
native wrapper copies the bytes before the next core call invalidates the
buffer.

## Verified prompt families added for #148 follow-up (21, 22, 23, 24, 25, 132, 140, 141, 143)

Every row below was read from the pinned core
(`edo9300/ygopro-core@e09e644dc833a73aec384355e7d2bc9187c4d329`), writer and
reader both, and implemented in `scripts/duel_controller.gd`. `loc_info` is 10
bytes on the wire (`duel.cpp:167` writes it field by field), not `sizeof`.

| Type | Writer | Body after the type byte | Answer the core reads |
|---|---|---|---|
| 21 `SORT_CHAIN` | `playerop.cpp:887` | `u8 player`, `u32 count`, then `count` x (`u32 code`, `u8 controller`, `u32 location`, `u32 sequence`) | one `int8` per candidate: the candidate's **new position**, or a single `-1` for "do not sort" |
| 25 `SORT_CARD` | `playerop.cpp:887` (same function, `is_chain` false) | identical to 21 | identical to 21 |
| 22 `SELECT_COUNTER` | `playerop.cpp:741` | `u8 player`, `u16 counter type`, `u16 count`, `u32 candidates`, then `candidates` x (`u32 code`, `u8 controller`, `u8 location`, `u8 sequence`, `u16 amount`) | one `int16` per candidate: at most that card's amount, summing exactly to `count` |
| 23 `SELECT_SUM` | `playerop.cpp:796` | `u8 player`, `u8 mode` (0 when max != 0, 1 when max == 0), `u32 acc`, `u32 min`, `u32 max` (raised to min before writing), mandatory list, selectable list; each list is `u32 count` + `count` x (`u32 code`, `loc_info`, `u32 sum param`) | the standard card response (`int32 0`, `u32 count`, `u32 index` per pick) indexing the **selectable** list only |
| 24 `SELECT_DISFIELD` | `playerop.cpp:562`, same function as 18 | `u8 player`, `u8 count`, `u32 zone mask` | `count` triples of (`u8 player`, `u8 location`, `u8 sequence`), none of them a bit already in the mask |
| 132 `ROCK_PAPER_SCISSORS` | `playerop.cpp:1134-1160` | `u8 player` only; sent twice per toss, once per seat | `int32` 1, 2 or 3 |
| 140 `ANNOUNCE_RACE` | `playerop.cpp:926` | `u8 player`, `u8 count`, `u64 available` | `u64` mask: exactly `count` bits, none outside `available` |
| 141 `ANNOUNCE_ATTRIB` | `playerop.cpp:961` | `u8 player`, `u8 count`, `u32 available` | `u32` mask, same rule |
| 143 `ANNOUNCE_NUMBER` | `playerop.cpp:1102` | `u8 player`, `u8 count`, then `count` x `u64` value | `int32` **index** into the offered values, not the value |

Two of these are traps worth naming.

**The sort answer is a position map, not an order list.** `processor.cpp:5074`
does `tc[returns[i]] = core.select_cards[i]` for the deck sort, and
`processor.cpp:3992-3993` stores `sort_map[chain] = returns[i]` as that chain's
rank. The reader (`playerop.cpp:870-880`) only checks that the bytes are a
permutation of `0..count-1`, so the reversed reading is accepted silently and
reorders the wrong way with no `MSG_RETRY`. For candidates A, B, C answered "C
first, then A, then B" the bytes are `[1, 2, 0]`.

**`SELECT_DISFIELD` has no layout of its own.** It shares the writer and the
reader with `SELECT_PLACE`, so the shape and answer rules are the placement
rules. Only the meaning differs: the mask holds the zones already used or
disabled (`processor.cpp:4572-4580` builds it as the used mask with every other
bit set), so the player is switching zones off as a cost.

`MSG_REQUEST_DECK` (8) is defined in `ocgapi_constants.h:214` and has **no
writer** anywhere in the pinned revision. Decks enter the core before the duel
starts through `OCG_DuelNewCard` (`ocgapi.cpp:62`), which the bridge calls as
`ocg_duel_add_deck`. A type 8 frame is not a core prompt, and it stays refused.

`ANNOUNCE_CARD` (142) is decoded and refused with its own message.
`playerop.cpp:1078` writes `u8 player`, `u8 count`, then `count` x `u64` opcode;
a valid answer is an `int32` card code that satisfies `is_declarable()`
(`playerop.cpp:980`) over the core's own card database. That database is not in
this repository and the evaluator is not ported, so no answer is submitted. A
guessed code is not refused by the core either: it produces `MSG_RETRY` and the
same prompt again, which is a silent loop rather than a named wall.
