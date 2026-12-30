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
