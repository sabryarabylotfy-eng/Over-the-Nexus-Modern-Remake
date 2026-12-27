# OCG Duel — Godot GDExtension over the native bridge

A Godot class, `OCGDuel`, that owns a duel and lets GDScript drive it. It is a
thin shell over `native/ocg_bridge`, which is where the protocol knowledge
lives. It moves messages; it does not decide anything. The moment it starts
deciding, the rules live in two places.

## What this proves, and what it does not

It proves that the duel core can be built from source, wrapped in C, loaded by
Godot 4.8 as a GDExtension, and driven to a finished duel from GDScript with
real card data and real card scripts.

It does **not** prove that the Over-the-Nexus card pool is integrated, and it is
not evidence that a human can duel through the game's UI. The card database used
here is the public BabelCDB set (14,808 cards) and the policy that answers the
prompts is an automated one written for the test. Treat both test scripts as an
engine and GDExtension integration smoke test, nothing more. The project's own
card pool and catalog integration are separate work.

## Platform scope

The artifact is built for **Linux x86_64 only**. Windows and macOS are not
claimed: neither has been built and loaded in the corresponding Godot 4.8
runtime yet. Do not read the `.gdextension` file as a statement about other
platforms.

## Pinned inputs

Every input is pinned to an immutable revision. Nothing here floats.

| Input | Revision |
| --- | --- |
| Godot | `4.8.stable.official.6b1d9928d` |
| godot-cpp | `27d9dd23c83871e0619fca5dc2cddfbfd69e926a` (branch 4.5) |
| duel core | `e09e644dc833a73aec384355e7d2bc9187c4d329` (ygopro-core) |
| lua submodule | `6e22fedb74cf0c9b6656e9fce8b7331db847c605` |
| BabelCDB | `9dca79decba18fb0cdd1fa036867945b6a5c915e` |
| CardScripts | `247f3ba97eb1e163a64d8cb7c45262254b7db6a2` |

`cards.bin` produced from that BabelCDB revision is 740,408 bytes with md5
`f53fe2c31151702abc17cda68ae5f895`, which is the table the proof below ran on.

## Verified result

Built and run at the revisions above. `project/test_duel.gd` plays a full duel
headless inside Godot with the real card database and the real scripts:

```
messages=1114 activations=12 summons=13 attacks=13 script_misses=4
WIN player=0 reason=1
```

`reason=1` is a life-point victory. `script_misses=4` are the expected four:
`c0.lua` (the core's temp card), the two vanilla monsters in the deck that have
no script, and `proc_unofficial.lua`.

`project/test_validation.gd` proves the wrapper refuses bad input rather than
continuing with it: a missing card file, a truncated card file, a scripts
directory without `constant.lua`, team 2, an empty deck, a 201-card deck, and a
deck entry that is not a card id. Each is rejected with a written reason, and a
valid deck is accepted.

## API

```gdscript
var duel := OCGDuel.new()
duel.open(seed, scripts_dir, cards_bin)   # loads the card table, creates the duel
duel.add_deck(0, PackedInt32Array(...))   # returns bool, reason in last_error()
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

`last_error()` carries the reason a call failed. `script_misses()` and
`missing_cards()` exist so a caller can see what the core asked for and did not
get, instead of that happening silently.

## Build

Requires godot-cpp checked out beside this directory as `godot-cpp`, the core
built, and the bridge built (see `native/ocg_bridge/Makefile`).

```
scons platform=linux target=template_release arch=x86_64 build_library=no \
      ocg_dir=../../core ocg_lib=../../core/bin/release \
      bridge_dir=../ocg_bridge
```

Produces `project/bin/libocgduel.so`. The `.gdextension` file lists it for
`linux.editor`, `linux.debug` and `linux.release`.

Run the checks from a clean checkout after building the native libraries:

```
mkdir -p project/.godot
printf 'res://ocgduel.gdextension\\n' > project/.godot/extension_list.cfg
godot --headless --path project --script test_validation.gd
godot --headless --path project --script test_duel.gd
```

Godot 4.8's import pass has been observed to abort after registering this
GDExtension in the Linux CI environment. The integration workflow therefore
writes the extension list directly and starts the headless test processes
without running `--import`. The tests still load the actual shared library and
instantiate `OCGDuel`; a successful native build alone is not treated as proof
of a working extension. CI does this from a clean checkout against the pinned
inputs in `.github/workflows/gdextension.yml`.

## Dependency

This depends on the bridge in `native/ocg_bridge` and cannot land before it.

## What the game still has to do

This extension moves messages; it does not decide anything. The duel UI needs to
turn prompts into clicks and clicks into `respond()` calls. The card lookup
already goes through a callback, so replacing the test's `cards.bin` with the
project's own card catalog is a change in one place, not in the protocol.
