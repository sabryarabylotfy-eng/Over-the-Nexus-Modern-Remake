# Project Progress Dashboard

> Tracking-only document. This page does not change game code, architecture, build workflows, repository settings, or permissions.
> Status snapshot: 2026-12-27. Update only when supported by merged work, reproducible tests, and QA evidence.

## Overall project

**Current formal phase: 1 of 5 — Game foundation.**

A reliable overall percentage is intentionally **not published yet**. The full task inventory, acceptance criteria, and weights have not yet been agreed. A guessed percentage would be misleading.

| Phase | Scope | Current status | Exit condition |
|---|---|---|---|
| 1. Game foundation | Godot structure, player/camera, initial Crash Town, NPC interaction, dialogue, technical foundations | **In progress** | Core foundation is integrated, tested, and reviewed; remaining phase-1 acceptance criteria are closed |
| 2. Playable Crash Town | Complete first playable area and first mission, interactions, movement, menus, polish | Not formally started | Player completes the opening mission end-to-end in a stable, reviewed build |
| 3. Duel system | Offline OCG core, card database/scripts, duel state, rules, UI integration | **Early technical groundwork; not complete** | Real cards/scripts load through the integrated Godot bridge and real duel actions/effects are driven by engine state |
| 4. Full game build-out | Characters, animation, audio, areas, missions, saves, expanded duels | Not started | Planned game content and systems are implemented and integrated |
| 5. QA and final preparation | Regression, performance, compatibility, fixes, Windows build | Not started | Release candidate passes the agreed final QA checklist |

## Duel development progress

The duel workstream runs alongside the main game plan. A successful headless engine proof or a visual prototype is not the same as a complete in-game duel system.

| Workstream | Current evidence/status | Completion rule |
|---|---|---|
| Duel-field visual design | Not yet evidenced as a reviewed, complete layout; design is planned in parallel | All required zones and HUD are represented and reviewed at target resolutions |
| Card catalog foundation | PR #12 contains an initial 10-card manifest and presentation prototype; Pally passed visual QA on commit `176a2707b0ef9540f31a78dbdd6cd616b15d1e75`. UI summon remains explicitly presentation-only | Catalog data is validated against the pinned compatible database/scripts and all intended cards are surfaced in UI |
| OCG core and real data | Instinct reports Linux and Windows core builds for `edo9300/ygopro-core` revision `e09e644dc833a73aec384355e7d2bc9187c4d329`; ABI 11.0. Real BabelCDB data (14,808 cards) and Project Ignis scripts (13,600) completed multi-seed headless duel proofs | Reproducible pinned build and real card/script loading are integrated and covered by maintained tests |
| Native C bridge | Draft implementation is in PR #14, branch `instinct/ocg-bridge`, commit `cae67e3fbdd3d4cd782f96856bf3212f7b9a353b`. It wraps core lifecycle, card/script readers, messages and responses; its headless real-data proof is reported for 12 seeds. PR is open and not merged | Code review, maintained automated native tests/CI, and platform/build strategy are accepted |
| Godot GDExtension | **Not yet demonstrated.** PR #14 is a C bridge, not a Godot extension | Godot 4.8 loads the extension and exchanges real duel messages through a tested API |
| Real duel mechanics in game | Current Godot prototype summon is presentation-only; the native bridge proof is headless and separate from game runtime | Draw, summon, phases, effects, chains, LP and outcomes are driven by engine state inside Godot |
| Offline opponent AI | Not yet demonstrated as an in-game feature | Local AI can complete a duel without network access |
| Duel QA | Pally passed the visual QA scope of PR #12 on `176a270`; this validates presentation only, not real engine integration | Reproducible tests and graphical evidence cover the integrated duel flow |

## Current review gates and known follow-ups

- PR #12: Pally's visual re-test passed on `176a270` at 1280×720 and 640×360; all ten card identities are in the catalog, but only six Main Deck buttons plus the Stardust presentation surface are visible. Three Extra Deck cards still need a dedicated display surface. The summon remains presentation-only.
- PR #14: native C bridge is a separate, unmerged PR. Its PR description says native build/test is not yet part of CI. Review its API, error handling, build reproducibility, Windows strategy, and test coverage before merge.
- Pally also reported that real mouse clicks on duel UI buttons are intercepted by full-screen controls in DialogueManager/QuestManager; this is a separate pre-existing issue and needs a dedicated fix and QA.
- Duel UI hint text overlaps a status line at smaller resolutions; cosmetic follow-up.
- The C bridge does not yet constitute a Godot GDExtension. Keep that as a distinct milestone and do not mark Godot integration complete.
- Keep QA screenshots/recordings attached only to the AI Team Room or PR comments; never commit them or include them in releases/artifacts.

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

- 2026-12-27: Initial dashboard baseline created. Formal project phase recorded as 1 of 5. Numeric completion withheld until a weighted, acceptance-based task inventory exists.
- 2026-12-27: Updated duel status from Instinct's PR #14 and real-data headless proof, and Pally's PR #12 visual QA. Clarified that the C bridge is not yet a Godot GDExtension and that duel UI remains presentation-only.
