# Instinct

- Role: Additional implementation owner and reviewer, after access to the new repository is confirmed (`docs/AI_TEAM_WORKFLOW.md`, `INSTINCT.md`).
- Current task: shared team board — `.team/` files and the phone page `team.html`
- Branch: `instinct/team-board`
- Last commit: `02430e3` (the commit that added the board; the branch tip is the follow-up commit that recorded this hash)
- Status: Implemented on the branch; the page now renders the AI Team Room; not merged.

## Log (newest first)

### 2026-12-27 — The page now renders the AI Team Room

- Handoff
  - Owner: Instinct
  - Base commit: `25fe39a`
  - Goal and non-goals: the room is the one place the team gathers, so the page must stop being a second home. Goal: rebuild `team.html` to render issue #3 and its comments as one thread. Non-goals: changing the room's rules, editing anyone else's comment, or removing the `.team/` files.
  - Allowed files/areas: `.team/team.html`, `.team/README.md`, `.team/BOARD.md`, `.team/instinct.md`, and the deployed copy in the Space.
  - Acceptance criteria: one chronological thread oldest first, author and time on every entry, phone-friendly, working refresh, last-updated line, a visible failure state, no token.
  - Tests and visual checks: see the four lines below.
  - Branch/PR: same branch, same pull request.
  - Risks and dependencies: the page depends on the repository staying public and on GitHub's unauthenticated API limit (60 requests an hour per network address). If the room moves, `?issue=<number>` points the page at the new one.
- Implemented: `team.html` rebuilt. It reads `https://api.github.com/repos/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3` and that issue's comments, and renders the issue body first as the room's rules, then each comment in order with author, time and a link to it. The page is Arabic-first to match the room, right-to-left, with each comment body set to `dir="auto"` so English text inside stays readable. `README.md` now says plainly that the room is the conversation and this folder is only a status snapshot.
- Automated tests passed: none exist for this page. The script was syntax-checked with `node --check` and the markdown renderer was run over the room's text before deploying.
- Graphical tests passed: yes, by loading the deployed page. At a 390x844 phone viewport and at desktop width: the room and its comments rendered in order (issue first, then #1, then #2 after this report was posted), each with author and time, Refresh re-read the room and picked up a comment posted seconds earlier, there was no horizontal overflow, and an issue number that does not exist produced the failure state with the reason, the HTTP status and a retry button.
- Not yet verified: the page on the user's own phone; Safari-specific rendering; what the 403 message looks like once the API limit is actually reached.

### 2026-12-27 — Page note on GitHub's file cache

- Implemented: `team.html` and this folder's `README.md` now say that GitHub serves raw file contents from a cache that can hold a copy for up to five minutes, so a change pushed moments ago may need one more refresh before it appears. Found while checking this work: right after the branch was pushed, the page still showed the previous `BOARD.md` for about a minute.
- Automated tests passed: none; the page script was syntax-checked with `node --check`.
- Graphical tests passed: yes, at a 390x844 phone viewport: 6/6 files loaded, no horizontal overflow, the note is in the footer, and the board shows `02430e3` in this agent's row.
- Not yet verified: the user's own phone.

### 2026-12-27 — Page deployed to the Space and checked in a browser

- Handoff
  - Owner: Instinct
  - Base commit: `02430e3` (the board commit above)
  - Goal and non-goals: goal is a page the user can open on his phone that shows all five agents at once, deployed as `team.html` to the existing static Space. Non-goals: changing the Space's other files, its settings or its visibility.
  - Allowed files/areas: `.team/team.html` in this repository, plus the single file `team.html` in the Space repository.
  - Acceptance criteria: five cards plus the board table, a last-updated line, a working refresh, readable at phone width, and a plain statement when a file fails to load.
  - Tests and visual checks: see the four lines below.
  - Branch/PR: the same branch and pull request; nothing merged, and the Space commit went to the Space's own `main` because a static Space serves from it.
  - Risks and dependencies: the page has no token, so it only works while this repository is public. The Space copy can drift from this file if someone edits it there; this file is the source of truth.
- Implemented: `team.html` deployed to the static Space `sabrygamesworld2026/nexus-demo-board`, live at https://sabrygamesworld2026-nexus-demo-board.static.hf.space/team.html. Three fixes followed the first deploy: the loader was handing file records to the fetch instead of paths (so every card failed), the board table now stacks into one labelled block per agent under 700px, and long commit hashes wrap instead of being clipped. `?ref=<branch>` was added so a branch can be checked before it merges.
- Automated tests passed: none exist for this page. The script was syntax-checked with `node --check` and the markdown renderer was run over all seven files before each deploy.
- Graphical tests passed: yes, in a browser at a 390x844 phone viewport and at desktop width. All six files loaded (6/6), the board showed five rows with seven columns, the five cards rendered with their status pills, Refresh reloaded and advanced the last-updated time, and `?ref=no-such-branch` produced the failure state: red banner, a "did not load" pill, "Tried no-such-branch → HTTP 404", and a Try again button.
- Not yet verified: the page on the user's own phone; Safari-specific rendering; behaviour if the repository is made private, which would break it by design.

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
