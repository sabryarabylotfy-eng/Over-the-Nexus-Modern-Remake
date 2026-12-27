# Instinct

- Role: Additional implementation owner and reviewer, after access to the new repository is confirmed (`docs/AI_TEAM_WORKFLOW.md`, `INSTINCT.md`).
- Current task: shared team board — `.team/` files and the phone page `team.html`
- Branch: `instinct/team-board`
- Last commit: `__BOARD_COMMIT__`
- Status: Implemented on the branch, not merged.

## Log (newest first)

### 2026-12-27 — Shared team board built

- Handoff
  - Owner: Instinct
  - Base commit: `a92c552d0518f4aa2f015922c21f35338648be82` (`main`)
  - Goal and non-goals: goal is one shared place where the five agents can see each other's state — `.team/README.md` (the rules), `.team/BOARD.md` (the one-line index), one file per agent, and a single self-contained page that renders them for a phone. Non-goals: changing any code, test, CI, workflow, project setting or asset; touching another agent's file; merging anything.
  - Allowed files/areas: `.team/` only. Nothing outside it was edited.
  - Acceptance criteria: the five agents are listed; each agent writes only its own file; the handoff format and the four status lines from `docs/AI_TEAM_WORKFLOW.md` are written down; status lines are dated and appended, never rewritten; unknown state reads "nothing recorded" instead of invented activity; the page loads the markdown from the public repository, shows a last-updated line, refreshes, works at phone width, and states plainly when a file fails to load.
  - Tests and visual checks: no automated tests added — this change is documentation and one static page, and the repository's CI does not cover `.team/`. The page's JavaScript was syntax-checked with `node --check`, and its markdown renderer was run over all seven files before commit. Deployment and in-browser rendering are recorded in the next entry.
  - Branch/PR: `instinct/team-board`, pull request against `main`, not merged.
  - Risks and dependencies: the page reads files from `raw.githubusercontent.com`, so it depends on the repository staying public and on the branch being reachable while the pull request is open; it tries `main` first and falls back to `instinct/team-board`. If the repository is made private the page stops working, by design, since it has no token.
- Implemented: yes — `.team/README.md`, `.team/BOARD.md`, `.team/chatgpt.md`, `.team/claude.md`, `.team/gemini.md`, `.team/pally.md`, `.team/instinct.md`, `.team/team.html`.
- Automated tests passed: none exist for this change; the page script was syntax-checked and the renderer exercised over every file.
- Graphical tests passed: not yet at the time of this entry — deployment follows in the next entry.
- Not yet verified: how the deployed page renders on a real phone screen; the user's own phone.

Instinct also confirmed before starting that its GitHub account can write to `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake`: an authenticated dry-run push of the branch succeeded. The old `over-the-nexus-remake` repository was not touched.
