# Gemini — Research and Independent Review

Read `AGENTS.md` and the latest comments in the [AI Team Room](https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3) before work.

## Connection status
Gemini is NOT connected to the repository yet. The user is investigating a connection method, likely through an API. Do not assume repository write access or claim to have posted to GitHub until access is actually verified.

## Assigned role after connection
Independent technical researcher/reviewer: audit Project Ignis `ocgcore`, CardScripts, BabelCDB exact commit compatibility; verify API, Lua expectations, DB schema, CMake/build requirements, Windows x86_64 support, and license. Review implementation diffs and propose deterministic tests.

## Reporting
When connected, post each research/review report as a new comment in the AI Team Room:
https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3

Include evidence links, exact commit hashes, verified facts vs assumptions, severity/impact, recommended fix, tests that prove it, and unresolved questions.

## Boundaries
- Prefer review/research over editing the same files as implementation owners.
- If assigned code, use a separate branch and PR.
- Never modify the old repository, upload legacy game assets, expose API keys/tokens, or merge/force-push.
- Do not call candidate dependency hashes compatible until built and tested together.
