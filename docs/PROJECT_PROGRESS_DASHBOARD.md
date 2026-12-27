# Project Progress Dashboard

> Tracking-only document. It does not change game code, repository settings, visibility, or permissions.
> Status snapshot: 2026-12-27. Update only from merged work, reproducible tests, and review evidence.

## Overall project

**Current formal phase: 1 of 5 — Game foundation.**

A reliable overall percentage is intentionally **not published**. The complete task inventory, acceptance criteria, and weights have not yet been agreed. A guessed percentage would be misleading.

| Phase | Scope | Current status | Exit condition |
|---|---|---|---|
| 1. Game foundation | Godot structure, player/camera, initial Crash Town, NPC interaction, dialogue, technical foundations | **In progress** | Core foundation is integrated, tested, and reviewed; remaining phase-1 acceptance criteria are closed |
| 2. Playable Crash Town | Complete first playable area and first mission, interactions, movement, menus, polish | Not formally started | Player completes the opening mission end-to-end in a stable, reviewed build |
| 3. Duel system | Offline OCG core, card database/scripts, duel state, rules, UI integration | **Early technical groundwork; not complete** | Real cards/scripts load through the integrated Godot bridge and real duel actions/effects are driven by engine state |
| 4. Full game build-out | Characters, animation, audio, areas, missions, saves, expanded duels | Not started | Planned game content and systems are implemented and integrated |
| 5. QA and final preparation | Regression, performance, compatibility, fixes, Windows build | Not started | Release candidate passes the agreed final QA checklist |

## Verified progress since the baseline

| Area | Verified state | What remains |
|---|---|---|
| Mouse input routing | PR #17 merged; Godot 4.8 tests cover real mouse routing and ACE overlay close | Continue regression coverage as new UI is added |
| Offline save foundation | PR #20 merged; completed quest IDs persist locally; functional tests prove both absent-save and existing-save preservation | Expand persistence later to additional approved game state; no player position/dialogue persistence yet |
| Legacy card pool | PR #18 merged; 4,058 passcodes and 305 decks are represented as data; dedicated Godot 4.8 CI is active | Resolve the documented zero-slot, alias identity, and ROM-ID conversion questions only with evidence |
| Main exploration slice | NPC dialogue, quest completion, restart, and objective marker tests pass in Godot 4.8 | Continue expanding the playable Crash Town mission and world |
| Card catalog prototype | PR #12 remains a presentation prototype with a 10-card starter catalog | Validate against the game's actual pool and complete Extra Deck presentation |
| Native bridge | PR #14 remains open; native bridge CI is green, but review gates on immutable data pins and defensive validation remain | Close code-review gates and merge only after the base branch is current |
| Godot GDExtension | PR #16 remains open; core/bridge/extension compile, but Godot import still aborts with exit 134 on the latest checked head | Capture a native backtrace, verify ELF dependencies/RPATH, fix import, and pass wrapper + duel tests inside Godot |

## Duel development progress

The duel workstream runs alongside the main game plan. A headless engine proof or a visual prototype is not the same as a complete in-game duel system.

| Workstream | Current evidence/status | Completion rule |
|---|---|---|
| Duel-field visual design | Not yet evidenced as a reviewed, complete layout | All required zones and HUD are represented and reviewed at target resolutions |
| Card catalog and legacy data | PR #12 is a presentation prototype; PR #18's 4,058-passcode manifest is merged | Catalog, deck definitions, and card metadata are connected to the actual duel runtime |
| OCG core and real data | Pinned core/data/scripts have been used in native headless proofs | Reproducible pinned build and real card/script loading are integrated and maintained by CI |
| Native C bridge | PR #14 is open; native bridge workflow is green but review gates remain | Defensive API, immutable inputs, native tests, and accepted build strategy |
| Godot GDExtension | PR #16 is open; latest import attempt aborts before wrapper tests | Godot 4.8 loads the extension and exchanges real duel messages through a tested API |
| Real duel mechanics in game | Current Godot summon remains presentation-only; native proof is headless | Draw, summon, phases, effects, chains, LP, and outcomes are driven by engine state inside Godot |
| Offline opponent AI | Not yet demonstrated as an in-game feature | Local AI completes a duel without network access |
| Duel QA | Existing visual QA covers presentation, not engine integration | Reproducible tests and graphical evidence cover the integrated duel flow |

## Current review gates and follow-ups

- PR #12: presentation-only. The 10-card catalog does not yet prove the legacy pool or engine integration; three Extra Deck cards still need a dedicated display surface.
- PR #14: do not merge until immutable BabelCDB/CardScripts inputs and hashes, lookup/deck validation, and the remaining defensive checks are complete.
- PR #16: the latest GDExtension run still aborts during Godot import. The corrected CardScripts extraction path fixed a test-harness collision but did not resolve the abort. Require a native backtrace and runtime dependency/RPATH evidence.
- The save system currently persists completed quest IDs only. Active dialogue, active objectives, and player position remain transient by design.
- Keep QA screenshots/recordings attached only to the AI Team Room or PR comments; never commit them or include them in releases/artifacts.
- The legacy repository remains read-only. Do not add extracted game artwork, CDB binaries, or Lua scripts to the new repository.

## How progress percentages will be calculated

Do not assign percentages by impression or by the existence of a screen, mockup, branch, or prototype.

1. Break each phase/workstream into explicit tasks.
2. Give every task a clear acceptance criterion and an agreed weight.
3. Count a task as complete only after implementation is integrated and its required tests/review pass.
4. Calculate: **completed task weight ÷ total approved task weight × 100**.
5. Show blocked, in-progress, and unverified work separately; do not count them as complete.
6. Recalculate when the task inventory or accepted evidence changes, and record the date of the snapshot.

Until the task inventory and weights are approved, show phase status rather than a fabricated numeric percentage.

## Team workflow

Use the GitHub task boards as the operational source of truth:

**Backlog → Ready → In Progress → Review / QA → Done**

- Main project board: world, player, NPCs, dialogue, missions, UI, saves, integration and overall QA.
- Duel development board: field design, card data, OCG core, Lua/database compatibility, native bridge, Godot extension, mechanics, AI and duel QA.
- Link existing issues and pull requests instead of creating duplicate work.
- Keep the repository private and do not change repository or team permissions as part of progress tracking.

## Update log

- 2026-12-27: Initial dashboard baseline created; formal project phase recorded as 1 of 5.
- 2026-12-27: Updated with merged mouse-input fix, offline save foundation, and legacy card-pool manifest; recorded current native bridge/GDExtension blockers. Numeric completion remains withheld pending approved task weights.
