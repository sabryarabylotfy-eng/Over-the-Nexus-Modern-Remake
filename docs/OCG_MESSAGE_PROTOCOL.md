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

## Process-buffer lifetime

The pinned core revision `e09e644dc833a73aec384355e7d2bc9187c4d329` clears its
message buffer at the start of each `OCG_DuelProcess()`, then serializes the
messages queued during that processing step. `OCG_DuelGetMessage()` returns
that current buffer. Therefore each non-empty `OCGDuel.process()` result is a
fresh batch, not a cumulative history; feed each returned batch once into
`OCGMessageStream`. The native wrapper copies the bytes before the next core
call invalidates the buffer.
