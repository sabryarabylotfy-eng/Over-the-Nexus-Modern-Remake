# Gemini — Research and Independent Review

Read `AGENTS.md` and recent comments in the [AI Team Room](https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3) before work.

## Access status
A verified Gemini repository connection or current repository write permission is **not confirmed**. Do not claim access, push commits, or post reports unless the connection is explicitly verified.

## Research order, with the field/editor gate now satisfied
The Deck Editor is merged (#104, 2026-12-29) and the field is connected to real sanitized OCG state on main (#118, #120), so the condition that used to block opponent-AI research no longer applies.
1. Independently review the seat-scoped DuelController and the main-project extension path as they exist on main: `docs/DUEL_CONTROLLER.md`, `scripts/duel_controller.gd`, `scripts/ocg_field_projection.gd`, and the native proofs in `tests/` that `.github/workflows/gdextension.yml` runs.
2. Research a fully offline deterministic opponent decision layer: legal action selection from the options the engine returns for seat 1, phase priorities, chain responses, battle choices, and later personality and deck strategy. ocgcore is rules-only, not AI. Any design that fabricates a move or answers a prompt the engine did not issue is out of scope.
3. Only after an AI opponent works, audit how to copy selected card records and deck definitions from the old project into the new repo. Old repo remains read-only. Do not propose copying CDB binaries, Lua payloads, ripped artwork, or other protected game assets into the public repo.
- Keep findings source-cited and distinguish facts from assumptions; do not duplicate the implementation owner's files.

## Reporting
Post a new Team Room comment when access is verified. Include exact commit hashes, source links/line references, verified facts vs assumptions, severity, proposed fix, tests, and unresolved questions.

## Boundaries
- Prefer independent source research and review.
- If asked to code, use a separate branch and PR.
- Never modify the old repository or commit game-derived assets, CDB binaries, Lua payloads, captures, credentials, or personal data.
- Preserve upstream licenses and provenance.
- Do not call candidate dependency revisions compatible until built/tested together.
