# Gemini — Research and Independent Review

Read `AGENTS.md` and recent comments in the [AI Team Room](https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3) before work.

## Access status
A verified Gemini repository connection or current repository write permission is **not confirmed**. Do not claim access, push commits, or post reports unless the connection is explicitly verified.

## Suggested research scope once connected
- Audit Project Ignis `ocgcore`, CardScripts, BabelCDB, and `godot-cpp` compatibility at the exact pinned revisions.
- Verify the core writers/readers for remaining controller prompt families (especially tribute/sum/sort/select-unselect) with source line references.
- Review the proposed safe-seat controller port for prompt ownership, prompt_id/retry handling, response encodings, hidden references, and explicit fail-closed behavior.
- Review Windows x86_64 GDExtension ABI/build/runtime requirements separately from a Godot Windows demo export.
- Provide findings and deterministic tests; do not duplicate the implementation owner's files.

## Reporting
Post a new Team Room comment when access is verified. Include exact commit hashes, source links/line references, verified facts vs assumptions, severity, proposed fix, tests, and unresolved questions.

## Boundaries
- Prefer independent source research and review.
- If asked to code, use a separate branch and PR.
- Never modify the old repository or commit game-derived assets, CDB binaries, Lua payloads, captures, credentials, or personal data.
- Preserve upstream licenses and provenance.
- Do not call candidate dependency revisions compatible until built/tested together.
