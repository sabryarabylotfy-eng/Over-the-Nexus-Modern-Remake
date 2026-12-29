# Gemini — Research and Independent Review

Read `AGENTS.md` and recent comments in the [AI Team Room](https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3) before work.

## Access status
A verified Gemini repository connection or current repository write permission is **not confirmed**. Do not claim access, push commits, or post reports unless the connection is explicitly verified.

## Research order after the current field/editor gate
1. Independently review the exact-head safe-seat DuelController and main-project extension path.
2. **Do not start opponent AI design/implementation until the Deck Editor is merged and the Duel Field is connected to real sanitized OCG state.**
3. Then research a fully offline deterministic opponent decision layer: legal action selection, phase priorities, chain responses, battle choices, and later personality/deck strategy. ocgcore is rules-only, not AI.
4. Only after an AI opponent works, audit how to copy selected card records and deck definitions from the old project into the new repo. Old repo remains read-only. Do not propose copying CDB binaries, Lua payloads, ripped artwork, or other protected game assets into the public repo.
- Keep findings source-cited and distinguish facts from assumptions; do not duplicate the implementation owner's files.

## Reporting
Post a new Team Room comment when access is verified. Include exact commit hashes, source links/line references, verified facts vs assumptions, severity, proposed fix, tests, and unresolved questions.

## Boundaries
- Prefer independent source research and review.
- If asked to code, use a separate branch and PR.
- Never modify the old repository or commit game-derived assets, CDB binaries, Lua payloads, captures, credentials, or personal data.
- Preserve upstream licenses and provenance.
- Do not call candidate dependency revisions compatible until built/tested together.
