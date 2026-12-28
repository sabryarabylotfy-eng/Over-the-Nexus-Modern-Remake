# Per-seat OCG privacy contract

Status: implementation contract / design notes. This document does not claim that per-seat message filtering or authenticated seat views are implemented.

## Current security boundary

The native bridge currently accepts `viewer` as an ordinary integer in `ocg_duel_query_location()`. The value is caller supplied; it is not an authenticated identity. A caller can therefore claim either seat. The query sanitizer must not be treated as an authorization boundary.

The core also serializes identity-bearing records into a shared process message buffer. In pinned core revision `e09e644dc833a73aec384355e7d2bc9187c4d329`, audited writers include:

- `MSG_DRAW`: `operations.cpp:482-489`
- `MSG_MOVE`: `operations.cpp:1012-1014` and `4445-4447`
- Additional MOVE writers reported by runtime audit: `field.cpp:280,313,356,367,376,470,481,486` and `operations.cpp:4498,4547,4808,5051`.
- `MSG_POS_CHANGE`: `operations.cpp:5278`

These are audit leads tied to the pinned revision, not proof every payload is safely filtered. MOVE and POS_CHANGE can carry a card code even when the card is face-down.

**Until this contract is implemented and tested, raw process batches and raw query buffers must not be passed to player-facing UI, AI, logs, telemetry, or other untrusted consumers.**

## Required authority model

1. Engine seat 0 is permanently the human player; engine seat 1 is permanently the opponent/AI. Coin toss selects only the first turn and never changes seat identity.
2. The trusted host establishes viewer identity. A public GDScript integer such as `viewer = 0` or `viewer = 1` is not authentication.
3. The native boundary must receive an unforgeable, host-bound seat capability (or an equivalent design whose authority cannot be selected by an untrusted caller). Bind it to one duel instance and invalidate it when that duel closes.
4. Do not expose a general raw-buffer getter to UI or AI. Expose only typed, per-seat sanitized snapshots/events and legal choices.
5. A malformed frame, unknown message type, invalid seat capability, missing ownership metadata, or ambiguous visibility must fail closed. Never forward original bytes as fallback.

## Audience policy to implement and verify

This is an initial source-audit proposal, not a complete protocol specification. Each layout and routing decision must be checked against pinned core writers and script call sites before release.

| Message family | Initial audience rule | Required privacy handling |
| --- | --- | --- |
| DRAW (90) | Drawing seat | Remove hidden identity from the other seat's view; preserve enough state for the drawing seat to update its hand. |
| MOVE (50) | Depends on source/destination visibility and controller | Redact hidden identities in either seat's hidden zones. Never infer visibility from position alone. |
| POS_CHANGE (53) | Depends on card visibility | Do not expose a hidden card code merely because the core includes it. |
| SORT_CARD (25) | Sorting seat only | Preserve authorized candidate identities for that seat. |
| SORT_CHAIN (21) | Sorting seat, with per-entry redaction | Redact opponent-controlled facedown identities; if position is unavailable or malformed, redact conservatively. |
| HINT (2) | Per subtype; see below | Unknown subtypes are rejected. |
| CARD_HINT (160) | Viewer only when referenced card is visible | Drop or safely rewrite hidden-card references. |
| PLAYER_HINT (165) | Both seats | Validate fixed layout and player index. |
| SHOW_HINT / AI_NAME | Reject unless verified script use and audience rule are added | Do not assume unused messages are harmless. |
| Any unclassified type | No audience | Reject; never default to both. |

### HINT subtype proposal

The pinned core revision `e09e644dc833a73aec384355e7d2bc9187c4d329` defines HINT subtypes 1 through 11 in `ocgapi_constants.h`: EVENT, MESSAGE, SELECTMSG, OPSELECTED, EFFECT, RACE, ATTRIB, CODE, NUMBER, CARD, and ZONE. The separately pinned CardScripts revision `247f3ba97eb1e163a64d8cb7c45262254b7db6a2` also defines HINT_SKILL (200) and subtypes 201–203 in `constant.lua`, and skill scripts call them. The pinned core's `Duel.Hint` path accepts the subtype byte without an allowlist, so these values may occur at runtime even though they are not core constants. Keep them rejected by the adapter until their exact writers, payloads, and audiences are audited and covered by fixtures.

The core's HINT payload includes a player byte. That byte is written by the processor that generated the hint; it is not, by itself, proof that the core has addressed the message to that player or to the opposite player. In particular, the RACE and CODE writers in `playerop.cpp` write the acting `playerid`. The adapter must define and document its own UI audience policy from each verified writer and script call site. Do not describe a `p` versus `1-p` routing rule as a core guarantee.

For each supported subtype, record the exact writer, payload layout, intended UI audience, and fixtures before enabling it. Unknown subtype: reject.

Routing alone is insufficient. Any card code, query reference, sequence, or other identity-bearing field inside a message must also be sanitized for that viewer.

## Query-location requirements

- Remove caller-selected viewer integers from the authorization path.
- Hidden DECK identities and order are private even to the owner; public/face-up records may be exposed only where game rules make them public.
- SELECT_CARD effect-search prompts are a separate authorized context: the acting seat may see eligible candidate identities, but not the deck sequence.
- HAND, EXTRA, facedown REMOVED, and other hidden zones must be tested against spoofed-seat attempts.
- Audit QUERY_TARGET_CARD, QUERY_EQUIP_CARD, and QUERY_REASON_CARD references. A visible record must not leak a hidden referenced card's controller, location, sequence, code, or identity. Strip or remap unsafe references.
- Overlay material indices are not position bitmasks. Never use the fourth overlay loc_info field as a facedown/face-up position value.

## Acceptance tests

The work is incomplete until tests cover:

1. A caller cannot impersonate either seat by changing an integer argument.
2. A viewer cannot read the other seat's hidden HAND, EXTRA, facedown REMOVED, or hidden DECK identities.
3. Owner DECK query does not reveal private identities or order.
4. The authorized acting seat can still identify valid SELECT_CARD candidates.
5. DRAW, MOVE, and POS_CHANGE records do not reveal hidden identities to the unauthorized seat.
6. Hidden query references (target/equip/reason) cannot disclose hidden cards.
7. Overlay records are handled without confusing material index and position.
8. Unknown/malformed messages and missing metadata fail closed.
9. Human/AI seat mapping remains stable through coin toss, turn changes, and all prompt types.
10. Both seats receive enough authorized state and events to complete a real duel without consulting raw shared buffers.

Run native bridge tests, GDExtension build/load, Godot 4.8 headless tests, and independent exact-head QA. Keep screenshots and recordings in private AI Team Room or PR discussion, not repository files or release artifacts.

## Related work

- Issue #83 tracks per-seat audience filtering for private OCG messages.
- PR #81 is a narrow owner-DECK query redaction correction, not a general authenticated view boundary.
- PR #77 contains controller/prompt work but must remain gated until it consumes only authorized per-seat state.
- PR #84's fatal native lookup latch is separate and does not solve seat privacy.
