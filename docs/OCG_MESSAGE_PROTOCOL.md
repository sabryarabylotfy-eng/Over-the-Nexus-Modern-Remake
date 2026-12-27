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
