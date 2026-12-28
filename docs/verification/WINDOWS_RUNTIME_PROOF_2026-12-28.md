# Windows runtime proof — verdict from a real machine

**Date of run:** 2026-12-28, about 21:36 (Africa/Cairo).
**Source:** the Godot log written by that run (`godot-98905676.log`, 3,373 bytes), supplied by the owner and read in full before this record was written.
**Build under test:** the Windows package assembled 2026-12-28 20:39–20:41 from the Windows cross-compile of `instinct/windows-extension-build` at `ed5da60` (last workflow run on that branch: 2026-12-28 18:29 UTC, `windows-gdextension.yml`, success).

## Environment, from the log

| Item | Value |
| --- | --- |
| Engine | Godot 4.8-stable official (`6b1d9928d`) |
| GPU and driver path | Intel HD Graphics 530 via ANGLE, D3D11 31.0.101.2125 |
| Renderer | OpenGL ES 3.0 (ANGLE 2.1.1), compatibility |
| Card data | `cards.bin` found; `scripts/` found |

## What the log shows

```
OCGDuel registered: YES
PASS  OCGDuel instantiated
PASS  engine opened a duel
PASS  both decks accepted (42 cards each)
call 7: 120 bytes, types 11
PASS  a real engine prompt was decoded after 7 process() call(s)
prompt kind: idle  player: 0
PASS  a valid response was encoded
PASS  response 1 is exactly four bytes
  after response 1, call 11: 120 bytes, types 11
PASS  the engine did not answer any response with MSG_RETRY
PASS  the engine accepted a response
PASS  the duel advanced to a new prompt after an accepted response, which is what a working duel does
script misses: 22
RESULT: a real duel started, a real prompt was decoded and answered on this machine.
EXIT=0
```

Three responses, each exactly four bytes. After every one the core sent a new batch sequence ending in a fresh 120-byte type-11 prompt. No type-1 frame (`MSG_RETRY`) appears anywhere after a response.

## What this proves

1. The GDExtension registers and instantiates on real Windows, not only under Wine or on Linux.
2. The engine opens a duel, accepts both 42-card decks, and produces a decodable prompt.
3. A response encoded by the harness is accepted by the core, and the duel advances to a new prompt afterwards. This is the claim PR #80's body withdrew for lack of machine-level evidence. That withdrawal was correct when it was written; this run supersedes it.

## What this does not prove

- Every prompt in the run is `idle`, player 0. No battle, chain, `select_card`, `effectyn`, or place prompt is exercised.
- No complete duel, no win condition, no battle or damage step.
- No game UI, no exported game, no end-to-end Windows play session.
- `script misses: 22` is expected for the partial scripts folder shipped with the package. It is not a defect signal, and it is not evidence of script coverage.

## Packaging honesty

The archive (20 entries) carries no embedded commit stamp. The link to `ed5da60` rests on three things, not on a signature: that head was the last workflow run on `instinct/windows-extension-build` (18:29 UTC), the branch has not moved since, and the package was assembled at 20:39–20:41. Anyone re-checking later should re-read the branch head rather than trust this paragraph.

## Reproducing

Extract the package with all files in one folder and run `OCGDuelDuelProof.exe`. The deciding lines are the last two `PASS` lines and the `RESULT` line, with `EXIT=0`. Any line starting with `FAIL`, a missing `RESULT` line, or `types 1` after a response means the run failed, whatever the earlier lines said.
