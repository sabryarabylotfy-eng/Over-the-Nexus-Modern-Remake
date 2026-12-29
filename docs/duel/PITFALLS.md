# Traps in the duel path

Every entry here cost a session, and every one of them fails silently: the code
runs, the duel continues, and the wrong thing looks like the right thing. Read
this before changing the seat host, the audience filter, the message stream or
the card script set. Each row says how it bites and what catches it now.

The first row is the one that governs the rest. Every other trap on this page was
eventually found by a person reading code, not by a test going red, because the
tests were green in the shape the bug needed them to be green.

| Trap | How it bites | Caught by |
| --- | --- | --- |
| A green check that does not exercise the real path is not evidence. | A test that passes a restart that does nothing, or a fake host that accepts any payload, hides the bug it was written for. | Break the guard on purpose and show red before claiming the check works. |
| A `MSG_DRAW` entry is **8 bytes per card** (code `u32`, position `u32`), and `frame_len` is `6 + 8n`. | Reading it as 4 bytes per card parses every following frame from the wrong offset. The stream does not error: it decodes into plausible nonsense, and a drawn card is attributed to the wrong seat. | `ocg_audience.c` checks `6 + count*8 == frame_len`; `test_audience.c` has the writer-derived shape. |
| A card script must be named **`c<passcode>.lua`**, with the `c` prefix. | A script named `<passcode>.lua` is never loaded. The card is silently vanilla: no effect, no error, and a deck that "works" plays the wrong game. | `script_load_report` counts loads and misses; the card-set proof names `c0.lua` as its one expected miss. |
| `MSG_SELECT_OPTION` answers with **4 bytes** (the core reads `returns.at<int32_t>(0)`). | A one-byte answer leaves the rest of the int32 zero, so the engine always takes option 0. Poison of the Old Man "recovered" when index 1 was sent. | `ocg_answer_shape.gd` `14: 4`, `ocg_seat.c` `answer_shape()`, and the parity test that compares the two. |
| Two refusal constants share the value **3**: `OCG_SEAT_STALE_PROMPT` and `OCG_AUDIENCE_REFUSED`. | A bare `code == 3` in a log or a branch cannot say which layer refused, and the two want opposite fixes. | Print the refused message type with the code; `refused_type` travels with every refusal. |
| A batch is pumped **once** and filtered for **one seat**. | Public frames in that batch belong to both seats, but the other seat never pumps it. Without a queue the other seat loses them, and the loss looks like a late or frozen panel. | `queue_public_frames()` in `ocg_host.c`; `pending_frames/dropped/drains` counters. |
| A **refused batch is consumed and dropped**. | The core pumped it, so it will not send it again, and it now waits for a prompt no seat ever captured. The duel spins with nothing to report. | The mission loop stops loudly on a refusal streak; the audience filter refuses before any prompt state moves. |
| A view that carries a prompt **must carry its prompt id**. | A prompt frame with no id is unanswerable: the answer is submitted against 0 and the core never hears it. It looks like a question and behaves like a wall. | `bind_prompt_id()` refuses the view (`OCG_SEAT_UNBOUND_PROMPT`), counts it, and `seat_unbound()` exposes the count. |
| **Every `MSG_HINT` subtype is addressed**, not just `HINT_EVENT` and `HINT_SELECTMSG`. | Refusing the subtypes the field does not draw yet stops a real duel mid-resolution, and takes the damage frame behind it in the same batch with it. A life total that can never move. | `ocg_audience.c` HINT branch delivers to the named seat only; `test_audience.c` asserts the other seat receives nothing. |
| Card art is Konami's. | Committing it puts copyrighted art in a public repo and in every release. | Fetched on the player's machine at run time, never committed, never bundled, never by CI. |
