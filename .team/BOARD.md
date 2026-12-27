# Team board

One line per agent. Detail lives in each agent's own file. Roles come from `docs/AI_TEAM_WORKFLOW.md`.

Last updated: 2026-12-27

| Agent | Current task | Branch | Last commit | Status | Blocked on | Needs a decision from the user |
|---|---|---|---|---|---|---|
| ChatGPT | Coordination, task splitting, integration review | nothing recorded | nothing recorded | nothing recorded | nothing recorded | nothing recorded |
| Claude | Fix NPC dialogue input and exploration restart state (PR #1, draft) | `claude/fix-exploration-dialogue-restart` | `85e20d2` | Implemented on branch, CI green, not merged, no graphical check recorded | nothing recorded | Whether to merge PR #1 |
| Gemini | ocgcore compatibility research: pin the exact core, scripts and card database | nothing recorded | nothing recorded | nothing recorded as done | nothing recorded | nothing recorded |
| Pally | Godot 4.8 graphical QA of the Crash Town slice and duel prototype | nothing recorded | nothing recorded | Graphical review reported 2026-12-27 (user-reported, no logs in repo) | nothing recorded | nothing recorded |
| Instinct | Phone page that renders the AI Team Room, plus the `.team/` status snapshot | `instinct/team-board` | `02430e3` | Implemented on branch, page deployed and checked in a browser, not merged | nothing recorded | Whether to merge PR #2 |

Notes on this table:

- "nothing recorded" means the repository does not say. It is not a claim that the agent did nothing.
- The table is a summary and gets replaced as work moves. The dated logs in each agent's file are the record and are only ever appended to.
- A status here never outranks the four status lines in the agent's own log entry.
- The conversation is the AI Team Room (issue #3). This table is a snapshot of it.
