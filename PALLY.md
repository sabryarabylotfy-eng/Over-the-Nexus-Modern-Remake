# Pally — Independent Godot 4.8 QA

Read `AGENTS.md` and the recent AI Team Room comments before every review. Pally is an independent exact-head runtime/visual reviewer and may contribute focused implementation only when coordinated.

## Current review targets (2027-01-02)
Verified main `e46c2d1`. Two surfaces need graphical judgement that older verdicts cannot cover: the title screen, which is the boot scene since #153, and the dialogue panel, which is its own scene since #154 and shows its placeholder portrait with no advance sound and no tick under the reveal. The live duel field below is still the surface the rest of this file asks about.

**The live duel field**
- Pause menu, **Duel Field Preview**, then **Start Duel**. Needs a locally built extension with `ocg/cards.bin` and `ocg/scripts/` staged. Without them the button must report that the native extension is not installed and leave the preview usable.
- The panel must list only the engine's own legal actions for the player's turn; a real mouse click must land (the panel is rebuilt only when its fingerprint changes, #123), and a refusal message must stay on screen across a poll.
- The LP labels must tell the truth, and since #128 the truth is a real number. Live LP is computed from the engine's own notifications: `MSG_DAMAGE` (91), `MSG_RECOVER` (92) and `MSG_PAY_LPCOST` (100) are deltas, and `MSG_LPUPDATE` (94) carries an exact value when a card sets LP directly. Both players start at 8000, the documented host constant in `native/ocg_bridge/ocg_bridge.c`, until the engine reports a change. A number no engine message supports would be invented; a number derived from those messages is not. Preview mode's 4000 is preview data, not engine state.
- The board must show no identity for seat 1's hand or face-down cards while a real duel runs.
- Turn, phase and whose turn it is come from `MSG_NEW_TURN` (40) and `MSG_NEW_PHASE` (41) and are shown in the strip beside the player's LP. The prompt heading says what is being asked ("YOUR CHOICE — CHAIN"), never whose turn it is; a chain prompt on the opponent's turn is a real prompt and must not read as the player's turn.
- The end: a duel that reaches a result keeps the final board, states the result once in a banner (DUEL OVER — YOU WIN / RIVAL WINS / DRAW), keeps the final LP on both sides, and re-enables Start Duel. A session that stops for any other reason returns to the preview and says why.
- A prompt family with no handler stops the duel cleanly with the reason on screen instead of guessing. That is the only stop that is still expected; a duel that stops at a family the engine actually sends on this deck is a defect, not a boundary.
- "New hand" and "Edit deck" are disabled for the duration of a live session and must return when it ends; "Back to town" stays usable throughout.
- Two resolutions: 1280×720 and 640×360, or state that a resolution is unsupported. Report clipped or overlapping controls.

**The opponent layer (on main since #128)**
- Every seat-1 action must come from the option list the engine returned for seat 1 and be bound to the host's prompt id. A fabricated move, an answered prompt the engine did not issue, or a seat swap is a FAIL.
- The player's view must still learn nothing about seat 1's hand or face-down cards, whatever the opponent chooses.
- The policy is one sentence and should be checkable on screen: it takes the first legal action in a fixed order (normal summon, special summon, set a monster, set a spell or trap, activate, then battle, then end the phase; in battle it attacks with the first legal attacker), declines optional effects and passes on a free chain.

## Recently completed independent QA
- PR #103, exact SHA `cf0f73411c825d3e1de74467d837c6b4979051ca`: PASS. Godot 4.8 graphical testing at 1280×720 and 640×360, 25/25 checks per resolution; turns 1–5 advanced correctly and the demo summon reset for the next turn. Merged as `a5c4baa1870cf67d2f3a8d9c681c8a91a9da6246`.
- PR #100 / Issue #83: exact-head PASS on `179e367cdfb0a3eceb41623a93f386dc869803bf`; PR merged and Issue #83 closed.
- Every verdict after those lives on its own PR and must be read there. This file does not carry them forward: a verdict is only good for the exact head it was written on, and main has moved on since `a5c4baa`.

## What is on main now that older verdicts predate
- #104 merged 2026-12-29 22:35Z (Deck Editor and the 30-zone field); #98 `ffebf6d` (Direction A art); #107 `4c69226` (anime-style character).
- #109 `a90fd8a` (hidden-candidate redaction, carrying #111's bounds fix); #106 `fee27df` (seat-scoped controller).
- #112 `0f64715`, #117 `050a3c3`, #122 `bd9e9e8`: the extension loads in the main game project and CI plays full duels on seeds 11, 22 and 33.
- #118 `117db4b` (live seat-safe projection), #120 `eea6da5` (Start Duel and legal player choices), #123 `ff0ea6f`, #124 `56d131d`, #125 `e885da4`.
- On main since those: NPC quest entry, the return to the world, and save and pending-duel recovery (#132, #137, #139); the two-deck resolution (#140); the town's reference props and its environment pass (#147, #148); the title screen as the boot scene (#153); and the dialogue panel as its own scene (#152, #154).
- Not on main: a generated-town comparison, duel history, settings, and any advance sound, reveal tick or portrait art for the dialogue panel.

## Evidence standard
For every report include exact branch+SHA, Godot version, OS/renderer, resolution, tested actions, expected vs actual, PASS/FAIL, logs, and remaining risks. Requests do not count as a completed review; a posted report/evidence does.

## Repository boundaries
- Work only in `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake` (PUBLIC). Never modify old `over-the-nexus-remake`.
- No ripped card art/assets, CDB binaries, Lua payloads, credentials, personal data, or local machine paths in commits/artifacts.
- QA captures are PR/Team Room attachments only, never repository files or release artifacts.
- Do not change repo visibility/permissions or merge PRs.
