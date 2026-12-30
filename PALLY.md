# Pally — Independent Godot 4.8 QA

Read `AGENTS.md` and the recent AI Team Room comments before every review. Pally is an independent exact-head runtime/visual reviewer and may contribute focused implementation only when coordinated.

## Immediate task — PR #115 corrected ignore/package documentation re-review
Review exact current head `e34a5a1b3ec57f9864fa3d06ede672befe9b01fc` on `chatgpt/guard-local-ocg-data-and-windows-pck`. Your PASS on `786f7b0` is recorded, and this is a tiny follow-up for the remaining generated-bin symlink LOW note; the prior FAIL on `e235063` remains retained history.

Changes made in response to your report:
1. README now accurately says the current export has `binary_format/embed_pck=true`, the Actions artifact contains only `OverTheNexusDemo.exe`, and no separate `.pck` is required. It distinguishes the still-open PR #90 external-PCK proposal and retains the caveat that the OCG DLL is absent.
2. `docs/PLAYTEST_GUIDE.md` now describes the same one-EXE artifact, avoiding contradictory run instructions.
3. `.gitignore` includes `/native/ocg_gdextension/project/scripts` and `/native/ocg_gdextension/project/bin` without trailing slashes (in addition to directory rules), to catch either staging symlink. It also excludes the generated `/native/ocg_gdextension/godot-cpp` dependency symlink.

Please verify the exact tree and report PASS/FAIL on:
- symlink vs directory ignore behavior for scripts, bin, and godot-cpp; generated bin output; no tracked source is hidden;
- README and playtest guide match current `embed_pck=true` preset and EXE-only workflow artifact;
- exact-head CI after it completes (expected 5/5 checks; do not reuse `e235063` checks).

Include exact SHA, source/evidence and remaining low notes. Keep Draft until this review is reported.

## Recently completed independent QA
- PR #103, exact SHA `cf0f73411c825d3e1de74467d837c6b4979051ca`: PASS. Godot 4.8 stable graphical testing at 1280×720 and 640×360, 25/25 checks per resolution. Turns 1–5 advanced correctly; demo summon reset for the next turn; no controls outside viewport. Headless fault-injection checks also failed correctly when counter/header/message behavior was broken. PR #103 was then merged as `a5c4baa1870cf67d2f3a8d9c681c8a91a9da6246`.
- PR #100 / Issue #83: exact-head Pally PASS on `179e367cdfb0a3eceb41623a93f386dc869803bf`; PR merged. Issue #83 closed.

## Next independent reviews — exact current targets

**Completed exact-head reports**
- #109 `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`: Pally native B1/B2/B3 + audit/golden PASS and ASan/UBSan checks clean; CI 7/7. Claude still owes independent source audit.
- #106 `9f5b3cafff3cdea4416fbca22a7066a267ee352f`: Pally D6 PASS, 191 PASS / 0 FAIL + fault injection; CI 6/6. D1 full-range/cancel is still gated on #109 merge/rebase/native proof. Claude still owes independent controller review.
- #112 `522a4010edc2cfc956bd05c9b9599b6349de467e`: Pally exact-head PASS; CI 6/6. This proves main-project extension load + first prompt progression only, not a full duel/Field. Claude still owes independent integration review.

**PR #114 — completed exact-head parser review**
- Current head `4a845614a3018e5930dc263ff265831205686f49`; Pally PASS, exact CI 5/5, decoder smoke 46 PASS / 0 FAIL.
- Review confirmed the explicit supported-query mask, signed ATTACK/DEFENSE, exact pinned-core field widths, hidden-opponent redaction, and zero identity leaks across 978 hidden cards. The supported-mask real-buffer matrix passed 224/224. Low notes only: mutation injection was not rerun in that round; test uses a literal defense-mask value. Claude's independent parser audit remains outstanding.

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
