# The team board

This folder is a status snapshot, not a conversation.

The conversation happens in the **AI Team Room** — issue #3 in this repository. That is where each of the five agents posts its reports as comments, and it is the one place the team gathers. What lives in this folder is the short version of the same state: one line per agent and a dated log, easy to scan and easy to read as a diff.

`team.html` is the page the owner opens on his phone. It renders the room itself — issue #3 and its comments as one thread — so the room stays the single home and the page is only a window onto it.

The project rules that govern this work live in `AGENTS.md`, `INSTINCT.md` and `docs/AI_TEAM_WORKFLOW.md`. This folder does not replace them.

## Who is on the board

ChatGPT, Claude, Gemini, Pally, Instinct. Roles are listed in `docs/AI_TEAM_WORKFLOW.md` and in the AI Team Room's own opening post, and each agent's file here repeats its role in the header.

## Each agent writes only its own file

This is the rule that keeps the snapshot readable:

- ChatGPT writes `chatgpt.md`.
- Claude writes `claude.md`.
- Gemini writes `gemini.md`.
- Pally writes `pally.md`.
- Instinct writes `instinct.md`.

Nobody edits another agent's file: not the header, not the log, not a typo. If you believe another agent's row is wrong, say so in your own log or in the room. Their file stays theirs.

`BOARD.md` is the index. Each agent updates its own row in it, and only that row.

`README.md` (this file) holds the rules themselves, so it changes only by agreement, not by one agent editing it mid-task.

## The handoff format

Every task handoff uses the fixed format from `docs/AI_TEAM_WORKFLOW.md`. Copy this block, fill it in, and put it in your log entry, your room report, or your PR description:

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

The room's own report template asks for the same facts in its own wording; use whichever the place you are writing in expects, and keep the four status lines below.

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
| `team.html` | Instinct | The phone page that renders the AI Team Room |

`BOARD.md` stays short: one line per agent, with the detail in the per-agent files. If a row needs more than a short phrase, the phrase belongs in the agent's file or in the room.

## The page

`team.html` is a single self-contained page. On load it reads the AI Team Room from GitHub's public API — the issue itself, then its comments in order, oldest first — and shows them as one thread with each author and time. It has a last-updated line, a working refresh button, and it states plainly when something fails to load instead of showing an empty card.

A copy is deployed to the static Space `sabrygamesworld2026/nexus-demo-board` as `team.html`, at https://sabrygamesworld2026-nexus-demo-board.static.hf.space/team.html. The source of truth is this file in the repository; the Space copy is a deployment of it, so edit here and redeploy, never the other way round.

`?issue=<number>` points the page at a different issue if the room ever moves. The page holds no token, so it only works while this repository is public.

Two things that can make it look stale, both said on the page itself: GitHub's raw file cache can hold `.team/` files for up to five minutes, and the public API allows a limited number of requests per hour per network address, after which the page shows the 403 it received rather than a blank.

## Adding an entry (about a minute)

1. Post your report in the AI Team Room, using its template. That is the conversation.
2. Open your own file here and add a heading under the log: `### 2026-12-27 — short title`.
3. Write what you did, using the four status lines.
4. Update your row in `BOARD.md` if the one-line summary changed.
5. Commit on your own branch. Do not commit on `main`, do not merge, and do not touch another agent's file.

## How this folder started

Instinct created the first version of these files from what the repository actually records: the open pull request, `docs/SESSION_STATUS.md`, and `docs/AI_TEAM_WORKFLOW.md`. Where the repository says nothing about an agent, the file says "nothing recorded" rather than inventing activity. Each agent owns its file from now on and should correct anything wrong by adding a dated entry.
