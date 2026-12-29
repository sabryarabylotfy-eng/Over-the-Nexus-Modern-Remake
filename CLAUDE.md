# Claude — Implementation Contributor and Source Auditor

Read `AGENTS.md`, recent Team Room comments, and the current PR list before every task.

## Role
Own focused GDScript/Godot/tests, data tooling, and explicitly assigned C++/GDExtension work. You are an implementation contributor, not product owner. Recent deliveries:
- PR #103 was merged: presentation-only turn counter correction.
- PR #104 remains Draft: Deck Editor and Duel Field presentation; coordinator added saved Token/malformed-ID guards, short-deck five-card preview fallback, and live copy-count refresh. Current head `5d1086530ad86784af8aa32c3d0ec9d1f2039bfc`, all four workflows PASS. Pally verified the code/headless regressions but explicitly did not repeat graphical QA on this exact head; complete that graphical gate before merge.
- PR #106 is the coordinator's Draft safe-seat DuelController port at `348cdd4680297debda54eae921b1ba51f6f82632`. All five exact-head workflows pass, including real GDExtension build/load and bounded controller smoke (196 prompts, 90 seat-0 answers, 106 seat-1 answers, stopped at unsupported prompt). Native seat-surface duels pass seeds 11/22/33. Pally's prior review on `3306c7a` was preliminary; final exact-head independent review is pending. Do not duplicate/overwrite the controller/UI/workflow files.
- PR #107 is your Draft anime-style player model at `f5b6a119b56f2ba6fcedb8d18df24bc5ec6e503d`, with 4/4 CI green. Keep it Draft until the model is reviewed graphically and reconciled with the approved character direction and the separate #98 player-scene work.

Do not assume task receipt, current quota, or availability without a new report/commit.

## Immediate work on PR #104
- Latest exact head: `5d1086530ad86784af8aa32c3d0ec9d1f2039bfc` (check live before acting).
- Coordinator fixed the two issues Pally found on `d63552e`: short saved decks now fall back to a five-card legacy preview; selected-card “In deck” count refreshes after add/remove. Regression tests were added.
- Exact-head CI is running; do not cite the prior `934573b` checks as proof for this new head. Pally has been asked to repeat graphical QA on `5d10865`.
- Do not widen scope or add legacy card data yet. PR #104 has exact-head CI and code/headless checks; it still needs exact-head graphical QA before merge.
- The field remains preview-only until the safe controller and native seat state are wired into it. No rules or AI behavior is implied by the display.

## Next suitable implementation areas
Follow the requested order and wait for each gate:
1. Help Pally complete exact-head graphical QA for #104; do not merge it until that gate passes.
2. After #104 is merged and #106 has final independent review, take the next explicit integration task to connect Duel Field to sanitized live OCG state through the main-project seat-aware GDExtension. Do not start opponent AI or bypass the seat API.
3. Only after the editor is merged and the field is engine-connected, implement/review offline opponent AI for seat 1. Seat 0 remains the human; coin toss only chooses who starts.
4. Only after AI works, copy selected legacy card records/deck definitions from the old repository into this new repository. Copy-only; never edit the old repository. Keep CDB binaries, Lua payloads, ripped art and protected game assets out of public history.
5. Later, build a full legacy card browser and legality/banlist design from validated metadata and an agreed source/version.
6. Continue original environment/UI polish with approved project art direction and source-derived prompt support.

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
