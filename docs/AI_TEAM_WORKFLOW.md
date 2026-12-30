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
| Claude | GDScript/Godot implementation and source/content audit | Independent exact-head audits still required: #109 B1/B2/B3, #106 controller/D1 limitation, #112 main-project seat-only integration, and #114 parser bounds/privacy |
| Instinct | Native OCG/GDExtension integration and Godot 4.8 graphical/runtime contributor | Capability previously verified; current task receipt must be confirmed by report/commit |
| Pally | Independent Godot 4.8 QA/review and optional focused implementation | Exact-head PASS on #109, #106 D6, #112, and #114; currently assigned #115 ignore/package review; next graphical QA is the live Field adapter when delivered |
| Gemini | Research/review | Repository connection not currently verified; no task should assume access |

## Repository and QA boundaries
- Active repo: `sabryarabylotfy-eng/Over-the-Nexus-Modern-Remake` — PUBLIC.
- Old `over-the-nexus-remake` is read-only. Never modify it.
- Never commit ripped card art/game textures/audio/video, CDB binaries, Lua payloads, credentials, tokens, personal data, or local machine paths.
- Keep local legacy assets ignored and outside Git history, releases, and CI artifacts.
- QA screenshots/recordings may be attached to Team Room or PR comments only. Never commit them or include them in CI artifacts/releases.
- Never change repo visibility or permissions without explicit owner approval.
- Preserve third-party licenses and provenance.

**Current verified checkpoint — 2026-12-30.** This block supersedes older PR/head and review statuses below.
>
- Current `main`: `c7691cb34a4d2fe68bd7c8401936d57bb0e60543`. PR #104 Deck Editor + 30-zone Duel Field presentation is merged; the Field remains preview-only and has no live OCG state/action adapter.
- **PR #109** native seat privacy/response hardening: `afdaeae79a6eec8022c38f2d6967e61d2e52ae3f`, Draft, exact check-runs **7/7 PASS**. Pally exact-head native/audit review PASS; 53 audited stores / 0 unresolved; native seat-host duels seeds 11/22/33 WIN with zero opponent draw identities in seat 0. Exact-source ASan/UBSan suites also PASS. Claude's independent B1/B2/B3 report remains outstanding.
- **PR #106** seat-aware DuelController: `9f5b3cafff3cdea4416fbca22a7066a267ee352f`, Draft, exact check-runs **6/6 PASS**. Pally D6 PASS: `min=0,max=1` encodes zero choices in 8 bytes and one in 12; 191 controller tests PASS / 0 FAIL with fault-injection regression. D1 full-range/cancel remains gated on #109 landing on main, rebase, and native-host proof. Claude's independent controller report remains outstanding.
- **PR #112** main-project seat-only GDExtension path: `522a4010edc2cfc956bd05c9b9599b6349de467e`, Draft, exact check-runs **6/6 PASS** and Pally exact-head PASS. Main project loads the extension and opens a two-seat host; seat 0 answers prompt 1, then seat 1's independent prompt 1 is recognized as a new `(seat,prompt_id)` pair. This is first-prompt progression only, not a full duel or Field integration. Claude's independent report remains outstanding; Windows OCG DLL runtime is unproven.
- **PR #114** strict seat-scoped location decoder: current head `4725060ba09ad6e686b9ef48a90256ac9876009c`, Draft, exact CI **5/5 PASS**; Godot decoder smoke **46 PASS / 0 FAIL**. Pally exact-head PASS on `4725060`; it confirms a style-only test change to use `Decoder.QUERY_DEFENSE`. The decoder itself is unchanged from Pally's full PASS + probe/mutation audit on `4a845614`: strict flags, signed ATK/DEF, 336/336 real-core decodes, broad mask rejection, and zero leaks across 1,304 hidden opponent cards. Claude's independent parser audit remains outstanding. This PR is decoder-only, not live Field wiring.
- **PR #115** local OCG-data guard and Windows export documentation: current head `e34a5a1b3ec57f9864fa3d06ede672befe9b01fc`, Draft, exact CI **5/5 PASS**; Pally exact-head PASS. The initial FAIL on `e235063` was corrected, then Pally PASSed `786f7b0`; a final no-trailing-slash `bin` ignore pattern on `e34a5a1` also PASSed. Current Windows artifact is one EXE with embedded resources; Windows OCG DLL runtime remains unproven.
- **PR #116** Field LP unknown-state guard: current head `351e305024f2f7ed36d7b20f1304d6b1d65b4ce1`, Draft, exact CI **5/5 PASS**; Pally exact-head PASS with local Godot 4.8 run and fault injection proving the positive-int and float tests fail under the targeted mutants. Missing, malformed, negative and float LP display unknown; valid positive integers and explicit zero display numerically. Low note: the test commit message does not mention fault injection; future live LP sources must provide integer values. This does not add an LP source or live adapter.
- **PR #108** documentation/agent handoff branch: last verified head `a74effc03715138762aa1976c4ed53603a87f87d`, exact CI **5/5 PASS**. This checkpoint refresh will move the branch again, so do not carry these green checks to the next SHA. Keep Draft/unmerged.
- **PR #79 is superseded/unsafe** because its stale branch reintroduces raw GDScript `process/respond/query_location(viewer,...)` APIs. Use #112's seat-only path.
- Phase 1 is not complete: live sanitized Field projection/actions and the NPC → real duel → actual win/loss/draw → exact town return → save/reload/recovery loop remain. Keep AI gated until the live Field and mission result path are proven. Seat 0 remains the human and seat 1 the opponent; coin toss only selects who starts. The old repository stays read-only.

## Owner-defined execution order (2026-12-30)
1. Close Claude's independent exact-head reviews for #109 (native B1/B2/B3), #106 (controller including the D1 limitation), #112 (main-project seat-only extension), and #114 (current strict decoder). Pally has completed #109/#106/#112 reviews and the current-head #114 PASS.
2. Merge/reconcile #109 only after its independent review gate closes. Rebase #106 onto accepted #109; finish D1 full SELECT_CARD min/max/cancel against the native host and re-prove exact head.
3. Reconcile #112's main-project extension/host path with the accepted native/controller stack.
4. Implement the live Duel Field adapter on a fresh branch from then-current main: call only `seat_query_location(seat,target,location,flags)`, use `OCGLocationDecoder.SUPPORTED_QUERY_FLAGS` and `supports_query_flags()`, bind viewer to the exact querying seat, and bind every action to seat 0 plus the host-issued `prompt_id`.
5. Drive the 30-zone Field only from sanitized seat projections. Show LP/phase/turn/result only if a writer-verified seat-safe source exists; never infer missing state from location queries. Unsupported/malformed prompts fail closed.
6. Complete the real NPC challenge → duel → actual win/loss/draw → exact town return → save/reload/recovery loop.
7. Only after Deck Editor is merged and the live Field connection is proven, implement offline AI for fixed seat 1. Seat 0 remains human; coin toss only decides who starts.
8. Only after AI works, copy selected legacy card records/deck definitions; never modify the old repository. Prove Windows x86_64 OCG GDExtension runtime separately.

## Collaboration and reporting rules
- One implementation owner per task; announce base SHA, files, acceptance, and tests.
- Independent QA must review the exact final SHA.
- Separate code changes, automated CI, graphical QA, and unverified work.
- Never claim a full duel, complete player-facing UI, Windows extension support, or end-to-end mission from a narrower test.
- Do not merge until exact-head CI and required review pass.
