# OCG Duel — seat-aware Godot GDExtension

This directory builds the pinned OCG duel core and exposes it to Godot 4.8
through `OCGDuel`. The C bridge owns message framing, per-seat redaction,
prompt ownership, and response-shape preflight. The GDExtension is a thin
wrapper; game rules and player decisions stay outside the native library.

## Current proof boundary

The main-project CI builds the Linux x86_64 extension from pinned sources,
loads it into the real game project, opens a duel using the ephemeral pinned
card-data staging paths, opens the native two-seat host, answers one verified
idle/battle prompt through the seat session, and requires a distinct next
prompt. This proves the extension and the seat-only session can advance a real
duel prompt from the main project.

It does **not** prove a complete human match, the campaign duel loop, Windows
DLL loading, or a packaged Windows build containing the native dependency
chain. Those remain separate Phase 1 exit gates.

## GDScript-facing API

The wrapper exposes the setup and seat-bound methods only:

```gdscript
var duel := OCGDuel.new()
duel.open(seed, scripts_dir, cards_bin)
duel.add_deck(0, PackedInt32Array(...))
duel.add_deck(1, PackedInt32Array(...))
duel.start()
duel.seat_open(entropy)

const Session = preload("res://scripts/ocg_duel_session.gd")
var session = Session.new()
var view: Dictionary = session.poll_seat(duel, 0)
# Decode a verified idle/battle prompt, build a legal response, then:
var result: Dictionary = session.answer(
    duel, 0, int(view.prompt_id), response_bytes
)
```

Use seat 0 for the human and seat 1 for the opponent. Coin toss/turn order
changes who acts first; it never swaps seat identity or ownership.

The wrapper does not expose raw `process()`, `respond()`, or
`query_location(viewer, ...)` methods to GDScript. Do not add a parallel raw
message path to UI, scripts, or tests. The UI should consume the verified
projection returned by the controller/session, never raw frame bytes or
internal card/zone indexes.

A zero result from `seat_answer()` means the host accepted the prompt-bound,
shape-checked call and issued the core's void response API. It is **not** a
transactional acknowledgement from the core. The next seat view must establish
whether the duel advanced or emitted a retry.

## Pinned build inputs

The CI workflow pins:
- Godot 4.8 stable.
- godot-cpp `27d9dd23c83871e0619fca5dc2cddfbfd69e926a`.
- ygopro-core `e09e644dc833a73aec384355e7d2bc9187c4d329`.
- BabelCDB `9dca79decba18fb0cdd1fa036867945b6a5c915e`.
- CardScripts `247f3ba97eb1e163a64d8cb7c45262254b7db6a2`.

The CI stages `cards.bin` and Lua scripts only in its temporary workspace.
They are not checked into this repository or uploaded as artifacts.

## Local build outline

Build the pinned core and bridge first, then build `native/ocg_gdextension`
against the matching godot-cpp checkout. The main-project descriptor is
generated from libraries that actually exist:

```sh
mkdir -p addons/ocgduel/bin
cp native/ocg_gdextension/project/bin/libocgduel.so addons/ocgduel/bin/
python3 tools/write_gdextension_descriptor.py \
  --bin-dir addons/ocgduel/bin \
  --out addons/ocgduel/ocgduel.gdextension
```

The project also needs the pinned `ocg/cards.bin` and Lua scripts in
`ocg/scripts/`. These are private/generated staging inputs and must stay
ignored. Run `tests/ocgduel_extension_load_smoke.gd` and
`tests/ocgduel_real_duel_in_project.gd` after staging them.

## Windows

The Windows export preset embeds the PCK inside the executable
(`binary_format/embed_pck=true`); a sidecar native library would need the
external-PCK route, which is still an open proposal rather than what the preset
does today. The current export workflow does not build or stage the DLL and its
dependencies, nor run a Windows Godot smoke against the exported EXE. Windows
OCG support is therefore not claimed yet.

## Full-duel test

`tests/ocgduel_full_duel_in_project.gd` plays seeds 11, 22 and 33 to a winner
from the main project and checks hidden-card redaction and replay refusal. CI
runs it after staging the extension and `ocg/` data.
