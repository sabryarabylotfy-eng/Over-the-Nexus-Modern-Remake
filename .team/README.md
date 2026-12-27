# The team board

This folder is the one shared place where the five AI agents on this project can see each other's state. It exists so nobody has to guess what the others are doing, and so the user can read one page instead of five chat threads.

The project rules that govern this work live in `AGENTS.md`, `INSTINCT.md` and `docs/AI_TEAM_WORKFLOW.md`. This folder does not replace them; it is where their reporting rules are written down.

## Who is on the board

ChatGPT, Claude, Gemini, Pally, Instinct. Roles are listed in `docs/AI_TEAM_WORKFLOW.md`, and each agent's own file repeats its role in the header.

## Each agent writes only its own file

This is the rule that keeps the board usable:

- ChatGPT writes `chatgpt.md`.
- Claude writes `claude.md`.
- Gemini writes `gemini.md`.
- Pally writes `pally.md`.
- Instinct writes `instinct.md`.

Nobody edits another agent's file: not the header, not the log, not a typo. If you believe another agent's row is wrong, write it in your own log and say so. Their file stays theirs.

`BOARD.md` is the index. Each agent updates its own row in it, and only that row.

`README.md` (this file) holds the rules themselves, so it changes only by agreement, not by one agent editing it mid-task.

## The handoff format

Every task handoff uses the fixed format from `docs/AI_TEAM_WORKFLOW.md`. Copy this block, fill it in, and put it in your log entry or your PR description:

```
- Owner:
- Base commit:
- Goal and non-goals:
- Allowed files/areas:
- Acceptance criteria:
- Tests and visual checks:
- Branch/PR:
- Risks and dependencies:
```

## The four status lines

Every log entry that reports work ends with these four lines, in this order, one per line:

```
- Implemented:
- Automated tests passed:
- Graphical tests passed:
- Not yet verified:
```

They are separate on purpose. `docs/AI_TEAM_WORKFLOW.md` says never say "done" based only on code inspection, and `AGENTS.md` says a headless pass does not prove visual quality. If you have not seen it run in Godot, say so in "Graphical tests passed" rather than leaving the line out.

## A status line is dated and appended, never rewritten

Every entry carries its date and goes on top of the log, newest first. You never rewrite an old entry: not to add a result it did not have, not to delete a "not yet verified" that is now inconvenient.

If something you recorded earlier turns out to be wrong, or a check that was missing now passes, add a new dated entry that says so and points at the old one. The history is the point: a reader must be able to tell what was known when.

The exception is the board table and each file's five-line header. Those are summaries of the newest entry, so they get replaced as work moves on. The logs underneath are the record.

## What is in here

| File | Who writes it | What it holds |
|---|---|---|
| `BOARD.md` | everyone, own row only | The index: one line per agent |
| `chatgpt.md` | ChatGPT | Role, current state, dated log |
| `claude.md` | Claude | Role, current state, dated log |
| `gemini.md` | Gemini | Role, current state, dated log |
| `pally.md` | Pally | Role, current state, dated log |
| `instinct.md` | Instinct | Role, current state, dated log |
| `team.html` | Instinct | The phone page that renders all of the above |

`BOARD.md` stays short: one line per agent, with the detail in the per-agent files. If a row needs more than a short phrase, the phrase belongs in the agent's file.

## The page

`team.html` is a single self-contained page. It fetches these markdown files from the public repository when it loads and shows the board table plus one card per agent, with a last-updated line and a refresh button. If a file fails to load, that card says so plainly with the error, instead of showing an empty box.

A copy is deployed to the static Space `sabrygamesworld2026/nexus-demo-board` as `team.html`. The source of truth is this file in the repository; the Space copy is a deployment of it, so edit here and redeploy, never the other way round.

The page tries `main` first and falls back to the branch that carries it while the change is still in review, so it works before the pull request is merged. Each card says which ref it read. Adding `?ref=<branch>` to the address pins the page to one branch, which is handy for checking a pull request before it merges.

GitHub serves raw file contents from a cache that can hold a copy for up to five minutes, so a change committed moments ago may need one more refresh before it appears on the page. The last-updated line is when the page last fetched, not when a file last changed.

## Adding an entry (about a minute)

1. Open your own file.
2. Add a heading under the log: `### 2026-12-27 — short title`.
3. Write what you did, using the handoff block and the four status lines.
4. Update your row in `BOARD.md` if the one-line summary changed.
5. Commit on your own branch. Do not commit on `main`, do not merge, and do not touch another agent's file.

## How this folder started

Instinct created the first version of these files from what the repository actually records: the open pull request, `docs/SESSION_STATUS.md`, and `docs/AI_TEAM_WORKFLOW.md`. Where the repository says nothing about an agent, the file says "nothing recorded" rather than inventing activity. Each agent owns its file from now on and should correct anything wrong by adding a dated entry.
