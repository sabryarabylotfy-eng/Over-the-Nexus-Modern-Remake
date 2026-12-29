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

## Next independent review after PR #104

The coordinator has opened [PR #106](https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/pull/106), Draft safe-seat DuelController port. Current head at this note: `809e86cf9039dbdca8b931bd812f8d4807330d80`. Exact-head CI is queued after earlier GDScript parse/type failures. Once Godot validation passes, review this exact SHA for seat ownership, prompt owner and host prompt_id binding, delayed/stale button rejection, retry/replay, fail-closed unsupported prompts, SELECT_CARD presentation shuffle/original response mapping, UI projection leakage, and poll gate. A fake driver does not replace a real GDExtension duel test. Do not approve or call the controller production-integrated without exact-head evidence.

## Next independent review after PR #104
After PR #104 is merged and the field-engine connection is demonstrated, review the offline opponent AI only as the next stage. Do not start AI before both gates pass.
After the AI implementation is ready, review copy-only legacy card import: the old repo remains unchanged, records/deck definitions are validated, and no CDB binaries/Lua payloads/ripped art enter the public repo.
Also review PR #106 at exact head `3306c7a06d4b24146d4193f88ab174d8d85ea5c1`. The preceding code head passed controller/UI suites; this head adds the GDExtension workflow push trigger. Workflow lint, Team Room and Progress passed; Godot validation and GDExtension are running. After the real extension smoke completes, independently check prompt ownership, seat 0 human / seat 1 opponent, prompt_id stale/replay, UI leakage, SELECT_CARD shuffled presentation/private index mapping, and fail-closed unsupported prompts. Do not treat the bounded test driver as opponent AI.

## Evidence standard
For every report include exact branch+SHA, Godot version, OS/renderer, resolution, tested actions, expected vs actual, PASS/FAIL, logs, and remaining risks. Requests do not count as a completed review; a posted report/evidence does.

## Repository boundaries
- Work only in `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake` (PUBLIC). Never modify old `over-the-nexus-remake`.
- No ripped card art/assets, CDB binaries, Lua payloads, credentials, personal data, or local machine paths in commits/artifacts.
- QA captures are PR/Team Room attachments only, never repository files or release artifacts.
- Do not change repo visibility/permissions or merge PRs.
