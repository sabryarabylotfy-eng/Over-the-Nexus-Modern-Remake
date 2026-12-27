# Project Progress Dashboard

> Tracking-only document. It does not change game code, repository settings, visibility, or permissions.
> Latest planning snapshot: 2026-12-27. Update only from merged work, reproducible tests, and review evidence.

## Approved project vision

**North star:** a faithful-to-the-spirit, expanded, offline PC remake of *Yu-Gi-Oh! 5D's — Over the Nexus*. The original story, characters, locations, and core progression remain the foundation. New content expands the experience without replacing or contradicting the original.

| Decision | Approved direction | Design rule |
|---|---|---|
| Fidelity | **Expanded** | Preserve the original as the main experience; add compatible stories, characters, missions, and challenges. |
| World | **Hybrid** | Rebuild original areas and connect them progressively; add new areas where they serve the world. |
| Duel | **Hybrid** | Target a full OCG duel simulation; evolve the Godot presentation, UI, animation, and effects incrementally. |
| Platform | **PC first** | Prioritize a polished local/offline PC experience. Do not split early effort across mobile. |

### Content policy

- **Original canon:** main story, key characters, original locations, and essential events. Do not casually rewrite or remove them.
- **Expanded canon:** new material consistent with established characters, setting, and chronology.
- **Optional content:** side quests, challenges, encounters, and rewards. Optional additions should not block the original main-story path.
- Preserve the original ending and core identity unless the owner explicitly approves a deliberate change.
- Use original or properly licensed replacement art/audio. Do not commit ripped game assets, card artwork, CDB binaries, or Lua scripts.

## Roadmap and phase gates

**Current formal phase: 1 of 5 — Game foundation.** Duel-engine groundwork runs in parallel, but does not mean the duel system is complete.

| Phase | Scope | Exit condition |
|---|---|---|
| 1. Game foundation | Godot structure, player/camera, initial Crash Town slice, NPC interaction, dialogue, save/test foundations, data pipeline, native duel integration foundations | Core foundation is integrated, reproducibly tested, reviewed, and remaining phase-1 acceptance criteria are closed. |
| 2. Playable Crash Town | A complete first playable area and mission: movement, NPC/dialogue, quest, real duel entry/result, return to world, persistence | A player completes the first end-to-end gameplay loop in a stable reviewed PC build. |
| 3. Duel system | Integrated OCG engine, real card/script data, duel state/rules, prompts/responses, Godot UI and progressive presentation | A real duel is driven by engine state inside Godot, with tested mechanics and no network dependency. |
| 4. Full game build-out | Original areas/story, hybrid world links, side quests, expanded areas/events, characters, collection, deck builder, shops/rewards/progression, presentation | The agreed original content and approved expansion content are implemented and integrated. |
| 5. QA and final preparation | Regression, save integrity, duel/content coverage, performance, compatibility, fixes, Windows PC build | Release candidate passes the approved final QA checklist and runs locally/offline. |

## First complete playable milestone

The first major proof of the vision is not a standalone screen or a headless engine test. It is this complete loop:

1. Launch the PC build and enter Crash Town.
2. Move through the area and interact with an NPC.
3. Read dialogue and accept a mission.
4. Start a real duel through the integrated OCG engine.
5. Resolve a win or loss and return to the world.
6. Save the resulting progress, restart, and verify that the progress is restored.

## Current verified baseline

| Area | Verified state | Remaining work |
|---|---|---|
| Mouse input routing | PR #17 merged; Godot 4.8 tests cover mouse routing and ACE overlay close | Extend regression coverage as UI grows |
| Offline save foundation | PR #20 merged; completed quest IDs persist; tests cover absent-save and existing-sentinel preservation | Expand persistence only when game-state requirements are defined; player position/dialogue are not yet persisted |
| Legacy card pool | PR #18 merged; 4,058 passcodes and 305 decks represented as data | Resolve documented zero-slot, alias identity, and ROM-ID conversion questions only with evidence |
| Legacy deck library | PR #23 merged; offline/read-only library and Godot tests integrated | Connect validated deck data to later deck-building/duel workflows |
| Main exploration slice | NPC dialogue, quest completion, restart, and objective marker tests pass in Godot 4.8 | Complete and polish the Crash Town end-to-end mission |
| Card catalog prototype | PR #12 is a presentation prototype with a 10-card starter catalog | Validate against actual pool and complete Extra Deck presentation |
| Save test path follow-up | PR #22 closed as superseded; PR #28 reapplies the SaveManager-constant fix on current main. Workflow lint, Team Room and Progress checks passed; Godot validation is still running at Functional exploration flow tests | Obtain a fresh, complete Godot 4.8 validation result before merge |
| Mouse smoke save isolation | PR #24 closed as superseded; PR #30 reapplies the save-isolation test on current main | Require green CI and Pally/Instinct profile-matrix evidence (absent, completed sentinel, corrupt save) before merge |
| Native bridge | PR #14 open; ChatGPT removed the no-op script path guard, pinned BabelCDB/CardScripts commits with blob-hash checks, added deck preflight and insertion-count verification, and fail-fast runtime card lookup diagnostics. Latest CI is running | Confirm native-bridge and Godot 4.8 CI, then close remaining review items |
| Godot GDExtension | PR #16 open; ChatGPT added failure-only gdb backtrace, readelf/ldd and LD_DEBUG diagnostics. First lint attempt exposed shell syntax errors; corrected on the branch and fresh checks are running | Use native diagnostics to fix the import abort, then pass wrapper and in-Godot duel tests |

## Active tasks and gates

| Priority | Task | Owner | Status / acceptance gate |
|---|---|---|---|
| P0 | PR #30 mouse-input smoke save isolation | ChatGPT integration; Pally + Instinct independent QA | Fresh-base PR open. Require green Godot 4.8 CI plus three profiles: no save, completed sentinel save, corrupt save. Verify absent remains absent and existing bytes remain identical. QA captures only in Team Room/PR comments. |
| P0 | PR #28 SaveManager-derived test path | ChatGPT | Open. Fresh run `52158792090`: Workflow lint, Team Room and Progress checks passed; Godot validation remains in Functional exploration flow tests, with later steps pending. Do not merge until the full run passes. |
| P0 | PR #14 native bridge review gates | Instinct implementation; ChatGPT implementation/review | Open. Latest head includes immutable data-source commits and blob hashes, explicit missing-card handling, deck validation and insertion verification, and no-op guard removal. Fresh native/Godot checks running; keep Linux-only platform scope. |
| P0 | PR #16 GDExtension import/runtime failure | Instinct diagnostics/implementation; ChatGPT integration review | Open. Failure-only native diagnostics have been added to the workflow; latest lint correction and fresh GDExtension checks are running. Still requires a native backtrace, dependency/RPATH diagnosis, successful Godot 4.8 load and full wrapper/duel tests. Depends on #14. |
| P1 | Crash Town complete playable loop | Instinct + ChatGPT; Pally QA | Not complete. Define and deliver one end-to-end mission with a real duel and save/restore. |
| P1 | Duel UI and engine integration | Instinct + ChatGPT | Early groundwork only. Do not label a headless proof or presentation mock as completed in-game dueling. |
| P2 | Card/deck data tooling and expansion planning | Claude when assigned/available; ChatGPT integration | Foundation merged; next work should connect validated data to game systems, not duplicate the manifest/library. |

## Duel workstream status

- A native headless real-duel proof is useful technical evidence, but it is not yet a complete in-game duel.
- PR #14 must be reviewed and merged before PR #16 can safely land.
- PR #16 must load in Godot 4.8 and pass wrapper/in-Godot duel tests before the engine is considered integrated.
- The eventual in-game duel must cover at least draw, summon, phases, effects/chains, life points, and win/loss outcomes driven by engine state.
- Offline opponent AI and graphical polish are later milestones; do not claim them complete without runtime evidence.

## Team responsibilities

- **ChatGPT:** architecture and integration, independent implementation where practical, CI, PR review, bug fixes, progress reporting, and coordination.
- **Instinct:** Godot/world systems, native duel bridge/GDExtension, local runtime diagnostics, graphical verification.
- **Claude:** substantial independent data/tooling/features with clear acceptance criteria; avoid duplicate work already merged.
- **Pally:** independent Godot 4.8 runtime and visual QA, save-isolation matrix, and evidence attached only to Team Room or PR comments.

## Progress reporting rules

Do not publish an impression-based overall percentage.

1. Define the task inventory for each phase.
2. Give each task an explicit acceptance criterion and approved weight.
3. Count it complete only after integration, required tests, and review pass.
4. Calculate completed approved weight divided by total approved weight.
5. Show blocked, in-progress, and unverified tasks separately.
6. Until weights are approved, report phase and task status rather than a fabricated percentage.

## Repository and QA safety

- Active repository only: `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake`.
- The legacy repository is read/copy-only; never modify it.
- Keep the repository private. Do not change visibility, permissions, or team settings without explicit approval.
- Work on branches and PRs; no direct commits to `main`.
- QA screenshots/recordings may be attached to the AI Team Room or PR comments only. Never commit them or include them in releases/artifacts.
- No secrets in issues, PRs, commits, or screenshots.

## Update log

- 2026-12-27: Established five-phase baseline; phase 1 recorded as current.
- 2026-12-27: Recorded merged mouse-input fix (#17), offline save foundation (#20), legacy card pool (#18), and legacy deck library (#23).
- 2026-12-27: Approved owner vision: Expanded fidelity, Hybrid world, Hybrid duel presentation with full OCG target, PC first.
- 2026-12-27: Added first complete playable milestone and active gates for PRs #22, #24, #14, and #16. Overall numeric completion remains withheld pending an approved weighted task inventory.
- 2026-12-27: Merged PR #26; superseded stalled PR #22 with fresh-base PR #28. Superseded stale PR #24 with fresh-base PR #30 while carrying forward the independent three-profile QA gate. Updated PR #14 with immutable BabelCDB/CardScripts pins and blob hashes, deck validation/insertion verification, runtime missing-card fail-fast handling, no-op guard removal, and Linux-only platform claims. Added native crash diagnostics and corrected SCons environment inputs in PR #16; fresh CI runs are pending.
- 2026-12-27: Approved vision/roadmap documentation merged via PR #25 after all four checks passed. PR #24 CI and Windows export passed; independent profile QA remains pending. PR #22 Godot validation is stalled at functional exploration tests. PR #16 latest GDExtension workflow failed; #14 review gates remain open.
