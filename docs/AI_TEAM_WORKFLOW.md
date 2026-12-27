# AI Team Workflow

## Roles
| Agent | Primary responsibility | Deliverable |
|---|---|---|
| ChatGPT | Project coordination, architecture, task splitting, integration review, CI/repository tracking | Prioritized tasks, decisions, merge review |
| Claude | Primary implementation engineer | Focused code changes, tests, branch/commit report |
| Gemini | Independent research and technical review | Evidence-backed audits, compatibility checks, review findings |
| Pally | Godot 4.8 runtime/visual QA | Reproduction steps, screenshots, logs, pass/fail report |
| Instinct Telegram bot | Research and task preparation until capabilities are verified | Source-backed answers, acceptance criteria, checklists |

## One owner per task
Do not let multiple agents edit the same files concurrently. Assign one implementation owner. Other agents may review or test from a known commit. Use separate branches for parallel work.

## Suggested loop
1. ChatGPT writes a small task with goal, scope, files likely involved, acceptance criteria, and prohibited changes.
2. Claude implements on a dedicated branch.
3. Gemini reviews the design/diff independently and reports evidence-backed findings.
4. Pally opens the exact commit in Godot 4.8 and performs graphical/runtime checks.
5. ChatGPT checks CI, review findings, and test evidence before recommending integration.
6. Record the result in `docs/SESSION_STATUS.md` and update `docs/ROADMAP.md` when a milestone changes.

## Current task order
1. Preserve and polish the working Crash Town slice; collect reproducible visual QA.
2. Validate the exact Project Ignis core + scripts + database compatibility set.
3. Build a minimal Windows x86_64 ocgcore library and Godot GDExtension API smoke test.
4. Prove a local headless duel driven by real core messages.
5. Connect the card-first UI to engine events and legal actions.
6. Build a local offline opponent.
7. Add campaign/card-pool compatibility and local assets only after repository privacy and asset provenance are handled.

## Public repository precautions
The active repository remains public while collaborator access is being arranged. This is acceptable for source code and original project code, but:
- Do not commit legacy card images, game-derived textures/audio/video, or other binary game assets.
- Keep `assets/local_legacy/` ignored.
- Do not add a card-asset archive to GitHub Actions artifacts or releases.
- Do not change repository visibility or collaborator permissions.
- The user may later make the repository private; do not assume that changing visibility erases prior public exposure.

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
