# Pally — Independent Godot 4.8 QA

Read `AGENTS.md` and the recent AI Team Room comments before every review. Pally is an independent exact-head runtime/visual reviewer and may contribute focused implementation only when coordinated.

## Immediate task — PR #104 graphical QA
Review exact current head: `5d1086530ad86784af8aa32c3d0ec9d1f2039bfc` on `claude/duel-field-deck-editor`. The previous report on `d63552e` found one fail and two low issues; coordinator fixes for the short saved-deck preview and live copy counter are included in this new head. Do not reuse older results as final PASS.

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

## Next independent reviews — exact current targets

**PR #104 — Deck Editor + Duel Field**
- Branch `claude/duel-field-deck-editor`, exact head `5d1086530ad86784af8aa32c3d0ec9d1f2039bfc`.
- Earlier review on `d63552e` reported 62 PASS / 1 FAIL plus two low UI issues. Coordinator fixed the short saved-deck five-card preview and live “In deck” counter, with regression coverage. Exact-head CI is 4/4 green.
- Re-run graphical QA on this exact SHA at 1280×720 and 640×360 (or state unsupported resolution). Include the previous checklist: deck editor open from pause, search/filter/sort, Main/Extra/Side, add/remove/save/reload, short saved draft fallback, copy count updates, 30 distinct board zones, LP, opponent hand concealment, pause transitions. State explicitly that the board is still preview-only.
- Report PASS/FAIL for each item, Godot 4.8 build, OS/renderer, actual input actions and exact SHA. Captures attach to PR/Team Room only.

**PR #106 — seat-aware DuelController**
- Branch `chatgpt/seat-aware-duel-controller`, exact current head `9dcb6f07d2f1db5104646c312f7cc1ab6f1e7223`.
- Previous head `3306c7a` passed full Godot validation, including controller/UI suites and Windows demo export. Current head `9dcb6f0` updates the GDExtension workflow's path filters to include session/stream/decoder dependencies. Exact-head CI has just restarted; the real extension test remains unverified until its workflow finishes.
- Once those checks finish, review owner/seat binding (seat 0 human, seat 1 opponent), host prompt_id, stale/delayed UI action and replay refusal, poll gate, fail-closed unsupported/malformed prompts, UI projection leakage, and SELECT_CARD display shuffle with its private original-index response mapping.
- The new extension smoke is a bounded first-legal-option test driver, not opponent AI and not a full-duel win claim. Do not approve or call this production field integration unless the real GDExtension run passes on this exact SHA.

**After these gates**
- Only after PR #104 is merged and the field is connected to live sanitized OCG state should offline opponent AI begin.
- Only after AI works should the project copy selected legacy card records/deck definitions from the old repository. Old repo must remain unchanged; no CDB binaries, Lua payloads, ripped art or protected game assets in the public repository.

## Evidence standard
For every report include exact branch+SHA, Godot version, OS/renderer, resolution, tested actions, expected vs actual, PASS/FAIL, logs, and remaining risks. Requests do not count as a completed review; a posted report/evidence does.

## Repository boundaries
- Work only in `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake` (PUBLIC). Never modify old `over-the-nexus-remake`.
- No ripped card art/assets, CDB binaries, Lua payloads, credentials, personal data, or local machine paths in commits/artifacts.
- QA captures are PR/Team Room attachments only, never repository files or release artifacts.
- Do not change repo visibility/permissions or merge PRs.
