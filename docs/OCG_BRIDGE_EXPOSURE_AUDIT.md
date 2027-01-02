# OCG bridge exposure audit

Status: source-level audit of `main` at the time of review. This document records concrete API exposure and remediation boundaries; it does not claim a runtime privacy fix.

## Inspected implementation

Files:
- `native/ocg_bridge/ocg_bridge.h`
- `native/ocg_bridge/ocg_bridge.c`
- `native/ocg_gdextension/src/ocg_duel.h`
- `native/ocg_gdextension/src/ocg_duel.cpp`

## Confirmed exposure points

1. The C bridge exports `ocg_duel_process(ocg_duel *, uint32_t *)` as a raw message-buffer getter. Its pointer is valid only until the next process call. The message contents are not seat-filtered.
2. The GDExtension binds `OCGDuel::process` directly to GDScript. It copies the complete native batch into a `PackedByteArray`, so the raw shared batch crosses the native/GDScript boundary unchanged.
3. The GDExtension binds `OCGDuel::respond` directly to GDScript and accepts a caller-supplied `PackedByteArray`. The wrapper does not associate a response with a host-authenticated seat or a specific pending prompt.
4. The GDExtension binds `OCGDuel::query_location(viewer, target, location, flags)` directly to GDScript. Both `viewer` and `target` are ordinary script-supplied integers. Range validation (0/1) is not authentication.
5. The C sanitizer retains the complete query record when `viewer == target || is_public`. Consequently, a caller can claim the target seat as viewer and request its hidden zones. A separate deck-only redaction change does not resolve the general caller-controlled-viewer problem.
6. The sanitizer copies complete public records, including reference-bearing fields. A public record can potentially contain references to cards in hidden zones; those references need independent validation/redaction rather than being trusted because the containing record is public.

## Security conclusion

The current public GDScript surface is not a per-seat security boundary. Do not pass `process()` output or arbitrary `query_location()` results to the player UI or AI as authorized views. Do not treat a GDScript integer, method name, or caller-selected enum as a seat capability.

This audit is source inspection only. No exploit execution or Godot runtime result is claimed.

## Required implementation shape

- Keep raw OCG message bytes inside the trusted native adapter.
- Establish seat authority in the trusted host/adapter, bound to one duel lifetime. Do not add another public method that merely accepts a seat integer or caller-created token.
- Decode messages natively and produce separate typed snapshots/events for seat 0 and seat 1.
- Make every field, card identity, target/reference, and legal action pass a per-seat visibility check before serialization to GDScript.
- Bind responses to the currently pending prompt and the seat authorized to answer it; reject stale, malformed, cross-seat, and out-of-range choices.
- Treat unknown message types, unknown HINT subtypes, malformed payloads, missing controller/position metadata, and ambiguous overlay/reference visibility as rejection, not pass-through.
- Keep seat 0 permanently human and seat 1 permanently AI. Coin toss selects only the first turn.

## Regression acceptance additions

- Static API audit: no GDScript binding exposes a raw OCG message batch or caller-selected viewer identity.
- Spoofing: a script attempting to request seat 1 data through the seat 0 path receives only seat 0's authorized projection.
- Hidden zones: verify both seats cannot obtain hidden DECK identities; neither seat can obtain the other seat's hidden HAND/EXTRA/facedown REMOVED identities.
- References: public card records with QUERY_TARGET_CARD, QUERY_EQUIP_CARD, or QUERY_REASON_CARD references into hidden zones do not disclose hidden identity, controller, location, or sequence.
- Events: DRAW, MOVE, and POS_CHANGE are independently tested for both viewers, including face-down transitions and zone crossings.
- Responses: a response cannot be submitted for another seat or for a superseded prompt.
- Run native bridge, GDExtension build/load, Godot 4.8 headless tests, and independent exact-head QA after implementation.

## Explicit non-goal

Do not "fix" this by deleting all useful duel state or by forwarding a second raw buffer. The intended output is a typed, minimal, seat-authorized model that preserves legal play while withholding private information.
