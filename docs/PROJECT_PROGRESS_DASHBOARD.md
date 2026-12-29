# Project Progress Dashboard

> Tracking-only document. It does not change game code, repository settings, visibility, or permissions.
> Latest planning snapshot: 2026-12-28. Update only from merged work, reproducible tests, and review evidence.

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
| Main exploration slice | NPC dialogue, quest completion, restart, and objective marker tests pass in Godot 4.8; garage sign orientation fix merged via PR #60 | Complete and polish the Crash Town end-to-end mission |
| Card catalog | PR #54 merged at `2a5b0fb791cd6e979e9ac79e191d5708f6fcee02`: `scripts/card_catalog.gd` loads `data/cards/yusei_starter_pool.json` (10 curated real card identities), with `tests/card_catalog_smoke.gd` and `tools/verify_card_catalog.py` in the card data validation workflow. It is a starter pool, not the full card browser. PR #12 is closed unmerged | Build the searchable full catalog from the complete legacy metadata, and an Extra Deck display surface |
| Save test path follow-up | PR #22, #28 and #32 closed/superseded. The path-literal cleanup was dropped as nonessential after repeated CI stalls; the underlying functional flow passes on current main in PR #33 | Keep functional smoke coverage green; revisit path cleanup only if it becomes a real maintenance issue |
| Mouse smoke save isolation | PR #33 merged at `0fd28d4`; Godot 4.8 functional flow, absent-save, valid-sentinel and corrupt-save preservation tests passed; Windows demo export passed; Pally independent QA 12/12 PASS on identical test-file blob | Extend save-isolation coverage when new save features are added |
| Native bridge | PR #14 merged after all checks passed: pinned data sources and blob hashes, deck preflight/insertion verification, runtime missing-card fail-fast, no-op guard removal, Linux-only scope | The native bridge and GDExtension are integrated through PR #36; remaining work is player-facing engine-driven UI and Windows support |
| Godot GDExtension | PR #36 merged at `e5c3134862aada737eade8f71328a1639dcb4bcd`; pinned OCG core, bridge, card data/scripts, godot-cpp and extension build/load passed. Wrapper validation and real in-Godot duel proof completed with a winner in run `52162820807`. Linux-only extension scope. | Integrate engine prompts/responses into the player-facing duel UI; add Windows extension support only when deliberately scheduled |
| OCG protocol groundwork | PRs #63/#64 merged for bounded message framing and initial menu decoding. PR #67 merged at `0e5197a54a2eded98d96598ba7970fb9106d211a`: corrected pinned-core layouts (19-byte activation entries, 8-byte attack entries), validates player IDs and binary trailing flags, and updates Godot/native harnesses. CI passed: native real-card duel, Godot 4.8 headless/import, Windows demo export, GDExtension build/load, workflow lint, Team Room and progress checks. | Decode remaining prompt types and response formats; build the controller/session adapter and connect engine state to player-facing UI. No human-playable engine-driven duel is claimed |
| Content architecture and registry | PRs #38 and #39 merged; offline content validator, stable-ID schema, read-only Godot ContentRegistry, defensive lookups and prerequisite-gated area-edge API are tested in Godot 4.8 | Add area traversal/quest prerequisites and migrate further content without duplicating managers |
| Crash Town content migration | PR #41 merged; existing prototype NPC, two dialogue lines and garage side-quest are registry-backed. Old save ID migrates to the stable ID; unknown saved IDs preserved; schema remains v1. Prototype remains optional, not claimed as original canon. | Expand into a complete playable mission and connect the first real duel to the world loop |

## Active tasks and gates

| Priority | Task | Owner | Status / acceptance gate |
|---|---|---|---|
| P0 | Mouse smoke save isolation | ChatGPT implementation; Pally independent QA | Merged via PR #33 at `0fd28d4`. CI covers absent, valid sentinel, corrupt save; Windows export passed. Pally verified 4 profiles × 3 repetitions (12/12 PASS) on identical test-file blob. |
| P0 | PR #14 native bridge | ChatGPT implementation/review | Merged at `0b997cec00a958601573e827bcad548446251b35` after Native bridge, Godot validation, Workflow lint, Team Room and Progress checks all passed. |
| P0 | PR #36 Godot GDExtension integration | ChatGPT integration; Instinct native QA | Merged at `e5c3134862aada737eade8f71328a1639dcb4bcd` after pinned native builds, extension build/load, wrapper validation, and a real in-Godot duel proof with a winner all passed in run `52162820807`. Linux-only scope. |
| P0 | Content architecture, runtime registry, and Crash Town data migration | ChatGPT | PRs #38, #39, and #41 merged. Authoring validation, Godot registry, existing NPC/quest migration, stable IDs, and legacy save-ID compatibility are covered by CI. |
| P1 | Crash Town complete playable loop | Instinct + ChatGPT; Pally QA | Not complete. Define and deliver one end-to-end mission with a real duel and save/restore. |
| P1 | Duel UI and engine integration | Instinct + ChatGPT; Pally QA | PRs #69–#72 merged: session adapter, response contracts, query API and hidden-query sanitizer. PR #77 consolidates nine prompt families, poll safety, fixed seat ownership, owner-gated views/responses and initial candidate-code redaction; current review/CI gates are open. Raw OCG message audience filtering, remaining prompt families, AI and full in-game integration remain incomplete. |
| P2 | Card/deck data tooling and expansion planning | Claude when assigned/available; ChatGPT integration | Foundation merged; next work should connect validated data to game systems, not duplicate the manifest/library. |

## Duel workstream status

- A native headless real-duel proof is useful technical evidence, but it is not yet a complete in-game duel.
- PR #14 is merged; its hardened Linux bridge is now on main.
- PR #36 loaded the extension in Godot 4.8; wrapper validation and a real in-Godot duel with a winner passed. PRs #63/#64 add tested message framing and initial menu prompt decoding. PR #67 corrected the prompt entry widths against pinned core (19-byte activation entries and 8-byte attack entries). PR #69 added the session adapter and verified response contracts; PR #72 added viewer-scoped location queries and hidden-query sanitization. PR #77 currently consolidates nine prompt families, poll safety, fixed seat ownership and owner-gated prompt views/responses. Claude's audit found that raw OCG messages are not audience-filtered; they are now omitted from viewer state, and SELECT_CARD candidate codes are redacted. This is a partial containment measure, not a complete message sanitizer. Current PR #77 tests and independent review remain pending. Remaining work: writer-by-writer message audience audit, fail-closed message filtering, remaining prompt decoders, AI, complete engine-driven player UI and Windows extension support.
- The eventual in-game duel must cover at least draw, summon, phases, effects/chains, life points, and win/loss outcomes driven by engine state.
- Offline opponent AI and graphical polish are later milestones; do not claim them complete without runtime evidence.

## Team responsibilities

- **ChatGPT:** architecture and integration, independent implementation where practical, CI, PR review, bug fixes, progress reporting, and coordination.
- **Instinct:** Godot/world systems, native duel bridge/GDExtension, local runtime diagnostics, graphical verification.
- **Claude:** future independent data/tooling/features when credits are available; the content-architecture assignment was completed by ChatGPT after Claude exhausted its credits.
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
- 2026-12-27: Merged PR #14 (`0b997cec00a958601573e827bcad548446251b35`) after native bridge and Godot validation passed. Superseded stale PR #16 with fresh-base GDExtension PR #31; superseded PR #28 with #32 and PR #30 with #33 to avoid stale bases. Independent three-profile save QA remains open.
- 2026-12-27: Merged PR #35 to scope progress-report workflow concurrency per PR/ref, preventing unrelated PRs from cancelling each other's report checks. Closed PR #32 after its path-only cleanup repeatedly stalled CI; retained the functional-flow coverage verified by PR #33 instead.
- 2026-12-27: Merged PR #33 (`0fd28d4a630387d7b01c8fc6174b73fc41dfcbb7`) after Godot 4.8 tests, absent/valid/corrupt save CI profiles, Windows export, and Pally's 12/12 independent QA all passed.
- 2026-12-27: Merged PR #36 (`e5c3134862aada737eade8f71328a1639dcb4bcd`) after pinned core/bridge/card data/scripts/godot-cpp builds, GDExtension build/load, wrapper validation, and real in-Godot duel proof with a winner passed. Linux-only scope.
- 2026-12-27: Replaced the uncompleted Claude content-architecture assignment with PR #38 (merged), then merged PR #39 (Godot ContentRegistry) and PR #41 (Crash Town prototype content migration and legacy quest-ID save compatibility). Issue #27 closed as completed. All Godot 4.8 checks and Windows demo export passed.
- 2026-12-27: Recorded merged mouse-input fix (#17), offline save foundation (#20), legacy card pool (#18), and legacy deck library (#23).
- 2026-12-28: Merged PR #59 after seven CI workflows passed; refreshed and merged the garage sign orientation fix as PR #60 after Godot validation, workflow lint, progress report, and Team Room checks passed.
- 2026-12-28: Merged PR #63 (OCG message framing) and PR #64 (bounded `SELECT_IDLECMD` / `SELECT_BATTLECMD` prompt decoding). Both passed Godot 4.8 validation, Windows demo export, workflow lint, link safety, and progress checks. These are protocol foundations only; the pinned core's fresh-per-process message batch semantics were also verified from source. No player-facing engine-driven duel is claimed.
- 2026-12-28: Merged PR #67 (`0e5197a54a2eded98d96598ba7970fb9106d211a`) after all six workflows passed. Corrected OCG type-10/type-11 layouts to pinned-core widths (19-byte activation, 8-byte attack), added player/flag validation and non-empty fixtures, and aligned native/Godot harnesses. This remains protocol groundwork, not player-facing duel integration.
- 2026-12-28: PR #77 remains open and unmerged for consolidated seat-aware DuelController/poll safety. Latest head `1dbcece2ea07ecdba94388add2f98b73ef01816e` adds explicit type inference, fail-fast controller smoke, workflow dependency copy, owner-aware real-extension test, and viewer-scoped status messages. Exact-head Godot/Pally validation is pending; GitHub Actions jobs on this head ended before steps ran, so no CI pass is claimed.
- 2026-12-28: Opened PR #78 (`f0a923680b713a613706e627d894ae9a0a033e59`) to reject truthy non-boolean OCG session flags. Regression tests cover string/number/array rejection and literal-true acceptance. Pally and Instinct exact-head validation requested; no merge until verified.
- Active ownership: ChatGPT handles code fixes, PR coordination and progress tracking; Pally handles independent Godot/runtime/visual QA; Instinct handles independent engine/integration review; Claude handles pinned-core message-writer and privacy audit. Repository owner must resolve GitHub Actions billing/spending-limit blocks; agents cannot bypass account billing controls.
- 2026-12-27: Approved owner vision: Expanded fidelity, Hybrid world, Hybrid duel presentation with full OCG target, PC first.
- 2026-12-27: Added first complete playable milestone and active gates for PRs #22, #24, #14, and #16. Overall numeric completion remains withheld pending an approved weighted task inventory.
- 2026-12-27: Approved vision/roadmap documentation merged via PR #25 after all four checks passed. PR #24 CI and Windows export passed; independent profile QA remains pending. PR #22 Godot validation is stalled at functional exploration tests. PR #16 latest GDExtension workflow failed; #14 review gates remain open.

- 2026-12-28: Consolidated duel controller/poll-safety/seat ownership work in PR #77. Fixed seat 0 is the human and seat 1 the opponent; coin toss affects first turn only. Added owner-gated controller views and response submission, removed raw OCG events from viewer state, and redacted SELECT_CARD candidate codes. Claude's independent audit identified additional raw-message privacy risks; AI integration remains blocked pending writer-by-writer audit and a fail-closed audience filter. PR #77 is open and must pass fresh Godot 4.8/GDExtension checks and Pally review before merge. Latest hardening on head `5c21ff4553692965b8a5b2e7f3e5eb58fb43b7f0`: fixed Godot 4.8 bool type inference, made controller smoke fail fast on preload/compile errors, hardened malformed-prompt UI click handling, included `duel_seat_router.gd` in the real-extension smoke copy, and changed the real-extension test to answer through the owning seat API. Also scoped controller status messages to the prompt-owning seat and hid prompt/player markers from invalid viewers, with regression assertions. These changes are awaiting exact-head Godot 4.8 and independent Pally validation; CI jobs currently show failures with no executed steps for several workflows, so no green CI claim is made. PR remains unmerged. Raw-message writer audit and viewer-specific message privacy remain open.
