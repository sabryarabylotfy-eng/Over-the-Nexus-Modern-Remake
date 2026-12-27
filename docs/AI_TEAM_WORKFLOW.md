# AI Team Workflow

## Shared communication room
**AI Team Room:** https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3

Every team member posts a new comment there for task starts, progress reports, blockers, reviews, and playtest results. Read recent comments before starting work. Use the structured report format in the room. Routine reports belong in comments on this single issue; create separate Issues only for actionable standalone bugs/features/tasks. Code changes go through PRs.

## Roles and verified capabilities
| Agent | Responsibility | Current capability/status |
|---|---|---|
| ChatGPT | Coordination, architecture, task split, integration/CI review | Project coordinator |
| Claude | Primary implementation | Connected to the repository |
| Instinct | Independent implementation/review | User confirms connected; use new repo only |
| Pally | Godot 4.8 graphical QA and optional coding | User confirms can read, test, and may edit |
| Gemini | Research and independent review | Not connected yet; user investigating API connection |



## QA screenshot and recording evidence
- Pally may attach screenshots or short screen recordings captured during QA directly to a report comment in the AI Team Room or the relevant PR. These attachments are approved review evidence and do NOT need to be committed to the repository.
- Do not commit QA captures to the public repository or include them in releases/CI artifacts. Do not include extracted legacy card artwork, ripped game textures/audio/video, credentials, personal data, or unrelated private information in captures.
- Prefer a small set of focused captures showing the tested behavior. State the exact branch and commit represented by the evidence.
- Keep issue/PR attachments as review history; do not delete them routinely. Remove or replace an attachment only if the owner asks or it accidentally exposes sensitive/private material.

## Repository boundaries
- Active repository: `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake`.
- Old `over-the-nexus-remake`: read-only source. No edits there.
- Active repository is PUBLIC. Do not commit legacy card images, game-derived textures/audio/video, or other game-derived binary assets. Keep `assets/local_legacy/` ignored.
- Never expose tokens/API keys in Issues or commits. Do not change repo visibility or permissions.

## One owner per task
One implementation owner per task. Announce task, base commit, expected files, acceptance criteria, and tests in the room. Others review/test from the named commit. Use separate branches. No direct main edits or uncoordinated overlapping file changes.

## Suggested loop
1. Coordinator posts a scoped task and acceptance criteria in the AI Team Room.
2. Claude or Instinct implements on a dedicated branch; Pally may also implement if it first claims the task and confirms no file overlap.
3. Gemini, once connected, independently researches/reviews.
4. Pally tests the exact commit graphically in Godot 4.8.
5. Coordinator checks CI, review findings, and evidence before recommending merge.
6. Record milestone changes in `docs/SESSION_STATUS.md` and `docs/ROADMAP.md`.

## Current priorities
1. Validate PR #1 dialogue/restart fixes: CI and Pally graphical test.
2. Continue Crash Town visual/playability improvements.
3. Verify exact Project Ignis core/scripts/database compatibility.
4. Build a minimal offline Windows x86_64 native bridge only after compatibility validation.
5. Connect the real duel UI to engine events, then build a local offline opponent.

## Reporting discipline
Separate implementation, automated test results, graphical test results, and unverified work. Include branch/commit, changed files, exact commands, evidence, risks, and next step.
