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
| ChatGPT | Coordination, architecture, implementation, integration, CI review | Active coordinator/contributor |
| Claude | GDScript/Godot implementation and source/content audit | Delivered #103 (merged) and #104 (Draft); availability must be confirmed from new reports/commits |
| Instinct | Native OCG/GDExtension integration and Godot 4.8 graphical/runtime contributor | Capability previously verified; current task receipt must be confirmed by report/commit |
| Pally | Independent Godot 4.8 QA/review and optional focused implementation | Exact-head PASS on #100 and #103; #104 graphical QA requested at exact head |
| Gemini | Research/review | Repository connection not currently verified; no task should assume access |

## Repository and QA boundaries
- Active repo: `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake` — PUBLIC.
- Old `over-the-nexus-remake` is read-only. Never modify it.
- Never commit ripped card art/game textures/audio/video, CDB binaries, Lua payloads, credentials, tokens, personal data, or local machine paths.
- Keep local legacy assets ignored and outside Git history, releases, and CI artifacts.
- QA screenshots/recordings may be attached to Team Room or PR comments only. Never commit them or include them in CI artifacts/releases.
- Never change repo visibility or permissions without explicit owner approval.
- Preserve third-party licenses and provenance.

## Current verified status — 2026-12-29
- **PR #100 merged** as `adefc943b6b8be309059ba56f86282efa09f0ca5`; **Issue #83 closed**. Exact-head CI, Pally independent PASS, and four post-merge main workflows passed.
- The production GDExtension exposes seat-scoped methods; raw `process()`, `respond()`, and caller-selected `query_location(viewer,...)` are absent from production GDScript bindings.
- `OCGDuelSession.poll_seat()/answer()` is the current GDScript bridge. It decodes verified idle/battle prompt types 10/11. Other sanitized seat-view messages remain opaque until a writer-derived controller handler is implemented.
- **PR #103 merged** as `a5c4baa1870cf67d2f3a8d9c681c8a91a9da6246`. Turn counter 1→5 was independently tested graphically at 1280×720 and 640×360. This is presentation-only.
- **PR #104** Draft/open at `5d1086530ad86784af8aa32c3d0ec9d1f2039bfc`. Exact-head 4/4 workflows green. Token/imported malformed-ID guards, five-card fallback for short saved decks, live “In deck” count refresh, Deck Editor tests, Duel Field tests, and Windows demo export pass. Pally graphical re-review on this exact SHA remains pending. The field has no rules until connected to the OCG.
- **PR #73** contains useful controller/prompt-family work but still relies on obsolete raw `process()/respond()`; do not merge or wire directly.
- **PR #106** is the coordinator's Draft safe-seat DuelController port at `4af394242df51a18e44cebebb86077d72fdbadea`. It uses `poll_seat()/answer()`, binds choices to host prompt IDs, filters UI projections, and shuffles SELECT_CARD display order with a private response-index map. The previous head `809e86c` failed the controller smoke step because Godot could not preload `duel_controller.gd`; the test helper typing was corrected in `4af3942`, but exact-head CI has not yet been observed. Instinct was asked to diagnose the underlying parser output and run both new tests. Do not merge until exact-head CI, independent review, and real GDExtension duel proof pass.
- **PR #79** remains a separate draft for loading the native extension in the main game project; the nested native harness does not prove main-project or exported-game integration.
- Linux x86_64 native/GDExtension real-duel proof exists. A Windows demo EXE/PCK export is not Windows GDExtension runtime proof.
- Legacy card data checks: 4,058/4,058 passcodes resolved; 3,827/3,827 expected scripts found. This is not exhaustive effect-execution coverage.

## Owner-defined execution order (2026-12-29)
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
