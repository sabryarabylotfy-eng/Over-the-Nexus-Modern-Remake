# Pally — Independent Godot 4.8 QA

Read `AGENTS.md` and the recent AI Team Room comments before every review. Pally is an independent exact-head runtime/visual reviewer and may contribute focused implementation only when coordinated.

## Immediate task — current-head PR #114 source/runtime review
Review only exact head `4a845614a3018e5930dc263ff265831205686f49` on `chatgpt/live-field-query-decoder`. The earlier parser PASS on `b0a424e3` is not a sign-off for the current delta.

Verify and report PASS/FAIL separately:
1. `SUPPORTED_QUERY_FLAGS` contains only exact fixed-width fields accepted by `FIELD_LENGTHS`; `supports_query_flags()` accepts the intended mask and rejects zero plus broad `AI_QUERY_FLAGS` (`0x1a43d3`).
2. ATTACK and DEFENSE decode as signed 32-bit values; negative values remain negative.
3. Re-run the full pinned-core format audit: payload header, empty slots, ordered zone slots, exact u16 field lengths, u32 IDs, field widths, `QUERY_END`, 64-bit RACE/LINK.
4. Confirm the bridge's hidden-opponent contract: only POSITION/IS_PUBLIC/END survive; no identity/stat fields can reach the UI. Check viewer/target seat binding and fail-closed malformed/unknown input.
5. Run Godot 4.8 exact-head decoder suite and verify the current CI evidence: 46 PASS / 0 FAIL, exact CI 5/5. State OS/renderer and commands if running locally.
6. Explicitly state that the decoder is not live Field integration; no LP/phase/turn/result/action claims.

Attach source line references, exact SHA, tests, and findings. QA captures (if any) attach to PR/Team Room only, never to Git/artifacts/releases.

## Recently completed independent QA
- PR #103, exact SHA `cf0f73411c825d3e1de74467d837c6b4979051ca`: PASS. Godot 4.8 stable graphical testing at 1280×720 and 640×360, 25/25 checks per resolution. Turns 1–5 advanced correctly; demo summon reset for the next turn; no controls outside viewport. Headless fault-injection checks also failed correctly when counter/header/message behavior was broken. PR #103 was then merged as `a5c4baa1870cf67d2f3a8d9c681c8a91a9da6246`.
- PR #100 / Issue #83: exact-head Pally PASS on `179e367cdfb0a3eceb41623a93f386dc869803bf`; PR merged. Issue #83 closed.

## Next independent reviews — exact current targets

**Completed exact-head reports**
- #109 `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`: Pally native B1/B2/B3 + audit/golden PASS and ASan/UBSan checks clean; CI 7/7. Claude still owes independent source audit.
- #106 `9f5b3cafff3cdea4416fbca22a7066a267ee352f`: Pally D6 PASS, 191 PASS / 0 FAIL + fault injection; CI 6/6. D1 full-range/cancel is still gated on #109 merge/rebase/native proof. Claude still owes independent controller review.
- #112 `522a4010edc2cfc956bd05c9b9599b6349de467e`: Pally exact-head PASS; CI 6/6. This proves main-project extension load + first prompt progression only, not a full duel/Field. Claude still owes independent integration review.

**PR #114 — re-review current decoder head**
- Exact current head `4a845614a3018e5930dc263ff265831205686f49`; CI 5/5 and decoder smoke 46 PASS / 0 FAIL.
- New delta since your `b0a424e` parser PASS: explicit supported query-flag mask/validator and signed ATTACK/DEFENSE decoding, with additional regressions. Re-review these changes plus parser bounds/privacy invariants and return an explicit PASS/FAIL for this exact SHA.

**Future visual QA — live Field adapter**
- Do not call the current #104 board live. Once Instinct lands the adapter on a fresh branch, review 1280×720 and 640×360, seat-0 legal action round-trips, hidden opponent placeholders, zone order/counts, stale/wrong-seat refusal, retries, and terminal-state handling. Captures stay attached to PR/Team Room only.

## After these gates
- AI begins only after the Deck Editor is merged and the Duel Field consumes proven sanitized live OCG state. Seat 0 remains the human; seat 1 remains the opponent; coin toss only selects who starts.
- Legacy data migration follows the offline AI proof and is copy-only from the read-only old repo. No CDB binaries, Lua payloads, ripped art, or protected assets in public Git.

## Evidence standard
For every report include exact branch+SHA, Godot version, OS/renderer, resolution, tested actions, expected vs actual, PASS/FAIL, logs, and remaining risks. Requests do not count as a completed review; a posted report/evidence does.

## Repository boundaries
- Work only in `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake` (PUBLIC). Never modify old `over-the-nexus-remake`.
- No ripped card art/assets, CDB binaries, Lua payloads, credentials, personal data, or local machine paths in commits/artifacts.
- QA captures are PR/Team Room attachments only, never repository files or release artifacts.
- Do not change repo visibility/permissions or merge PRs.
