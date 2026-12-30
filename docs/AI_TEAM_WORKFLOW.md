# AI Team Workflow

## Shared communication room
**AI Team Room:** https://github.com/sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake/issues/3

Post starts, progress, blockers, reviews, and playtest results as new comments. Before beginning work, read recent comments and open PRs. Include date, agent, status, branch+SHA, files, exact tests/evidence, limitations, risks, next step, and who needs to respond. A task request does not prove receipt or completion.

## Project direction
- Personal, independent, offline, PC-first remake inspired by *Yu-Gi-Oh! 5D's: Over the Nexus*.
- Original story/world remains the spine; expanded/optional material is classified and must not contradict or block required progression.
- Third-person exploration, NPCs, dialogue, quests, and progression.
- Hybrid OCG-backed duels with a modern, readable, card-first UI. Monsters stay represented by cards; no 3D monster models. Signature/Ace summons may have bespoke 2D/card-led presentation.
- Runtime is local/offline. Windows x86_64 is the first player target.
- Repository is PUBLIC by owner decision (2026-12-28). Public visibility does not grant rights to redistribute copyrighted assets.

## Agent roles and evidence status
| Agent | Role | Current status |
|---|---|---|
| ChatGPT | Coordination, architecture, implementation, integration, CI review | Active coordinator/contributor |
| Claude | GDScript/Godot implementation and source/content audit | Delivered #103 (merged) and #104 (Draft); availability must be confirmed from new reports/commits |
| Instinct | Native OCG/GDExtension integration and Godot 4.8 graphical/runtime contributor | Capability previously verified; current task receipt must be confirmed by report/commit |
| Pally | Independent Godot 4.8 QA/review and optional focused implementation | Exact-head PASS on #100 and #103; #104 graphical QA requested at exact head |
| Gemini | Research/review | Repository connection not currently verified; no task should assume access |

## Repository and QA boundaries
- Active repo: `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake` — PUBLIC.
- Old `over-the-nexus-remake` is read-only. Never modify it.
- Never commit ripped card art/game textures/audio/video, CDB binaries, Lua payloads, credentials, tokens, personal data, or local machine paths.
- Keep local legacy assets ignored and outside Git history, releases, and CI artifacts.
- QA screenshots/recordings may be attached to Team Room or PR comments only. Never commit them or include them in CI artifacts/releases.
- Never change repo visibility or permissions without explicit owner approval.
- Preserve third-party licenses and provenance.

## Current verified status — 2026-12-30 13:35 Cairo; verify exact heads before each task
- Formal roadmap phase remains **Phase 1 of 5 — Game Foundation** until the real Crash Town NPC/quest → OCG duel → actual win/loss → return → save/reload/recovery loop works in the actual game.
- PR #104 is merged: Deck Editor and 30-zone Duel Field presentation are integrated. The Field is still preview-only; it does not yet consume live OCG state or issue host-bound actions.
- **PR #109** `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`: exact CI 7/7 PASS; Pally exact-head native/audit PASS; 53 stores audited / 0 unresolved; ASan/UBSan evidence clean; real seat-host seeds 11/22/33 WIN with zero opponent draw identities exposed to seat 0. Claude's independent B1/B2/B3 report is outstanding.
- **PR #106** `9f5b3cafff3cdea4416fbca22a7066a267ee352f`: exact CI 6/6 PASS; Pally D6 PASS (0-of-1 response 8 bytes, one-of-1 12 bytes; 191 tests PASS / 0 FAIL + fault injection). D1 full-range/cancel waits for #109 on main, rebase, and native-host proof. Claude's independent controller report is outstanding.
- **PR #112** `522a4010edc2cfc956bd05c9b9599b6349de467e`: exact CI 6/6 PASS; Pally exact-head PASS. Main project loads the extension and two-seat host; seat 0 answers prompt 1 and seat 1 receives an independently scoped prompt 1. This proves first-prompt progression only, not a full duel or Field integration. Claude's independent report is outstanding.
- **PR #114** `4a845614a3018e5930dc263ff265831205686f49`: exact CI 5/5 PASS; Godot decoder tests 46 PASS / 0 FAIL. Current delta adds `SUPPORTED_QUERY_FLAGS`/`supports_query_flags()` and signed ATTACK/DEFENSE decoding. Pally must re-review this delta after the prior PASS on `b0a424e`; Claude's independent parser audit is outstanding.
- **PR #115** `e2350637153fc11a271c6f3c0629caafd91cbe22`: exact CI 5/5 PASS. The Windows EXE/PCK demo does not prove a Windows OCG DLL runtime.
- **PR #108** documentation branch has been refreshed to these facts; new head `5b309163b910ca8b66d337fe2bdc13f0c60aaf2c`. Its new Godot and Progress checks are running/queued; prior green checks are not evidence for this new head.
- Main-project AI/editor gate: only the safe seat API is allowed; no raw `process()`, `respond()`, or caller-selected `query_location(viewer,...)` in production GDScript. The old repository remains read-only.

## Owner-defined execution order (2026-12-30)
1. Close the independent review gates on #109, #106, #112, and current-head #114. Merge/reconcile #109 only after Claude's B1/B2/B3 audit is recorded.
2. Rebase #106 onto accepted #109, finish D1 full SELECT_CARD min/max/cancel response shapes against the native host, then record Claude's controller review.
3. Reconcile #112's main-project seat-only extension path with accepted native/controller code. Its current proof is first-prompt progression only.
4. Implement the live Duel Field adapter on a fresh branch from current main: call only `seat_query_location(seat,target,location,flags)`, use `OCGLocationDecoder.SUPPORTED_QUERY_FLAGS` and `supports_query_flags()`, and bind every user action to seat 0 plus the host-issued `prompt_id`. Never expose raw bytes or opponent identity.
5. Drive the 30-zone Field only from sanitized seat projections. Show LP/phase/turn/result only when a writer-verified seat-safe event source exists; do not invent or infer missing state. Unsupported/malformed prompts fail closed.
6. Complete NPC challenge → real duel → actual win/loss/draw → exact town return → save/reload/recovery.
7. Only after the Deck Editor is merged and the live Field connection is proven, implement offline AI for fixed seat 1. Seat 0 remains human; coin toss only chooses who starts.
8. After AI works, copy selected legacy card records/deck definitions only; never modify the old repository. Prove Windows x86_64 OCG GDExtension runtime separately.

## Collaboration and reporting rules
- One implementation owner per task; announce base SHA, files, acceptance, and tests.
- Independent QA must review the exact final SHA.
- Separate code changes, automated CI, graphical QA, and unverified work.
- Never claim a full duel, complete player-facing UI, Windows extension support, or end-to-end mission from a narrower test.
- Do not merge until exact-head CI and required review pass.
