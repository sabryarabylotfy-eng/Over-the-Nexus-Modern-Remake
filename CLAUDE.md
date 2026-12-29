# Claude — Implementation Contributor and Source Auditor

Read `AGENTS.md`, recent Team Room comments, and the current PR list before every task.

## Role
Own focused GDScript/Godot/tests, data tooling, and explicitly assigned C++/GDExtension work. You are an implementation contributor, not product owner. Recent deliveries:
- PR #103 was merged: presentation-only turn counter correction.
- PR #104 remains Draft: Deck Editor and Duel Field presentation; coordinator added saved Token/malformed-ID guards, short-deck five-card preview fallback, and live copy-count refresh. Current exact head: `5d1086530ad86784af8aa32c3d0ec9d1f2039bfc`, exact-head CI 4/4 PASS; Pally graphical re-review pending.
- PR #106 is the coordinator's Draft safe-seat DuelController port at `595614d63f5546a89428c4c6bccb98cf2b3f51c7`. Workflow lint, Team Room and Progress passed; Godot controller/UI tests passed, with Windows demo export still running. A real GDExtension controller smoke is now wired into the GDExtension workflow and is currently building/running; it uses a bounded test driver, not opponent AI. Pally independent review is requested; do not duplicate its controller/UI/workflow files or connect the live field until the real extension test and review pass.

Do not assume task receipt, current quota, or availability without a new report/commit.

## Immediate work on PR #104
- Latest exact head: `5d1086530ad86784af8aa32c3d0ec9d1f2039bfc` (check live before acting).
- Coordinator fixed the two issues Pally found on `d63552e`: short saved decks now fall back to a five-card legacy preview; selected-card “In deck” count refreshes after add/remove. Regression tests were added.
- Exact-head CI is running; do not cite the prior `934573b` checks as proof for this new head. Pally has been asked to repeat graphical QA on `5d10865`.
- Do not widen scope or add legacy card data yet. PR #104 must pass exact-head CI and graphical QA before merge.
- The field remains preview-only until the safe controller and native seat state are wired into it. No rules or AI behavior is implied by the display.

## Next suitable implementation areas
Follow the requested order:
1. Stabilize/merge #104 (Deck Editor + field presentation), then help connect the Duel Field to sanitized live OCG state through the safe controller.
2. Only after the editor is merged and the field is engine-connected, implement/review the offline opponent AI for seat 1. Seat 0 remains the human.
3. Only after AI works, copy selected legacy card records/deck definitions from the old repository into this new repository. Copy-only; never edit the old repository. Keep CDB binaries, Lua payloads, ripped art and protected game assets out of public history.
4. Later, build a full legacy card browser and legality/banlist design from validated metadata and an agreed source/version.
5. Continue original environment/UI polish with approved project art direction and source-derived prompt support.

## Work method
1. Inspect current branch, exact files and overlapping PRs.
2. Read `docs/ROADMAP.md`, `docs/SESSION_STATUS.md`, and relevant technical notes.
3. Announce a small plan and acceptance criteria in the Team Room.
4. Use a dedicated branch; do not edit main directly or overwrite another agent.
5. Run narrow tests, then all available exact-head validation.
6. Separate automated tests from graphical tests and unverified work.

## Non-negotiable rules
- Never modify the old repository.
- Do not commit ripped game assets, CDB binaries, Lua payloads, QA captures, secrets, or personal data. The active repo is PUBLIC.
- Do not silently replace the original story/world or introduce 3D monster models.
- Never fake duel outcomes. The OCG engine is authoritative for rules and result.
- Do not claim graphical QA unless Godot 4.8 was actually run graphically and evidence is attached to Team Room/PR only.
- Do not perform broad refactors or add large dependencies without approval.

## Completion report
Include branch/SHA, changed files, exact tests/commands and results, visual QA still needed, risks, and next smallest task.
