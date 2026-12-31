# AI Team Workflow

## Shared communication room
**AI Team Room:** https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3

Post starts, progress, blockers, reviews, and playtest results as new comments. Before beginning work, read recent comments and open PRs. Include date, agent, status, branch+SHA, files, exact tests/evidence, limitations, risks, next step, and who needs to respond. A task request does not prove receipt or completion.

## Project direction
- Personal, independent, offline, PC-first remake inspired by *Yu-Gi-Oh! 5D's: Over the Nexus*.
- Original story/world remains the spine; expanded/optional material is classified and must not contradict or block required progression.
- Third-person exploration, NPCs, dialogue, quests, and progression.
- Hybrid OCG-backed duels with a modern, readable, card-first UI. Monsters stay represented by cards; no 3D monster models. Signature/Ace summons may have bespoke 2D/card-led presentation.
- Runtime is local/offline. Windows x86_64 is the first player target.
- Repository is PUBLIC by owner decision (2026-12-28). Public visibility does not grant rights to redistribute copyrighted assets.

## Agent roles and evidence status
| Agent | Role | Current status |
|---|---|---|
| ChatGPT | Coordination, architecture, implementation, integration, CI review | Active coordinator/contributor. Seat-safe controller (#106), privacy hardening (#109), main-project extension path (#112, #117, #122) and the live field projection (#118) are on main |
| Claude | GDScript/Godot implementation and source/content audit | #104 and #107 merged; #91 still open as a draft. Availability must be confirmed from new reports/commits |
| Instinct | Native OCG/GDExtension integration and Godot 4.8 graphical/runtime contributor | Merged this week: #71, #80, #93, #102, #121 and the three follow-ups #123, #124, #125. Prompt-panel fix and the CI path filters are on main |
| Pally | Independent Godot 4.8 QA/review and optional focused implementation | Verdicts this week: #120 PASS with a blocking note, #123 PASS on the delta after its own scroll correction, plus the independent probes behind #125 |
| Gemini | Research/review | Repository connection not currently verified; no task should assume access |

## Repository and QA boundaries
- Active repo: `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake` — PUBLIC.
- Old `over-the-nexus-remake` is read-only. Never modify it.
- Never commit ripped card art/game textures/audio/video, CDB binaries, Lua payloads, credentials, tokens, personal data, or local machine paths.
- Keep local legacy assets ignored and outside Git history, releases, and CI artifacts.
- QA screenshots/recordings may be attached to Team Room or PR comments only. Never commit them or include them in CI artifacts/releases.
- Never change repo visibility or permissions without explicit owner approval.
- Preserve third-party licenses and provenance.

## Current verified status — 2026-12-31

Verified main: `4c72bebeabfd8097778ea6dcc6f8792b10049f9b`. Every line below was read on that tree, not carried over from the 2026-12-29 revision, which named `a5c4baa`. Twenty-one merges have landed since.

- **The native path is merged, not pending.** #100 `adefc94` closed Issue #83 and removed the raw production GDScript API. #106 `fee27df` is the seat-scoped `DuelController` on main (`docs/DUEL_CONTROLLER.md`); #109 `a90fd8a` carries the per-seat audience filtering and the `SELECT_EFFECTYN` bounds fix.
- **The main game project loads the extension and plays real duels.** #112 `0f64715`, #117 `050a3c3`, #122 `bd9e9e8`. CI loads the built library into the main project, answers one prompt per seat, then plays full duels to `WIN player=` on seeds 11, 22 and 33.
- **The field is live, not a preview.** #118 `117db4b` added the seat-safe projection and its real-path proof; #120 `eea6da5` added Start Duel and the prompt panel. A duel can be started from the field, the board is projected through viewer seat 0, and opponent hand identities are redacted. `scripts/duel_field.gd` draws it and `tests/duel_field_live_smoke.gd` proves it against the real engine.
- **The prompt panel was fixed after a defect reached main.** #123 `ff0ea6f` rebuilds the panel only when its fingerprint changes, re-enables Start Duel when a session ends, and adds the real-input test; #125 `e885da4` made the below-minimum test exercise the guard it names.
- **CI now sees the field.** #124 `56d131d` added `scenes/duel/duel_field.tscn`, `scripts/deck_model.gd` and `scripts/ocg_location_decoder.gd` to the GDExtension path filters, so a change to any of them runs the real-engine proofs.
- **Docs are current as of this commit.** #126 `4c72beb` refreshed the three status reports, the five agent briefs and this file's status section against main.
- **Still open, and named rather than implied:** opponent decisions for seat 1 (no AI or policy script on main), LP/phase/result projection, the prompt decoder handling only message types 10 and 11 with everything else failing closed, NPC → duel → return entry, and duel save/recovery.
- **Windows:** the extension cross-compiles for x86_64 (#80 `344b78d`) and a real Windows machine registered it and had a response accepted on 2026-12-28. The exported game, a full duel and any UI on Windows remain unproven, and the shipped demo artifact carries no DLL.
- **Legacy card data:** 4,058/4,058 passcodes resolve against pinned BabelCDB and 3,827/3,827 script-marked cards have a matching CardScripts file. This is not exhaustive effect-execution coverage.

## Owner-defined execution order (2026-12-29)

The order below is the owner's instruction and is unchanged. The state references inside it are as of 2026-12-29; the status section above is the current picture.
1. Finish exact-head CI and Pally graphical QA for PR #104, then merge the Deck Editor and field presentation.
2. Connect the Duel Field to real sanitized OCG state and legal prompts through the safe controller and main-project GDExtension. The field is still preview-only until this is proven.
3. **Only after #104 is merged and the field is engine-connected, implement offline opponent AI** for seat 1. Seat 0 remains the human; coin toss only chooses who starts.
4. **Only after AI works, copy selected legacy card records/deck definitions** from the old repository into the new project. Copy only; never modify the old repo. Keep CDB binaries, Lua payloads, ripped card art and protected assets out of public Git history/releases/artifacts.
5. Finish Crash Town NPC/quest → real duel → win/loss → return → save/reload/recovery.
6. Prove Windows x86_64 GDExtension runtime separately; a Windows demo export is not extension proof.

## Collaboration and reporting rules
- One implementation owner per task; announce base SHA, files, acceptance, and tests.
- Independent QA must review the exact final SHA.
- Separate code changes, automated CI, graphical QA, and unverified work.
- Never claim a full duel, complete player-facing UI, Windows extension support, or end-to-end mission from a narrower test.
- Do not merge until exact-head CI and required review pass.
