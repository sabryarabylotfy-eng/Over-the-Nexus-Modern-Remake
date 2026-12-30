# Headless Blender in this environment — rebuild from nothing

Written 2026-12-30 after rebuilding the capability from a clean download. Every
number and message below is from that run, not from memory.

Host: Ubuntu 22.04.5 LTS, x86_64, glibc 2.35, **1 vCPU, 1 GB RAM, no GPU, no display**.
No root. No apt.

## Key facts

| | |
|---|---|
| Version | **Blender 4.5.18 LTS** (`build hash 4b433dc91dcc`, build date 2026-12-15) |
| URL | `https://download.blender.org/release/Blender4.5/blender-4.5.18-linux-x64.tar.xz` |
| Size | 377,791,068 bytes |
| SHA-256 | `1109ac2261edee8d1074283ddefc6f150a7590e1d6c73ac00144ce64cc81ffad` |
| Installed libs | **none**. No `apt`, no root, no shared library installed or worked around. |
| Why | The tarball is self-contained: it ships its own copies of OpenImageIO, OpenEXR, OpenColorIO, OpenVDB, Embree, OSL, TBB, Python 3.11 and more in `lib/`, and the `blender` binary has an `$ORIGIN/lib` rpath. |

The old sandbox had a working Blender but no record of any of this. There was
nothing to reinstall: a fresh download starts first time.

## Steps (about 3 minutes of machine time)

```bash
# 1. Download (~3 s)
mkdir -p /tmp/blender && cd /tmp/blender
curl -sSL -o blender.tar.xz \
  https://download.blender.org/release/Blender4.5/blender-4.5.18-linux-x64.tar.xz
sha256sum blender.tar.xz    # must match the table above

# 2. Decompress to a plain tar (~14 s), then extract (~1.5 s)
xz -dc blender.tar.xz > blender.tar
tar -xf blender.tar
rm blender.tar blender.tar.xz

# 3. Verify: no missing libraries, then run it
cd blender-4.5.18-linux-x64
ldd ./blender | grep "not found"     # expect NO output
./blender -b --factory-startup --version
```

Step 3 prints `Blender 4.5.18 LTS (hash 4b433dc91dcc built 2026-12-15 01:32:49)`.

Do steps 1 and 2 as two commands, not `tar -xJf`. On one CPU, `tar -xJf`
decompresses and writes in one pass and blew a 2-minute command limit; the
two-step version is 16 s. Whole rebuild from an empty directory, timed:
download 3.1 s, decompress 14.3 s, extract 1.3 s, first successful run 0.3 s.

**Do not extract into `/workspace`.** It has a 1 GB budget (the build is
1,117 MB) and it is slow: an extraction there was killed at 115 s with only
half the tree written. `/tmp` took 2 s for the same 1,117 MB.

## Command line

```bash
blender -b --factory-startup -P build.py
```

- `-b` background: no UI, no display needed.
- `--factory-startup` ignore the user's saved preferences. **Use it always**,
  otherwise a stray `~/.config/blender/4.5/config/userpref.blend` changes
  behaviour between machines and the run stops being reproducible.
- `-P file.py` run a Python script.
- `--python-exit-code 1` make a Python exception exit non-zero. **Add this to
  any script whose failure you need to notice** — see the failure log.

## Render engine: use Cycles on the CPU

```python
sc.render.engine = 'CYCLES'
sc.cycles.device = 'CPU'
sc.cycles.samples = 24
sc.cycles.use_denoising = True
```

Measured on this host: 480x480, 24 samples, denoised = **6.9 s**.

EEVEE also works, but only through software Mesa (llvmpipe): 200x200 at 64
samples took **64 s**, roughly 10x slower per pixel, and it prints three
`EGL Error (0x3009): EGL_BAD_MATCH` lines before rendering. Those errors are
harmless — the frame comes out — but EEVEE is the slow route here. Cycles CPU
is the one to use.

## glTF export

```python
bpy.ops.export_scene.gltf(filepath="/tmp/out/model.glb", export_format='GLB')
```

Draco compression is available (bundled `libextern_draco.so`); leave it off
unless the game side is set up for it.

## Axis convention (matters when the asset goes into Godot)

Blender is Z-up; the exporter writes Y-up. The mapping is
`(x, y, z)_blender -> (x, z, -y)_gltf`. So **a facade modelled facing Blender
`-Y` faces Godot `+Z`**, which is the direction the town's buildings face.
Verified by export round-trip in `hello.py` (the `-Y` marker lands at glTF
`+Z`).

## Failure log — what actually went wrong

1. **`blender: command not found`.** Nothing is installed. This is the correct
   starting state; the fix is the download above.
2. **`timeout: failed to run command './blender': No such file or directory`,
   while `ldd ./blender` also said "No such file or directory".** This is not a
   missing library and not a missing ELF interpreter. It was a **truncated
   extraction**: `tar -xJf` was killed at 115 s, and because `blender` is not
   the first member of the archive the directory already looked complete —
   `lib/`, `4.5/`, `usd/`, `blender-launcher` all present — with no binary in
   it. Check `ls -l blender-4.5.18-linux-x64/blender` before blaming anything
   else; if it is absent, re-extract.
3. **A Python exception in a `-P` script does not always fail the build.** With
   a bare `blender -b -P script.py`, a script that raises still exits 0. Use
   `--python-exit-code 1`, or your pipeline will treat a half-built model as a
   success.

## What a full build costs here (measured)

| Step | Time |
|---|---|
| Rebuild Blender from an empty directory | 20 s |
| Script build of a 9,452-tri, 13-material building | 0.5 s |
| Cycles CPU frame, 820x580, 26 samples, denoised | 46 s |
| glTF export of that building (560 KB .glb) | 0.02 s |

To check an export rather than the .blend, import the .glb into an empty scene
and render it with the same camera and lights. A building rendered from the
re-imported .glb matched the .blend render, which is what proves the file
carries its geometry and materials and not just its name.

## Nothing else was needed

No `apt-get`, no `libgl1-mesa-dri` install, no `--noaudio`, no Xvfb, no
`LIBGL_ALWAYS_SOFTWARE`, no `PYTHONPATH`, no pip. The render and the export
both run with no display and no GPU.

## Reproducing the proof render

What proves an export is a render of the **re-imported `.glb`**, not of the
`.blend`: a `.blend` render says nothing about what the file carries. That
render is a command rather than an artefact, so it is not committed here -
regenerate it:

```python
# render_glb.py
import bpy
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath="assets/models/garage_crash_town.glb")
# add a camera and lights here, aimed at the imported bounds
sc = bpy.context.scene
sc.render.engine = 'CYCLES'
sc.cycles.device = 'CPU'
sc.cycles.samples = 24
sc.cycles.use_denoising = True
sc.render.resolution_x, sc.render.resolution_y = 700, 490
sc.render.filepath = "/tmp/out/garage_glb.png"
bpy.ops.render.render(write_still=True)
```

```bash
blender -b --factory-startup --python-exit-code 1 -P render_glb.py
```

`--factory-startup` and `--python-exit-code 1` are not optional: without the
first a stray user preference changes the result between machines, and without
the second a failing script exits 0 and the pipeline treats a half-built model
as a success. Camera and light placement are the only part this recipe leaves
open; the importer, the engine, the sample count and the denoiser are fixed.
