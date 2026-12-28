# False-assertion sweep — 2026-12-28

The rule this file applies: a green check that cannot fail is not evidence. Every item below was read in source, and where a claim could be tested it was tested rather than reasoned about.

## Heads inspected

| Surface | Head |
| --- | --- |
| Controller tests (#77 branch) | `a715f37f` (`chatgpt/fixed-duel-seat-ownership`) |
| Main-project real duel (#79) | `fbeb55c` |
| Windows proof package (#80) | `ed5da60` |
| `main` | `05f132a` |

## Fixed today, with the evidence

**Response key and `MSG_RETRY`, in both duel proofs.** `tests/ocgduel_real_duel_in_project.gd:209,219,248,250` and `tools/build_windows_duel_proof.sh:209,222,251,253` now read the encoded bytes from `response`, detect a type-1 frame anywhere after a submission, and require the duel to advance to a new prompt. Before this, both read `response.get("data", ...)`, which is always empty because the session returns the bytes under `response` (`scripts/ocg_duel_session.gd`); the empty answer drew a 5-byte `MSG_RETRY`, and a `next_batch.size() > 0` check counted that retry as acceptance. Evidence that the fix holds on real hardware: [WINDOWS_RUNTIME_PROOF_2026-12-28.md](WINDOWS_RUNTIME_PROOF_2026-12-28.md).

**Windows artifact guard.** The duel-proof workflow asserts the uploaded zip contains no `cards.bin` and no Lua scripts, and the upload no longer runs on `always()`.

## Open at the heads above

`tests/duel_controller_hidden_identity_smoke.gd` @ `a715f37f`
- `:112` and `:120` assert a card code is absent from the UI through `_contains_code`, which does not search dictionary keys, `TYPE_FLOAT`, or `PackedInt32/64Array`. A code leaked as `89631139.0`, or used as a dictionary key, passes.
- `:110` and `:119` assert `state != STATE_ERROR` against a `""` default, so an empty UI projection passes too.

`tests/duel_controller_extension_smoke.gd` @ `a715f37f`
- `:96` and `:97` compare `get("prompt", {})` and `get("flags", {})` between two views. Both sides default to `{}`, so two missing keys pass.

### Evidence that the old assertions were blind

Run headless on Godot 4.8-stable against the same tree:

- Clean tree, assertions as they stand: `HIDDEN IDENTITY TESTS PASSED`.
- Injecting `"debug_code": 89631139.0` into `ui_state`: the assertions as they stand still PASS. The leak is invisible to them.
- Injecting `"debug_by_key": {89631139: true}`: the assertions as they stand still PASS.
- With the strengthened assertions (19 of them): the clean tree PASSES, and each injected leak FAILS.

The strengthened version adds a detector that covers floats, dictionary keys and packed int arrays; a search-space check so a negative assertion cannot pass on an empty payload; a positive control that the same code really was received in `_events`; the expected state instead of "not error"; and six assertions on the detector itself so it cannot silently go blind. The patch is in this directory as `assertions-strengthen-2026-12-28.patch` and applies to `a715f37f`.

## Checked and found sound at these heads

- The retry guard on the #77 head: `poll()` sets `STATE_ERROR` on a type-1 frame, and the extension smoke asserts no error after every submission (`:130`). An earlier sweep note that this branch had no retry check was true of an older head, not this one.
- `_test_hidden_prompt_redaction` in `tests/duel_controller_smoke.gd` asserts decoded byte values (code and description zeroed, face-up entries kept), not mere presence.
- The mission save assertions (file existence, reload, marker contents) are structural and fail when the artifact is missing.

## Not proof, by construction

- `tools/build_windows_proof.sh` has no assertions. It prints whether the extension registered and instantiates, then zips. It is present on the #80 branch, absent from `main`, and referenced by no workflow at `ed5da60`. Treat its output as a display, never as a verdict.
- Both controller smoke tests skip and exit 0 when the GDExtension or `cards.bin` is missing. A green run without a built extension means "not run", not "passed".
