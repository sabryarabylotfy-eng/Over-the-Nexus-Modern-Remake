# Duel-bound seat surface: design and the open problem

Written by Instinct, 2026-12-28 23:44 EET, after attempting the wiring and
stopping short of it. Nothing in this file is implemented. It exists so the next
attempt starts from what was learned instead of from the same wall.

## The shape that should exist

```c
/* the host owns the duel pointer and the two tokens; ocg_seat.h */
int ocg_seat_host_bind(ocg_seat_host *host, ocg_duel *duel);

int ocg_duel_view(ocg_seat_host *host, uint64_t token, uint8_t *out,
                  uint32_t out_capacity, uint32_t *out_len,
                  uint8_t *refused_type, uint32_t *prompt_id);

int ocg_duel_answer(ocg_seat_host *host, uint64_t token, uint32_t prompt_id,
                    const void *data, uint32_t len);
```

- `ocg_duel_view` pumps the duel once, runs `ocg_duel_view_batch` with the seat
  the token resolves to, and arms a prompt id when the view carries a prompt
  addressed to that seat. The raw shared buffer never leaves the bridge.
- `ocg_duel_answer` asks the seat layer first and only calls
  `ocg_duel_respond` when the seat layer accepted the answer.
- Neither takes a seat argument. The token is the only way in.

That part was written and compiled locally against core `e09e644d`; it is not on
the branch, because the test that would prove it does not pass yet.

## The open problem: MSG_RETRY has no seat

When the core rejects a response it emits `MSG_RETRY`, a one-byte message with
no player field. Both seats' views contain it, and nothing in the message says
which processor is waiting. Three things follow, and the first attempt got all
three wrong:

1. **Two seats answer one retry.** Both views show the retry, both seats still
   have an old prompt id, both answer, and the second response is queued against
   the next prompt. The stream desyncs and never recovers: in the first attempt
   the engine sat in a retry loop for 800,000 iterations on all three seeds.
2. **The retry is not necessarily for the last prompt that seat saw.** A retry
   arrives after the core rejects an answer, so it belongs to the seat the host
   asked most recently, which is not the same as the last seat that read a view.
3. **Repeating the rejected answer is not a recovery.** The raw test driver
   recovers by answering the phase commands differently (leave the phase), so
   the seat surface has to allow exactly that: reopen the prompt so the same
   prompt id can be answered a second time, with a different answer.

The candidate fix, not yet proven:

- The host tracks `last_asked_seat`, set whenever it arms or reopens a prompt.
- `ocg_duel_view` strips `MSG_RETRY` from any view whose seat is not
  `last_asked_seat`, so exactly one seat can answer a retry.
- For `last_asked_seat`, a retry reopens the prompt it already answered
  (`prompt_open = 1`, `prompt_answered = 0`, same prompt id) and keeps the frame
  in the view so the caller knows to answer again.
- An accepted answer closes the prompt (`prompt_open = 0`), so `waiting` means
  "this seat owes an answer right now".

## What the test harness must respect

- **One answer per pump.** A second response queued before the core consumes the
  first lands on the next prompt. The host-mode test must answer at most once
  between two `ocg_duel_process` calls.
- **Answer from the seat's own view.** The policy parses the prompt frame out of
  the seat view, not out of the raw batch, or the test proves nothing about the
  surface.
- **The same three seeds and the same winners** as the raw path (11 player=1,
  22 player=0, 33 player=1), with `opponent_draws_with_codes=0` in seat 0's view
  and the owner's own draws still visible.
- **Forged token and stale prompt id refused**, and both counted.

## State

Branch `instinct/ocg-seat-audience` at `e565979`: the audience matrix, the
strict view (passes every real batch, zero refusals), and the pure seat layer
(tokens, prompt ids, refusals) are on it and proven. The duel-bound half above
is not, and `process()`, `respond()` and `query_location(viewer, ...)` stay
exported until it is.
