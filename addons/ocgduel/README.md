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

## Without a build

Nothing here exists, Godot loads no extension, and the load smoke prints one
line saying the engine is not built and how to build it. The project still
runs; it just has no duel engine.
