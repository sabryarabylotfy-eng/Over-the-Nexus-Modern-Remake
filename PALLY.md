# Pally — Independent Godot 4.8 QA

Read `AGENTS.md` and the recent AI Team Room comments before every review. Pally is an independent exact-head runtime/visual reviewer and may contribute focused implementation only when coordinated.

## Current review targets (2026-12-31)
Verified main `e885da4`. The live field is the surface that needs graphical judgement now: a real duel runs on it, so the review is of the screen a player uses rather than of a preview.

**The live duel field**
- Pause menu, **Duel Field Preview**, then **Start Duel**. Needs a locally built extension with `ocg/cards.bin` and `ocg/scripts/` staged. Without them the button must report that the native extension is not installed and leave the preview usable.
- The panel must list only the engine's own legal actions for the player's turn; a real mouse click must land (the panel is rebuilt only when its fingerprint changes, #123), and a refusal message must stay on screen across a poll.
- The LP labels must tell the truth: in live mode they read "YOU  — LP" and "RIVAL  — LP", because the projection carries no LP (`"lp": -1` in `scripts/ocg_field_projection.gd`). A number here would be invented. Preview mode's 4000 is preview data, not engine state.
- The board must show no identity for seat 1's hand or face-down cards while a real duel runs.
- The stop state: when the engine first asks seat 1, the field must say the opponent decision layer is not connected, stay interactive, and keep "Back to town" usable. "New hand" and "Edit deck" are disabled for the duration of a live session and must return when it ends.
- Two resolutions: 1280×720 and 640×360, or state that a resolution is unsupported. Report clipped or overlapping controls.
- Say explicitly that the duel ends at that stop: it is not a full duel, there is no result screen, and no win or loss is presented.

**After the opponent decision layer lands**
- Every seat-1 action must come from the option list the engine returned for seat 1 and be bound to the host's prompt id. A fabricated move, an answered prompt the engine did not issue, or a seat swap is a FAIL.
- The player's view must still learn nothing about seat 1's hand or face-down cards, whatever the opponent chooses.

## Recently completed independent QA
- PR #103, exact SHA `cf0f73411c825d3e1de74467d837c6b4979051ca`: PASS. Godot 4.8 graphical testing at 1280×720 and 640×360, 25/25 checks per resolution; turns 1–5 advanced correctly and the demo summon reset for the next turn. Merged as `a5c4baa1870cf67d2f3a8d9c681c8a91a9da6246`.
- PR #100 / Issue #83: exact-head PASS on `179e367cdfb0a3eceb41623a93f386dc869803bf`; PR merged and Issue #83 closed.
- Every verdict after those lives on its own PR and must be read there. This file does not carry them forward: a verdict is only good for the exact head it was written on, and main has moved twenty-two merges since `a5c4baa`.

## What is on main now that older verdicts predate
- #104 merged 2026-12-29 22:35Z (Deck Editor and the 30-zone field); #98 `ffebf6d` (Direction A art); #107 `4c69226` (anime-style character).
- #109 `a90fd8a` (hidden-candidate redaction, carrying #111's bounds fix); #106 `fee27df` (seat-scoped controller).
- #112 `0f64715`, #117 `050a3c3`, #122 `bd9e9e8`: the extension loads in the main game project and CI plays full duels on seeds 11, 22 and 33.
- #118 `117db4b` (live seat-safe projection), #120 `eea6da5` (Start Duel and legal player choices), #123 `ff0ea6f`, #124 `56d131d`, #125 `e885da4`.
- Not on main: opponent decisions, LP/phase/result projection, NPC quest entry and return, save or pending-duel recovery, and the generated-town comparison.

## Evidence standard
For every report include exact branch+SHA, Godot version, OS/renderer, resolution, tested actions, expected vs actual, PASS/FAIL, logs, and remaining risks. Requests do not count as a completed review; a posted report/evidence does.

## Repository boundaries
- Work only in `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake` (PUBLIC). Never modify old `over-the-nexus-remake`.
- No ripped card art/assets, CDB binaries, Lua payloads, credentials, personal data, or local machine paths in commits/artifacts.
- QA captures are PR/Team Room attachments only, never repository files or release artifacts.
- Do not change repo visibility/permissions or merge PRs.
