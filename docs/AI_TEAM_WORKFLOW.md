# AI Team Workflow

## Shared communication room
**AI Team Room:** https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3

Every team member posts a new comment there for task starts, progress reports, blockers, reviews, and playtest results. Read recent comments before starting work. Use the structured report format in the room. Routine reports belong in comments on this single issue; create separate Issues only for actionable standalone bugs/features/tasks. Code changes go through PRs.

## Roles and verified capabilities
| Agent | Responsibility | Current capability/status |
|---|---|---|
| ChatGPT | Coordination, architecture, implementation, integration/CI review | Project coordinator and implementation contributor |
| Claude | Primary implementation | Connected; currently unavailable until usage quota returns |
| Instinct | Duel-engine lead, native integration, graphical QA | Connected; can run Godot 4.8 graphically and capture evidence |
| Pally | Independent Godot 4.8 runtime/visual QA and optional coding | Connected; can read, test, capture evidence, and contribute code |
| Gemini | Independent research/review | Not connected yet; user investigating API connection |

## Repository boundaries
- Active repository: `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake` — PRIVATE (verified 2026-12-27).
- Old `over-the-nexus-remake`: read-only source. No edits there.
- Privacy does not waive copyright or license restrictions. Do not commit extracted legacy card art, ripped game textures/audio/video, or other game-derived assets without explicit rights/permission. Prefer original or clearly licensed assets; keep local legacy imports ignored.
- Internal project assets/data may be shared within the private repository only after checking provenance, rights, and necessity.
- Never expose tokens/API keys in Issues or commits. Do not change repo visibility or permissions.

## QA screenshot and recording evidence
- Both Instinct and Pally may attach focused screenshots or short recordings to AI Team Room or PR comments.
- Captures are QA evidence only: never commit them or include them in Releases/CI artifacts.
- State the exact branch/commit and Godot version. Keep attachments as review history unless the owner asks to remove them or they expose sensitive information.

## One owner per task
One implementation owner per task. Announce task, base commit, expected files, acceptance criteria, and tests in the room. Others review/test from the named commit. Use separate branches. No direct main edits or uncoordinated overlapping file changes.

## Suggested loop
1. Coordinator posts a scoped task and acceptance criteria in the AI Team Room.
2. Claude or Instinct implements on a dedicated branch; Pally may also implement if it first claims the task and confirms no file overlap.
3. Gemini, once connected, independently researches/reviews.
4. Pally and Instinct can test exact commits graphically in Godot 4.8; use one as independent reviewer of the other's work when practical.
5. Coordinator checks CI, review findings, and evidence before recommending merge.
6. Record milestone changes in `docs/SESSION_STATUS.md` and `docs/ROADMAP.md`.

## Current priorities
1. Fix and validate PR #9 save-test isolation via stacked PR #10; no merge until CI/runtime evidence is satisfactory.
2. Continue Crash Town visual/playability improvements beyond greybox quality.
3. Verify exact Project Ignis core/scripts/database compatibility and repeatable duel execution.
4. Build a minimal offline Windows x86_64 native bridge only after compatibility validation.
5. Connect the real duel UI to engine events, then build a local offline opponent.

## Reporting discipline
Separate implementation, automated test results, graphical test results, and unverified work. Include branch/commit, changed files, exact commands, evidence, risks, and next step.
