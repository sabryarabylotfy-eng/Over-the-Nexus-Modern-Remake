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
- **PR #104** Draft/open at `934573b719cede1fdec439ac325f15d408b94843`. Deck Editor and 30-zone Duel Field prototypes have passing exact-head headless tests and Windows demo export. Pally graphical QA is pending. No banlist/effect text; field has no duel rules.
- **PR #73** contains useful controller/prompt-family work but still relies on obsolete raw `process()/respond()`; do not merge or wire directly. Port it to the safe seat surface.
- **PR #79** remains a separate draft for loading the native extension in the main game project; the nested native harness does not prove main-project or exported-game integration.
- Linux x86_64 native/GDExtension real-duel proof exists. A Windows demo EXE/PCK export is not Windows GDExtension runtime proof.
- Legacy card data checks: 4,058/4,058 passcodes resolved; 3,827/3,827 expected scripts found. This is not exhaustive effect-execution coverage.

## Current priority order
1. Adapt DuelController onto `poll_seat()/answer()` and the native seat surface, with fixed seat ownership, prompt owner/prompt_id, stale/replay refusal, UI-safe projections, poll gating, and fail-closed unsupported prompts.
2. Integrate/load the extension from the main game project and prove its actual runtime path.
3. Wire real driver/controller into Crash Town: NPC/quest → real duel → win/loss → return → save/reload/recovery.
4. Extend verified prompt families and connect the board only to sanitized engine state.
5. Prove Windows x86_64 GDExtension runtime; then progress offline AI and later content expansion.

## Collaboration and reporting rules
- One implementation owner per task; announce base SHA, files, acceptance, and tests.
- Independent QA must review the exact final SHA.
- Separate code changes, automated CI, graphical QA, and unverified work.
- Never claim a full duel, complete player-facing UI, Windows extension support, or end-to-end mission from a narrower test.
- Do not merge until exact-head CI and required review pass.
