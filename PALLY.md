# Pally — Independent Godot 4.8 QA

## Coordinator override — 2026-12-30 latest independent review
This section supersedes older assignments and review labels below.

- **#110 is superseded** by Instinct's approved direction on branch `instinct/tagforce-slab`. Do not spend graphical QA effort on #110 or merge its conflicting `_draw`/zone geometry/card tilt implementation. Keep #110 Draft until the owner/coordinator closes it; no closure is implied by this note. Review the chosen Instinct branch instead when its exact head/PR is available. QA captures remain PR/Team Room attachments only.
- **#109** Claude PASS as native privacy/preflight at `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`, with medium follow-ups before live Field integration: preserve distinct hidden SELECT_CARD candidates/position mapping; define owned Deck-code visibility for prompt types 23/26 (SORT_CARD stays hidden); correct type-19 owner-code redaction. Do not claim these are all merge blockers; the Pally review says they are live-integration follow-ups. The owner must decide whether Deck search choices in 23/26 reveal identities.
- **#106** Claude conditional PASS at `9f5b3cafff3cdea4416fbca22a7066a267ee352f`; D1 full-range/cancel is not end-to-end proven and prompt families 20–26, 132, 140–143 remain unsupported. No full-duel claim.
- **#112** original head FAIL at `522a401`: the first-prompt smoke did not replace full-duel proof. PR #117 restores the full-duel path. Exact prior `5179729` passed 4/4 and all three full duels, but `259127c` showed hidden MZONE telemetry false on all seeds. Current #117 head `c9a672a1e813e6915fb41a503676671f778a1483` uses a legal seat-1 MSET action when available and requires a facedown non-public opponent MZONE record (POSITION facedown bits set, IS_PUBLIC false, CODE absent), while rejecting all other hidden metadata. Exact GDExtension CI `52762745100` is still building the core; lint, Team Room and Progress pass. The hidden-card proof is not complete until the exact-head run passes with telemetry true. Pally exact-head review is pending. Keep #117 Draft until review and #106/#112 controller ownership reconciliation are complete.
- **#114** current decoder head `9a8f965dcb15a334d7d6426aa72f42d4d8cec798` passed exact CI 4/4. Please review this exact SHA for the pre-query Deck `QUERY_CODE` denial, strict position bits and overlay sequence handling. The source-specific overlay case passes location context into the decoder, because its fourth loc-info field is a sequence rather than battle position. Keep Draft until exact-head independent review.
- #108's previous request for #110 graphical QA is obsolete. Phase 1 remains incomplete; no live Field adapter or offline AI until sanitized live state/actions and the actual NPC → duel → result → return/save/reload/recovery path are proven.


Read `AGENTS.md` and the recent AI Team Room comments before every review. Pally is an independent exact-head runtime/visual reviewer and may contribute focused implementation only when coordinated.

## Superseded assignment — PR #110 Duel FX graphical QA (do not execute)
Review exact head `83de37ceac841a89200d0aa45f894ddb5f60df49` on `claude/duel-fx` in Godot 4.8 at **1280×720 and 640×360**:
1. Launch `scenes/duel/duel_show.tscn` and `scenes/duel/duel_fx_demo.tscn`.
2. Exercise summon (monster accepted, spell refused), attack, damage/recovery, effect queue ordering, speed toggle/Skip, new hand/reset.
3. Check card tilt/defense orientation, zone labels/icons, phase strip, buttons, readable text, card overlap, viewport clipping and effect-node cleanup.
4. Attach focused captures/short recording to PR #110 or Team Room only; never commit QA media or include it in artifacts/releases.

**Integration caveat:** PR #110 modifies `scripts/duel_field.gd` from pre-#116 main and still has old missing-LP-to-zero rendering. Claude has been asked to port the reviewed PR #116 `_set_lp_label()` behavior before merge. Your visual QA may proceed on the current preview head, but any updated head from Claude needs a targeted follow-up for the LP guard and any visual changes.

Do not describe the showcase as an OCG duel: it has no live rules engine, authoritative LP or battle result.

## Next visual QA — live Field adapter
When Instinct delivers the live adapter on a fresh branch after native/controller gates close, review 1280×720 and 640×360, seat-0 legal action round-trips, hidden opponent placeholders, zone order/counts, stale/wrong-seat refusal, retries, malformed/unsupported prompts and terminal-state handling. Captures stay attached to PR/Team Room only.

All focused parser/package/LP reviews are closed: #114 `4725060` PASS; #115 `e34a5a1` PASS; #116 `351e305` PASS, with a comment-only follow-up `3c7e197` at 5/5 CI.

## Recently completed independent QA
- PR #103, exact SHA `cf0f73411c825d3e1de74467d837c6b4979051ca`: PASS. Godot 4.8 stable graphical testing at 1280×720 and 640×360, 25/25 checks per resolution. Turns 1–5 advanced correctly; demo summon reset for the next turn; no controls outside viewport. Headless fault-injection checks also failed correctly when counter/header/message behavior was broken. PR #103 was then merged as `a5c4baa1870cf67d2f3a8d9c681c8a91a9da6246`.
- PR #100 / Issue #83: exact-head Pally PASS on `179e367cdfb0a3eceb41623a93f386dc869803bf`; PR merged. Issue #83 closed.

## Completed independent reviews and outstanding owners

**Pally reviews completed on exact heads**
- #109 `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`: native B1/B2/B3 + audit/golden PASS; ASan/UBSan clean; 53 stores / 0 unresolved; CI 7/7. Claude still owes an independent source audit.
- #106 `9f5b3cafff3cdea4416fbca22a7066a267ee352f`: D6 PASS, 191 PASS / 0 FAIL + fault injection; CI 6/6. D1 full-range/cancel remains gated on #109 acceptance, rebase and native-host proof. Claude still owes an independent controller review.
- #112 `522a4010edc2cfc956bd05c9b9599b6349de467e`: Earlier Pally PASS reclassified FAIL after the removed full-duel GDExtension test was identified; first-prompt smoke only. Claude repair branch announced, not yet verified.
- #114 current head `4725060ba09ad6e686b9ef48a90256ac9876009c`: Pally PASS, exact CI 5/5, decoder smoke 46 PASS / 0 FAIL. The implementation is unchanged from fully audited parser `4a845614`; supported-mask real-core probe 336/336, broad mask rejected, 1,304 hidden opponent cards with zero identity leaks, and five mutation attempts detected their targeted regressions. The `4725060` delta is test-style only (`Decoder.QUERY_DEFENSE` instead of a numeric literal). Claude reported PASS with follow-ups.
- #115 current head `e34a5a1b3ec57f9864fa3d06ede672befe9b01fc`: Pally PASS, exact CI 5/5. The initial `e235063` FAIL was corrected, then `786f7b0` PASSed and final `bin` symlink ignore pattern was verified on `e34a5a1`. 136 tracked files checked, none hidden. README/Playtest match the actual EXE-only embedded-resource artifact; Windows OCG DLL runtime is not included.
- #116 implementation/test head `351e305024f2f7ed36d7b20f1304d6b1d65b4ce1`: Pally PASS, exact CI 5/5, local Godot 4.8 and 10 extra suites pass, exact-head fault injection proves positive-int and float assertions non-vacuous. Current PR head `3c7e197d6cebe896ec50d73dfcc4da2eb7e25d72` adds comments only beside those unchanged assertions and records the fault-injection proof in the commit message; exact CI is 5/5. The logic is still covered by the `351e305` PASS; the comment-only delta was checked as non-executable.

**PR #108 documentation handoff**
- Exact current head `52a8a7de5f124a29e7fff49c343eba8bca06d4ee`: documentation-only, Pally PASS, exact CI 5/5. Eleven agent/handoff/roadmap files were checked against current PR heads and main. No code, workflows or assets changed.

**Outstanding independent source reviews — Claude**
- #109 native B1/B2/B3, privacy exceptions, sequence/deck masking, raw/sanitized isolation, response legality and fail-closed unknown behavior.
- #106 controller response correctness and D1 full-range/cancel limitation.
- #112 main-project seat-only extension/host progression and retry/prompt ownership.
- #114 decoder bounds/format/privacy audit on current parser head.

**Future visual QA — live Field adapter**
- Do not call the current #104 board live. Once Instinct lands the adapter on a fresh branch, review 1280×720 and 640×360, seat-0 legal action round-trips, hidden opponent placeholders, zone order/counts, stale/wrong-seat refusal, retries, malformed/unsupported prompts, and terminal-state handling. Captures stay attached to PR/Team Room only.

Keep active PRs Draft until their independent review and integration gates close.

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
