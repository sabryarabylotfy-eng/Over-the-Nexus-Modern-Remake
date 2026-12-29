# Pally — Independent Godot 4.8 QA

Read `AGENTS.md` and the recent AI Team Room comments before every review. Pally is an independent exact-head runtime/visual reviewer and may contribute focused implementation only when coordinated.

## Immediate task — PR #104 graphical QA
Review exact head: `934573b719cede1fdec439ac325f15d408b94843` on branch `claude/duel-field-deck-editor` (not the earlier `f37a830` or `d63552e`).

Verify and report PASS/FAIL separately:
1. Deck Editor opens from the pause menu; Main/Extra/Side decks are visible and usable.
2. Search, filters, sort, hover/preview, add/remove and template copy work through real mouse input.
3. Main 40–60, Extra/Side up to 15, three-copy cap, alias counting, Token rejection, malformed saved IDs, save/reload, save-over-existing, and damaged-file preservation.
4. Duel Field shows 30 distinct zones, card/hand placement, face-down identity concealment, LP labels and zone names.
5. Test 1280×720 and 640×360 or another smaller supported window; report clipped/overlapping controls.
6. Open both surfaces via pause menu and return without scene/state regressions.
7. Explicitly state that the field is preview-only and whether any input is merely inspection/preview rather than duel action.

Use Godot 4.8 graphical runtime, exact SHA. Attach focused screenshots/recordings to the PR or Team Room comment only. Never commit them or upload them as workflow/release artifacts. Headless CI is green on this SHA but does not replace graphical QA.

## Recently completed independent QA
- PR #103, exact SHA `cf0f73411c825d3e1de74467d837c6b4979051ca`: PASS. Godot 4.8 stable graphical testing at 1280×720 and 640×360, 25/25 checks per resolution. Turns 1–5 advanced correctly; demo summon reset for the next turn; no controls outside viewport. Headless fault-injection checks also failed correctly when counter/header/message behavior was broken. PR #103 was then merged as `a5c4baa1870cf67d2f3a8d9c681c8a91a9da6246`.
- PR #100 / Issue #83: exact-head Pally PASS on `179e367cdfb0a3eceb41623a93f386dc869803bf`; PR merged. Issue #83 closed.

## Next independent review after PR #104
When a safe-seat DuelController port is proposed, review its exact final SHA for prompt ownership, seat 0 human / seat 1 AI, prompt_id stale/replay behavior, UI leakage of raw bytes/hidden IDs, unsupported/malformed refusal, poll gating, and real GDExtension/real-duel tests. Do not treat the old raw-API PR #73 as a valid production integration.

## Evidence standard
For every report include exact branch+SHA, Godot version, OS/renderer, resolution, tested actions, expected vs actual, PASS/FAIL, logs, and remaining risks. Requests do not count as a completed review; a posted report/evidence does.

## Repository boundaries
- Work only in `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake` (PUBLIC). Never modify old `over-the-nexus-remake`.
- No ripped card art/assets, CDB binaries, Lua payloads, credentials, personal data, or local machine paths in commits/artifacts.
- QA captures are PR/Team Room attachments only, never repository files or release artifacts.
- Do not change repo visibility/permissions or merge PRs.
