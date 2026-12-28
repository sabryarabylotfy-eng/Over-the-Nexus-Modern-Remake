# Over the Nexus — Modern Remake

An independent Godot 4 prototype inspired by *Yu-Gi-Oh! 5D's: Over the Nexus*.

## Repository visibility and project status

**This GitHub repository is public.** Its source code, issues, pull requests, and project documentation can be viewed publicly.

The remake remains a personal, independent fan project for private enjoyment and development. Public repository visibility does **not** mean the project is an official product, that copyrighted game assets are included or licensed, or that a distributable release is being offered. Please do not upload or redistribute copyrighted game assets without the necessary rights.

## Current playable slice

The first exploration slice is being built around a small Crash Town block:

- Third-person placeholder character with a follow camera.
- WASD movement and collision against the town buildings and outer boundaries.
- A marked road leading from the starting area toward the old garage.
- A resident NPC with an interaction prompt and multi-line dialogue.
- The first objective: **Find the old garage**.
- A visible garage marker while the objective is active; entering the destination completes the objective.
- Pause menu with Resume, Restart Demo, and Quit Game.
- On-screen control hints.

The project is still a prototype. The headless integration tests validate the pause/dialogue/quest flow, but a graphical playtest on a desktop is still required before calling the demo finished.

## Controls

- **WASD** — move
- **E** — talk to the nearby resident and advance dialogue
- **ESC** — pause or resume

## Open the project in Godot

1. Download or clone this repository.
2. Install **Godot 4.8**.
3. In Godot Project Manager, choose **Import**.
4. Select this folder's `project.godot`.
5. Run the project with F6/F5.

## Windows demo build

The GitHub Actions workflow validates the project and then exports a Windows x86_64 executable. After the build job succeeds:

1. Open the repository's **Actions** tab.
2. Open the latest successful **Godot validation** run.
3. Download the `over-the-nexus-windows-demo` artifact.
4. Extract it and run `OverTheNexusDemo.exe`.

The Windows artifact is a test build, not a final release. It is produced only after the validation job succeeds.

See the [Crash Town Playtest Guide](docs/PLAYTEST_GUIDE.md) for a step-by-step test checklist.

## The duel engine in the exported build

The native duel engine (`OCGDuel`, built from `native/ocg_gdextension`) loads in
the project from `addons/ocgduel/`, which is generated at build time and is not
committed. See [addons/ocgduel/README.md](addons/ocgduel/README.md). This is
pending PR #79, an open draft: until it merges, main does not load the extension
in the main project.

**The exported Windows demo ships without the duel engine.** The export job runs
on a fresh checkout where the extension has never been built, so there is no
descriptor and no library at export time.

**If you build the extension locally and export, the export still will not load
it.** `export_presets.cfg` sets `binary_format/embed_pck=true`, so the
`.gdextension` descriptor is written inside the pck, and a native library cannot
be loaded from a pck. The build looks finished and then fails at startup with
`GDExtension dynamic library not found`. To get a working export you need
`binary_format/embed_pck=false` and the library beside the executable. Adding an
include filter does not help: the exporter takes the library from the
`[libraries]` entry, not from the filter.

## Duel presentation prototype

A separate card-first duel UI prototype is now available at `scenes/duel/duel_prototype.tscn`. Open that scene in Godot 4.8 and press **F6** to run it. It demonstrates placeholder cards, Life Points, phase navigation, a once-per-turn Normal Summon, and a separate Ace Summon presentation overlay. It is not yet a complete duel rules engine.

See [Duel Prototype Notes](docs/DUEL_PROTOTYPE.md) for its scope and current limitations.

## Project direction

See [Project Direction](docs/PROJECT_DIRECTION.md), [Development Plan](docs/DEVELOPMENT_PLAN.md), [Roadmap](docs/ROADMAP.md), and [Duel Presentation Rules](docs/DUEL_PRESENTATION.md).

## Asset policy

This repository is independent from the existing `over-the-nexus-remake` repository. It does not modify or depend on that repository. The current prototype uses placeholder geometry and original code. Do not add copyrighted game assets unless you have the right to use and redistribute them; document asset provenance.
