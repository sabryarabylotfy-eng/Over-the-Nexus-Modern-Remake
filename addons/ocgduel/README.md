# OCG duel extension (main project)

This directory is how the main game project loads the native duel engine. The
contents are generated, not committed:

- `ocgduel.gdextension` — written by `tools/write_gdextension_descriptor.py`
- `bin/libocgduel.so` (or `libocgduel.dll` on Windows)

Both are in `.gitignore`. They are generated because Godot hard-errors when a
library named in a `.gdextension` file is missing, and the Godot validation
workflow fails on any `ERROR:` line in a run. A committed descriptor would
therefore break every main-project run for anyone who has not built the engine.

## Building it locally

```sh
cd native/ocg_gdextension
scons platform=linux target=template_release arch=x86_64
cd ../..
mkdir -p addons/ocgduel/bin
cp native/ocg_gdextension/project/bin/libocgduel.so addons/ocgduel/bin/
python3 tools/write_gdextension_descriptor.py \
  --bin-dir addons/ocgduel/bin \
  --out addons/ocgduel/ocgduel.gdextension
```

The duel also needs the pinned card data, which is not in this repository:

- `ocg/cards.bin`
- `ocg/scripts/` (the upstream CardScripts directory, Lua only)

`tests/ocgduel_extension_load_smoke.gd` checks all of this and prints the
resolved absolute path of both, so a run always shows which directory the
engine actually opened.

## Importing the project with the library built

Godot finds the extension on a normal import pass and writes
`.godot/extension_list.cfg` itself; you do not have to create that file.

There is one rough edge on Linux headless. With the built library in place,
`godot --headless --import` sometimes aborts after registering the extension:
exit 134, no message, nothing in the log past `DONE loading_editor_layout`. Ten
clean runs against one abort on 4.8.stable. It is not a load failure. The
registry is written before the abort, and the same project imports with exit 0
when `addons/ocgduel` is absent. Re-run the import; the second run is clean and
the extension loads normally.

## Without a build

Nothing here exists, Godot loads no extension, and the load smoke prints one
line saying the engine is not built and how to build it. The project still
runs; it just has no duel engine.
