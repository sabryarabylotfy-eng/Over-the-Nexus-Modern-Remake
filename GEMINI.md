# Gemini — Research and Independent Review

Read `AGENTS.md` and recent comments in the [AI Team Room](https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3) before work.

## Access status
A verified Gemini repository connection or current repository write permission is **not confirmed**. Do not claim access, push commits, or post reports unless the connection is explicitly verified.

## Research order — current verified cutover
1. If repository/source access is available, independently review the exact current heads: #109 `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f` (native privacy/response), #106 `9f5b3cafff3cdea4416fbca22a7066a267ee352f` (seat controller/D1 limitation), #112 `522a4010edc2cfc956bd05c9b9599b6349de467e` (main-project seat-only extension), and #114 `4725060ba09ad6e686b9ef48a90256ac9876009c` (strict location decoder). Distinguish exact CI from independent source review. Pally's exact-head PASS on #114/#115/#116 is complete; Claude's independent reports for #109/#106/#112/#114 remain outstanding. #115's initial FAIL on `e235063` was corrected; final current head `e34a5a1` has 5/5 CI and Pally PASS. #116 current head `3c7e197` has 5/5 CI; comment-only update follows Pally PASS and mutation evidence on unchanged test logic at `351e305`.
2. The Deck Editor is already merged via #104, but the Duel Field remains preview-only. PR #116 separately fixes unknown LP display; it does not add a verified LP source or connect the Field. Pally reviewed exact head `351e305` PASS. Do **not** begin opponent AI design/implementation until the live Field is connected to real sanitized OCG seat state and host-bound seat-0 actions are proven.
3. Once that gate is met, research a fully offline deterministic opponent decision layer for fixed seat 1: legal action selection, phase priorities, chain responses, battle choices, then personality/deck strategy. ocgcore is rules-only, not AI. Seat 0 remains the human; coin toss only chooses who starts.
4. Only after an AI opponent works, audit copy-only migration of selected card records and deck definitions from the old read-only project. Never copy CDB binaries, Lua payloads, ripped artwork, or protected game assets into the public repo.
- Keep findings source-cited and distinguish facts from assumptions; do not duplicate the implementation owner's files.

## Reporting
Post a new Team Room comment when access is verified. Include exact commit hashes, source links/line references, verified facts vs assumptions, severity, proposed fix, tests, and unresolved questions.

## Boundaries
- Prefer independent source research and review.
- If asked to code, use a separate branch and PR.
- Never modify the old repository or commit game-derived assets, CDB binaries, Lua payloads, captures, credentials, or personal data.
- Preserve upstream licenses and provenance.
- Do not call candidate dependency revisions compatible until built/tested together.
