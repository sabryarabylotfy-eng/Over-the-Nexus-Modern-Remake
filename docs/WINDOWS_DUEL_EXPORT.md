# Windows build with the duel engine: what it needs and how it ships

Status: **the chain is wired and checked, not yet run on Windows.** Every claim
below about the engine was read from godot 4.8-stable source (`6b1d992`, the
same tag the workflows pin) and every claim about the extension from this
repository's own C and GDScript. Nothing here was proven by launching the
exported game; section 5 says exactly what is still unproven.

## 1. What the extension reads at runtime

From `native/ocg_gdextension/src/ocg_duel.cpp`, `native/ocg_bridge/ocg_bridge.c`
and `scripts/duel_field.gd`, not from the older docs.

| File | Who reads it | What it must be | When it is missing |
| --- | --- | --- | --- |
| `addons/ocgduel/ocgduel.gdextension` | `GDExtensionManager::load_extensions()` | Listed in `.godot/extension_list.cfg` **and** present in the exported pack | No load is attempted. `ClassDB.class_exists("OCGDuel")` is false, the duel screen prints `Native OCG extension is not installed. The preview is still available.` and the preview stays usable |
| the library: `libocgduel.dll` (built on Linux) or `ocgduel.dll` (built on Windows) | `GDExtensionLibraryLoader::open_library` | Beside the executable, any directory | `LoadLibrary` fails, Godot prints `Error loading extension: 'res://addons/ocgduel/ocgduel.gdextension'.` and continues. The class is not registered, so the duel screen shows the same "not installed" line |
| `libocgbridge.dll` | the Windows loader, when it resolves the extension's imports | Beside the executable | Same as above: the extension fails to load, Godot prints the error, the preview stays |
| `ocgcore.dll` | the same | Beside the executable | Same as above |
| `libgcc_s_seh-1.dll`, `libstdc++-6.dll`, `libwinpthread-1.dll` | the same, if `ocgcore.dll` imports them | Beside the executable | Same as above. `ocgcore` is a MinGW C++ build, so this depends on how the toolchain linked it: `tools/stage_duel_runtime.sh` reads the import table and stages what is actually needed |
| `ocg/cards.bin` | `OCGDuel::open()` with `fopen`, so a real path on disk | 4-byte magic `OCGD`, `u32` count, then `count * 50` bytes of packed records | `duel_field.gd` checks it before instantiating and prints `Native card table/scripts are not staged. Build the local OCG runtime first.` A malformed file gives `OCG open failed: card file has a bad header` (or the count/size mismatch message) |
| `ocg/scripts/` | `ocg_duel_new()` in `ocg_bridge.c` | A directory holding at least `constant.lua` and `utility.lua`; per-card scripts are `<code>.lua`, with `official/<code>.lua` as the fallback | Directory missing: the same "not staged" message. Directory present without the two support scripts: `the core refused to create a duel; check that constant.lua and utility.lua exist in <dir>` |

Two things that follow from the table and are worth stating plainly:

* A missing per-card script is normal, not a defect. `script_reader` counts it
  in `script_misses` and carries on; the last Windows proof run reported 22.
* `ocg/cards.bin` is the engine's card table, not the game's catalog. The deck
  editor reads `data/cards/**`; a deck that names a card the table does not hold
  is refused earlier, in deck resolution, with its own message.

### The property that must not be lost

Every row above ends at a status line on the duel screen with the preview still
playable. The one case that changes startup behaviour is a descriptor whose
library cannot load: Godot prints an `ERROR:` line and carries on. So the rule
the export has to keep is: **never ship a descriptor without the library and its
dependencies beside it.** The generator only writes entries for files that
exist, `--require` makes an empty bin directory an error, and
`tools/export_windows_with_duel.sh` fails rather than exporting without them.

## 2. How the exported game finds all this

All from godot 4.8-stable.

* **The extension list is the only input.** `GDExtensionManager::load_extensions()`
  (`core/extension/gdextension_manager.cpp:329`) reads
  `res://.godot/extension_list.cfg` and loads each path listed there. Nothing
  scans `res://` at runtime. An extension that is not in that file does not
  exist, however present its DLL is.
* **The editor writes that list by scanning the whole project tree.**
  `EditorFileSystem` collects every file whose type is `GDExtension`
  (`editor/file_system/editor_file_system.cpp:348`, `3689`, `3704`), so a
  descriptor in `addons/ocgduel/` is found; it does not have to be in the root.
* **The exporter keeps a list line only if the descriptor is in the exported
  file set** (`editor/export/editor_export_platform.cpp`, `_get_filtered_cache`,
  around line 1844). `.gdextension` is a resource type, so
  `export_filter="all_resources"` includes it. An exclude filter that catches it
  removes the line, and the game then ships with no engine and no error. This is
  the exact failure `tools/inspect_export_pck.py` exists to catch.
* **The exporter copies the library, and anything under `[dependencies]`, next
  to the executable**, flat (`editor/export/gdextension_export_plugin.h`, then
  `editor/export/editor_export_platform_pc.cpp:385`). The library keeps its own
  filename; there is no `bin/` subdirectory in the export.
* **At runtime the `res://` library path does not exist on disk**, so
  `OS_Windows::open_dynamic_library` falls back to
  `<executable dir>/<filename>` (`platform/windows/os_windows.cpp:475`) and adds
  that directory to the DLL search path before loading
  (`AddDllDirectory`, same file around line 512). That is why the bridge, the
  core and the MinGW runtime can sit beside the `.exe` and still be found.
* **`embed_pck` changes nothing about the DLLs** and everything about the data.
  The DLLs are files beside the executable either way. But with the pack
  embedded, `res://` is not a directory on disk: `ProjectSettings::globalize_path("res://ocg/cards.bin")`
  maps to `<executable dir>/ocg/cards.bin`, which only exists if the card table
  and scripts are copied there as loose files. They are deliberately not packed:
  the core opens them with `fopen` and cannot read from a pack, and the card
  data is not redistributed.

## 3. What the build ships

`tools/export_windows_with_duel.sh` prints this list with real byte counts at the
end of every export, and writes the same thing to the job log. The shape is:

| File | Required | Notes |
| --- | --- | --- |
| `OverTheNexusDemo.exe` | yes | carries the pack, so the descriptor and every resource are inside it |
| `libocgduel.dll` or `ocgduel.dll` | yes | the extension; name depends on the build host (see below) |
| `libocgbridge.dll` | yes | the bridge between the extension and the core |
| `ocgcore.dll` | yes | the duel engine |
| `libgcc_s_seh-1.dll`, `libstdc++-6.dll`, `libwinpthread-1.dll` | only if the toolchain's core imports them | checked by reading the import table, not assumed |
| `ocg/cards.bin` | for duels | omitted with `--no-card-data`; the build then keeps the preview and says why. **740,408 bytes** for the pinned data (14,808 cards, 8 + 50 per card) |
| `ocg/scripts/**` | for duels | `constant.lua`, `utility.lua` and the per-card scripts. **23,095 `.lua` files, 49,052,997 bytes** from the pinned CardScripts commit, plus its README/COPYING/MODERNIZING text files |

So the card data is about 50 MB of the shipped directory and the executable is whatever
the export produces (the script prints it). If that is too much for a demo, the
only safe cut is fewer scripts, not fewer cards: the core skips a card script it
cannot find and counts it in `script_misses` (the last Windows proof run
reported 22 with a partial folder), so a build carrying only the scripts for the
decks it plays will still duel, with those cards behaving as vanilla. That is a
size decision for the owner, not something the export should decide silently.

The build is a directory, not a single file: it runs on a clean Windows machine
with nothing installed, provided the whole directory is copied together. There
is no installer, no registry entry and no `PATH` edit:
`tools/export_windows_with_duel.sh` reads the import table of the executable and
of every shipped DLL and fails if anything non-system is unresolved. Godot's
Windows release templates link the static C runtime
(`platform/windows/detect.py:375`, `/MT` with `use_static_cpp` on by default), so
the executable should import nothing from a Visual C++ redistributable; the
check deliberately does **not** whitelist `vcruntime140.dll` or `msvcp140.dll`,
because a build that needed them would not start on a machine without the
redistributable, and that is the case worth failing on.

**Library filename.** A build on a Windows host produces `ocgduel.dll`
(godot-cpp clears `SHLIBPREFIX` when the host is Windows,
`godot-cpp/tools/windows.py:133-140`). A cross-compile on Linux keeps SCons's
prefix and produces `libocgduel.dll` (the same file, the mingw branch sets only
`SHLIBSUFFIX`). `tools/write_gdextension_descriptor.py` accepts either, and both
`tools/stage_duel_runtime.sh` and the export script detect which one is present.

## 4. The steps, in order, on a machine with the toolchain

The order matters more than any single command: the descriptor has to exist
before the import that writes `extension_list.cfg`, and the card data has to be
staged before the export that copies it.

```bash
# 1. Build the three Windows DLLs (the existing workflow does exactly this).
#    .github/workflows/windows-gdextension.yml, steps up to
#    "Cross-compile the extension for Windows". Artifacts:
#      core/bin/x64/release/ocgcore.dll
#      native/ocg_bridge/libocgbridge.dll
#      native/ocg_gdextension/project/bin/libocgduel.dll   (or ocgduel.dll)

# 2. Stage them, the pinned card table, the Lua scripts, and generate the
#    descriptor. This also resolves the MinGW runtime DLLs and proves the
#    import closure before anything is exported.
tools/stage_duel_runtime.sh --platform windows \
    --extension-dll native/ocg_gdextension/project/bin/libocgduel.dll \
    --bridge-dll    native/ocg_bridge/libocgbridge.dll \
    --core-dll      core/bin/x64/release/ocgcore.dll
#    add --cards-bin/--scripts-dir to reuse a checkout, --skip-card-data for an
#    engine-only build.

# 3. Export. Godot 4.8 with the export templates installed is the only
#    prerequisite (godot --version must print 4.8).
GODOT_BIN=godot tools/export_windows_with_duel.sh --clean --zip
```

Step 3 does, in order: preflight every required file (one list, all of it),
import the project so `.godot/extension_list.cfg` lists the descriptor and
assert that line, export the `Windows Desktop` preset, assert the packed file
table with `tools/inspect_export_pck.py` (descriptor present, in the extension
list, no `*.dll` and no `ocg/*` packed), copy the card data beside the
executable, then read the import table of the exe and every DLL.

Two known non-failures in that log:

* `Error loading extension: 'res://addons/ocgduel/ocgduel.gdextension'` during
  the import is expected when the build host is Linux: the descriptor lists only
  `windows.*` tags, so the Linux editor cannot load it. The export itself is
  unaffected.
* Godot 4.8 on Linux sometimes aborts the import with exit 134 after writing the
  registry. The script treats the registry line as the assertion, which is the
  same call `.github/workflows/gdextension.yml` already makes.

## 5. What is still unproven

* **No exported build has been launched.** The load path in section 2 is a
  reading of engine source, not an observation. What closes it: unpack
  `build/OverTheNexusDemo-windows.zip` on a Windows machine, run
  `OverTheNexusDemo.exe`, walk into Crash Town, open the duel field and press
  Start. The screen must read `LIVE OCG DUEL`, not `FIELD PREVIEW`, and a
  screenshot of a hand and a board is the proof.
* **The `[dependencies]` block has not been through a real export.** Godot's
  parser for it is `GDExtensionLibraryLoader::find_extension_dependencies`, and
  the descriptor now writes it as a dictionary per windows tag. If the export
  turns out to ignore it, the DLLs are still shipped: the export script copies
  anything the exporter did not place beside the executable, and then asserts
  the whole set. That fallback is why the copy step is unconditional.
* **Card data in a published artifact is an open decision.** The repository
  treats the card table and the Lua scripts as data that is not redistributed,
  and the existing Windows proof package asserts it carries neither. A build
  with duels needs both beside the executable. The workflow exports the
  duel-capable build to prove the chain, and uploads it only when the
  repository variable `SHIP_DUEL_CARD_DATA` is `true`.
