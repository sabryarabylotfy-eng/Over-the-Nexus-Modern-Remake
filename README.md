# Over the Nexus — Modern Remake

An independent Godot 4 prototype inspired by *Yu-Gi-Oh! 5D's: Over the Nexus*.

## Repository visibility and project status

**This GitHub repository is public.** Its source code, issues, pull requests, and project documentation can be viewed publicly.

The remake remains a personal, independent fan project for private enjoyment and development. Public repository visibility does **not** mean the project is an official product, that copyrighted game assets are included or licensed, or that a distributable release is being offered. Please do not upload or redistribute copyrighted game assets without the necessary rights.

## Current playable slice

The game opens on a title screen, and the first exploration slice sits behind it:

- A title screen with New Game, Continue, Duel Log, Settings, About and Quit; Continue is dimmed until a save exists, and Duel Log says duel history is not built (`docs/MAIN_MENU.md`). Settings holds the interface language: the game opens in English and switches to Arabic, right to left, with the choice kept between launches.
- A dialogue panel of its own (`scenes/ui/dialogue_box.tscn`), with a gold name plate, a portrait slot and body text that types itself in. It has no advance sound and no portrait art yet.
- Third-person placeholder character with a follow camera.
- WASD movement and collision against the town buildings and outer boundaries.
- A marked road leading from the starting area toward the old garage.
- A resident NPC with an interaction prompt and multi-line dialogue.
- The first objective: **Find the old garage**.
- A visible garage marker while the objective is active; entering the destination completes the objective.
- Pause menu with Resume, Restart Demo, and Quit Game.
- On-screen control hints.

## Controls

- **Arrow keys / mouse** — choose a row on the title screen, Enter or A to accept
- **WASD** — move
- **E** — talk to the nearby resident and advance dialogue
- **ESC** — pause or resume, or close the dialogue and the title screen's panels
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

**Important:** the current Windows export embeds the project resources inside `OverTheNexusDemo.exe` (`binary_format/embed_pck=true`). The current GitHub Actions artifact contains the executable only; there is no separate `.pck` file to place beside it. This describes the current export preset and workflow, not the still-open external-PCK proposal in PR #90. The OCG native GDExtension DLL is not included in this demo artifact, so this export is not proof of a Windows OCG duel runtime.

See the [Crash Town Playtest Guide](docs/PLAYTEST_GUIDE.md) for a step-by-step test checklist.

## Duel presentation prototype

A separate card-first duel UI prototype is now available at `scenes/duel/duel_prototype.tscn`. Open that scene in Godot 4.8 and press **F6** to run it. It demonstrates placeholder cards, Life Points, phase navigation, a once-per-turn Normal Summon, and a separate Ace Summon presentation overlay. It is not yet a complete duel rules engine.

See [Duel Prototype Notes](docs/DUEL_PROTOTYPE.md) for its scope and current limitations.

## Project direction

See [Project Direction](docs/PROJECT_DIRECTION.md), [Development Plan](docs/DEVELOPMENT_PLAN.md), [Roadmap](docs/ROADMAP.md), and [Duel Presentation Rules](docs/DUEL_PRESENTATION.md).

## Asset policy

This repository is independent from the existing `over-the-nexus-remake` repository. It does not modify or depend on that repository. The current prototype uses placeholder geometry and original code. Do not add copyrighted game assets unless you have the right to use and redistribute them; document asset provenance.

## Native duel engine integration

The repository contains a seat-aware OCG GDExtension wrapper. The native binary,
its generated `.gdextension` descriptor, and the pinned card database/Lua scripts
are build-time inputs; they are not committed. The CI workflow builds the Linux
x86_64 extension from pinned sources, stages card data only inside the runner,
loads the extension in the main project, and verifies one seat-owned response
followed by a distinct engine prompt.

This is an integration smoke, not a finished player-facing duel: it does not
prove a full human match, the NPC-to-duel campaign loop, or a complete win/loss
return-and-save cycle. The runtime boundary is seat-only: GDScript reads via
`OCGDuelSession.poll_seat()` and answers via `OCGDuelSession.answer()`;
raw `process()`, `respond()`, and viewer-number query methods are not part of
the GDScript-facing wrapper API.

The Windows export preset embeds the PCK inside the executable
(`binary_format/embed_pck=true`), so there is no separate `.pck` to place beside
it; a native duel library would still ship beside the executable. The
external-PCK route that a sidecar native library would want is still an open
proposal, not what the preset does today. And the current Windows demo export
job does not build, stage, or smoke-test the Windows OCG DLL and its runtime
dependencies, so do not treat the ordinary Windows demo artifact as containing a
working duel engine until that separate packaging proof passes.

The pinned `ocg/cards.bin` and `ocg/scripts/` are ignored staging paths.
Never upload the card database, Lua scripts, or extracted copyrighted artwork
to the public repository or CI artifacts.
