# Project Progress Dashboard

> Tracking-only document. Latest verified update: **2026-12-29**, main `a5c4baa1870cf67d2f3a8d9c681c8a91a9da6246`. This dashboard is not a weighted completion percentage. It must distinguish merged work, open PRs, automated CI, graphical QA, and unverified integration.

## Approved project direction
- Fidelity: expanded; original story/world is the spine.
- World: hybrid; rebuild original areas and add compatible optional expansion.
- Duels: hybrid; authentic OCG rules with modern readable card-first presentation.
- Platform: PC first, offline, single-player.
- No 3D monster models; Ace summons may use original 2D/card-led cinematics.
- Repository is PUBLIC by owner decision (2026-12-28); public visibility does not license redistribution of protected assets.

## Current phase and first milestone
**Formal phase: Phase 1 of 5 — Game Foundation.** The first exit criterion is a real in-game loop:
Crash Town NPC/quest → real OCG duel → actual win/loss → return to world → save/reload/recovery.
Native harness wins, presentation-only UI, and Windows demo export do not satisfy this gate.

## Latest verified baseline

| Area | Status | Evidence / limitation |
|---|---|---|
| OCG per-seat boundary | Merged | PR #100 `adefc943...`; Issue #83 closed. Exact-head CI 6/6, Pally PASS, seeds 11/22/33 through native and GDExtension seat surface, zero opponent draw identities in seat 0, raw production process/respond/query_location(viewer,...) absent. |
| Post-merge main | Passed | Native bridge, GDExtension, Godot validation, Workflow lint all passed after #100 merge. |
| Turn counter prototype | Merged | PR #103 `a5c4baa...`; Pally graphical PASS at 1280×720 and 640×360, 25/25 checks per resolution; Turns 1–5 and demo summon reset. Presentation-only. |
| Deck Editor + Duel Field | Draft / CI green | PR #104 head `5d10865...`; 4/4 workflows green including short-deck fallback and copy-counter regressions, Deck Editor, 30-zone field smoke, Windows demo export. Pally graphical re-review pending. No banlist/effect text; board is preview-only. |
| Production duel controller | Draft safe-seat port | PR #106 head `9dcb6f0...`; seat-bound poll/answer, prompt_id, owner checks, stale/replay guard, UI-safe projection and SELECT_CARD shuffle mapping. Previous head `3306c7a` passed controller/UI suites and Windows export; latest head extends GDExtension workflow path filters for session/stream/decoder dependencies. Exact-head CI has restarted, real native controller smoke/Pally review pending. Field remains unconnected; no AI. |
| Main-project GDExtension | Unverified | PR #79 remains Draft. Nested native harness success is not proof that main project loads or exports the extension. |
| Mission duel seam | Scaffold only | PR #91 uses a fake driver; real controller and NPC/scene wiring are not done. |
| Windows native extension | Not proven | Windows demo EXE/PCK export is not a Windows x86_64 GDExtension real-duel runtime. |
| Legacy data | Verified availability | 4,058 passcodes resolved; 3,827 script-marked entries have file matches. Not exhaustive effect-execution proof. |
| Offline opponent AI | Not implemented | ocgcore is a rules engine, not an opponent decision maker. |

## Immediate execution order — requested sequence
1. Finish Pally exact-head QA and merge PR #104 (Deck Editor + field presentation).
2. Connect the Duel Field to live sanitized OCG state/actions through the safe seat controller and main-project GDExtension. Until then, the board is preview-only.
3. **Only after steps 1 and 2: build the offline opponent AI** for seat 1. Seat 0 remains the human.
4. **Only after AI works: copy selected legacy card records/deck definitions** from the old project into the new project, copy-only; keep the old repository read-only and prohibited binaries/assets out of public history.
5. Finish the Crash Town NPC/quest → duel → win/loss → return → save/reload loop.
6. Validate Windows x86_64 GDExtension runtime separately.

## Evidence discipline
- Do not infer project completion from number of closed PRs.
- Do not report impression-based percentages.
- A review request is pending until reviewer posts exact-head PASS/FAIL.
- A headless test does not prove visual quality; a C harness does not prove production GDScript integration.
- A successful Windows demo export does not prove native extension support.
- A fake duel driver does not prove real duel flow.
- QA screenshots/recordings belong as PR/Team Room attachments only, not in Git/artifacts/releases.

## Recent verified changes
- 2026-12-29: PR #100 merged; Issue #83 closed after exact-head native/GDExtension/Godot CI and Pally PASS.
- 2026-12-29: PR #103 merged after exact-head CI and Pally graphical PASS at two resolutions.
- 2026-12-29: PR #104 received coordinator fixes for Token imports, malformed saved IDs, five-card fallback when a saved Main Deck has fewer than five cards, and immediate selected-card copy-count refresh. Current head `5d10865...` passes all four workflows; Pally graphical re-review pending.
