# Project Progress Dashboard

> Tracking-only document. This page does not change game code, architecture, build workflows, repository settings, or permissions.
> Status snapshot: 2026-12-27. Update this page only when supported by merged work, reproducible tests, and QA evidence.

## Overall project

**Current formal phase: 1 of 5 — Game foundation.**

A reliable overall percentage is intentionally **not published yet**. The project does not yet have a complete, agreed inventory of phase tasks with acceptance criteria and weights. Showing a guessed percentage would be misleading.

| Phase | Scope | Current status | Exit condition |
|---|---|---|---|
| 1. Game foundation | Godot structure, player/camera, initial Crash Town, NPC interaction, dialogue, technical foundations | **In progress** | Core foundation is integrated, tested, and reviewed; remaining phase-1 acceptance criteria are closed |
| 2. Playable Crash Town | Complete first playable area and first mission, interactions, movement, menus, polish | Not formally started | A player can complete the opening mission end-to-end in a stable, reviewed build |
| 3. Duel system | Offline OCG core, card database/scripts, duel state, rules, UI integration | Early technical groundwork only; not formally complete | Real cards and scripts load; real duel actions/effects are processed through the integrated engine |
| 4. Full game build-out | Characters, animation, audio, areas, missions, saves, expanded duels | Not started | Planned game content and systems are implemented and integrated |
| 5. QA and final preparation | Regression, performance, compatibility, fixes, Windows build | Not started | Release candidate passes the agreed final QA checklist |

## Duel development progress

The duel workstream runs alongside the main game plan. Early engine research/build experiments do **not** mean the duel system or duel field is complete.

| Workstream | Current evidence/status | Completion rule |
|---|---|---|
| Duel-field visual design | Planned to start in parallel with engine work | Layout reviewed at target resolutions; all required zones and HUD are represented |
| Card catalog foundation | Initial 10-card manifest and presentation prototype exist in PR #12; not yet a rules engine | Catalog data validated against compatible database and scripts |
| OCG core | Linux native core build and synthetic headless test reported; real database/script compatibility remains open | Pinned compatible core, database and scripts load and execute reproducibly |
| Godot native bridge | Not yet demonstrated | Godot 4.8 GDExtension loads and exchanges real duel messages |
| Real duel mechanics | Current prototype summon is presentation-only | Draw, summon, phases, effects, chains, LP and outcomes are driven by real engine state |
| Offline opponent AI | Not yet demonstrated | Local AI can complete a duel without network access |
| Duel QA | In progress as a verification workstream | Reproducible tests and graphical evidence cover the integrated duel flow |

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
- Duel development board: field design, card data, OCG core, Lua/database compatibility, Godot bridge, mechanics, AI and duel QA.
- Link existing issues and pull requests instead of creating duplicate work.
- QA screenshots/recordings belong only as attachments to the AI Team Room or PR comments. Do not commit them or include them in releases/artifacts.
- Keep the repository private and do not change repository or team permissions as part of progress tracking.

## Update log

- 2026-12-27: Initial dashboard baseline created. Formal project phase recorded as 1 of 5. Numeric completion withheld until a weighted, acceptance-based task inventory exists.
