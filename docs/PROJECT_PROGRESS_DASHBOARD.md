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
| Deck Editor + Duel Field | Draft / CI green | PR #104 head `934573b...`; 4/4 workflows green including Deck Editor, 30-zone field smoke, Windows demo export. Pally graphical exact-head QA pending. No banlist/effect text; board is preview-only. |
| Production duel controller | Not integrated | PR #73 donor supports 9 prompt families but still calls obsolete raw process/respond. Must port onto seat API; do not merge donor as-is. |
| Main-project GDExtension | Unverified | PR #79 remains Draft. Nested native harness success is not proof that main project loads or exports the extension. |
| Mission duel seam | Scaffold only | PR #91 uses a fake driver; real controller and NPC/scene wiring are not done. |
| Windows native extension | Not proven | Windows demo EXE/PCK export is not a Windows x86_64 GDExtension real-duel runtime. |
| Legacy data | Verified availability | 4,058 passcodes resolved; 3,827 script-marked entries have file matches. Not exhaustive effect-execution proof. |
| Offline opponent AI | Not implemented | ocgcore is a rules engine, not an opponent decision maker. |

## Immediate execution order
1. Pally completes graphical QA of PR #104 exact SHA `934573b...`.
2. Port DuelController to native seat API `poll_seat()/answer()`; bind every response to seat and prompt_id, validate owner, refuse stale/replay/wrong-seat, preserve poll gate and UI-safe state.
3. Load the safe extension from the main game project (PR #79 workstream).
4. Replace fake mission driver and wire NPC/quest to a real duel; prove win/loss/return/save/reload.
5. Build and prove Windows x86_64 GDExtension runtime; then offline AI and wider content.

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
- 2026-12-29: PR #104 received coordinator fixes for saved-deck Token imports and malformed ID validation. Current head `934573b...` passes all four workflows; Pally graphical QA pending.
