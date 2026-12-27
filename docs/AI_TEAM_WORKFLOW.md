# AI Team Workflow

## Roles
| Agent | Primary responsibility | Deliverable |
|---|---|---|
| ChatGPT | Project coordination, architecture, task splitting, integration review, CI/repository tracking | Prioritized tasks, decisions, merge review |
| Claude | Primary implementation engineer | Focused code changes, tests, branch/commit report |
| Gemini | Independent research and technical review | Evidence-backed audits, compatibility checks, review findings |
| Instinct Telegram bot | Additional implementation owner/reviewer after access to the NEW repository is confirmed | Focused branch/PR, tests, review report |
| Pally | Godot 4.8 runtime/visual QA | Graphical playtest, screenshots, logs, pass/fail report |

## Repository boundary
- Active repository: `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake`.
- Old `over-the-nexus-remake` repository: read-only source. Instinct must stop editing it for this project. Copying selected files FROM it is permitted only when asset/public-repository restrictions allow it.
- The active repository is public. Do not commit legacy card images, game-derived textures/audio/video, or other game-derived binary assets. Keep `assets/local_legacy/` ignored.
- Do not change repository visibility or collaborator permissions.

## One owner per task
Do not let multiple agents edit the same files concurrently. Assign one implementation owner. Other agents may review or test from a known commit. Use separate branches for parallel work.

## Suggested loop
1. ChatGPT writes a small task with goal, scope, files likely involved, acceptance criteria, and prohibited changes.
2. Claude or Instinct implements on a dedicated branch in the NEW repository. Instinct must verify access to the new repository before starting; no more edits to the old repository.
3. Gemini reviews the design/diff independently and reports evidence-backed findings.
4. Pally opens the exact commit in Godot 4.8 and performs graphical/runtime checks.
5. ChatGPT checks CI, review findings, and test evidence before recommending integration.
6. Record the result in `docs/SESSION_STATUS.md` and update `docs/ROADMAP.md` when a milestone changes.

## Current task order
1. Preserve and polish the working Crash Town slice; collect reproducible visual QA from Pally.
2. Validate the exact Project Ignis core + scripts + database compatibility set (Gemini research/review).
3. Build a minimal Windows x86_64 ocgcore library and Godot GDExtension API smoke test (one implementation owner).
4. Prove a local headless duel driven by real core messages.
5. Connect the card-first UI to engine events and legal actions.
6. Build a local offline opponent.
7. Add campaign/card-pool compatibility and local assets only after repository privacy and asset provenance are handled.

## Task handoff format
Every task should state:
- Owner
- Base commit
- Goal and non-goals
- Allowed files/areas
- Acceptance criteria
- Tests and visual checks
- Branch/PR expectation
- Risks and dependencies

## Status discipline
Never say “done” based only on code inspection. Report separately:
- Implemented
- Automated tests passed
- Graphical tests passed
- Not yet verified
