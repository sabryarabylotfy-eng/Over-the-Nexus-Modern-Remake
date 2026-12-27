# OCG Duel — Godot GDExtension over the native bridge

This is the last piece between the duel core and the game: a Godot class,
`OCGDuel`, that owns a duel and lets GDScript drive it. It is a thin shell over
`native/ocg_bridge`, which is where the protocol knowledge lives.

## Verified

Built with godot-cpp at the 4.5 branch and loaded by **Godot 4.8.stable.official
(6b1d9928d)**. `project/test_duel.gd` plays a full duel headless inside Godot
with the real card database (14,808 cards) and the real Project Ignis scripts:

```
messages=1114 activations=12 summons=13 attacks=13 script_misses=4
WIN player=0 reason=1
```

`reason=1` is a life-point victory. `script_misses=4` are the expected four:
`c0.lua` (the temp card), the two vanilla monsters in the deck that have no
script, and `proc_unofficial.lua`.

## API

```gdscript
var duel := OCGDuel.new()
duel.open(seed, scripts_dir, cards_bin)   # loads the card table and creates the duel
duel.add_deck(0, PackedInt32Array(...))
duel.add_deck(1, PackedInt32Array(...))
duel.start()

while true:
    var messages := duel.process()        # raw message stream, length-prefixed
    # parse, decide, then:
    duel.respond(PackedByteArray(...))
```

`process()` returns the whole accumulated buffer exactly as the core produces
it: a `uint32` length followed by that many bytes whose first byte is the
message type. Offsets inside a message count from that type byte, so the player
id of a prompt is at `m[1]`.

## Build

```
scons platform=linux target=template_release arch=x86_64 build_library=no \
      ocg_dir=../ygopro-core ocg_lib=../ygopro-core/bin/release \
      bridge_dir=../native/ocg_bridge
```

Produces `project/bin/libocgduel.so`. The `.gdextension` file already lists it
for `linux.editor`, `linux.debug` and `linux.release`.

Run the proof:

```
godot --headless --path project --import     # once, so the extension registers
godot --headless --path project --script test_duel.gd
```

## What the game still has to do

This extension moves messages; it does not decide anything. The duel UI needs to
turn prompts into clicks and clicks into `respond()` calls. The card lookup
already goes through a callback, so replacing the test's `cards.bin` with the
project's own card catalog is a change in one place, not in the protocol.
