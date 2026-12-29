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

## Second attempt, 2026-12-29 00:45 EET: where it actually stalls (SUPERSEDED - wrong hypothesis)

> **Superseded.** The stall was not retry attribution. It was a prompt for the
> other seat being dropped from the batch before the reader ever saw it. See
> "Resolution" at the end of this file. Everything below is kept as the record
> of a hypothesis that cost a night; do not build on it.

Rewritten with the retry attribution the first attempt lacked (host remembers the
seat it asked, strips `MSG_RETRY` from every other seat's view, re-presents the
answered prompt with the same id so it can be answered differently, and never
pumps while a prompt is still unanswered). Result: a real duel runs through the
tokens for about sixty pumps - draws, phases, idle commands, chains, summons,
battle - and then stops on one prompt.

The stall, measured:
- the engine emits a bare `MSG_RETRY` batch, one byte, every pump from then on;
- the seat's remembered prompt is `MSG_SELECT_CHAIN`, 16 bytes, player 0,
  spe_count 0, forced 0, both hint timings 0, count 0;
- answering it `-1` and answering it `0` produce the identical storm, same
  counts to the digit, so the answer's content is not reaching the processor the
  engine is waiting on.

That last line is the finding. It rules out "the wrong answer" and leaves "the
wrong processor": the response is being applied to something other than the
processor that emitted the retry. The strongest remaining lead is a prompt frame
that was dropped from a view - the addressed rule drops any frame whose player
byte is not the seat, and if one prompt type's player byte is not where this code
reads it, that processor waits forever while another one gets answered.

What was ruled out in the same run: forged token refused and counted; stale and
duplicate prompt ids refused and counted; the view's redaction correct on the
same duel (the owner's draws visible, the opponent's codes zeroed).

Next, in this order:
1. Log every prompt frame the bridge drops, with its type and the player byte
   that caused the drop, for one duel. If a dropped frame is a prompt, that is
   the bug and the fix is the player-byte offset for that type.
2. Failing that, compare the raw path and the host path message by message from
   the same seed to find the first divergence.

The work was reverted again rather than pushed at the time. Branch head was
`29906c4` then.

## Resolution, 2026-12-29 00:44 EET: a prompt for the other seat was dropped

The lead at the end of the last section was right, and step 1 confirmed it: the
dropped frame was a prompt. One pump consumes the whole batch of frames, and the
reader's view dropped every frame whose player byte was not the seat - prompts
included. So the seat that owned a prompt never saw it, waited forever, and the
other seat kept getting answered. That is why it presented as a retry problem
and why every retry-side fix changed nothing: retries were never the mechanism.

The fix, on `9a4af7b`:
- the host captures every prompt frame for its own seat out of the raw batch
  *before* any filtering, copies it per seat, and arms that seat's prompt;
- the view never pumps while a prompt is unanswered, and a retry only
  re-presents to the seat the prompt belongs to;
- re-answering an already answered prompt returns `ALREADY_ANSWERED` rather than
  `NO_PROMPT`, so the real error is no longer swallowed.

Proof, through the token surface only, nothing calling `process()` or `respond()`
directly:

| seed | turns | answered | retries | winner | own draws w/ codes | opponent |
|-----:|------:|---------:|--------:|-------:|-------------------:|---------:|
| 11 | 11 | 330 | 3 | player 1 | 8 | 0 |
| 22 | 11 | 366 | 2 | player 0 | 8 | 0 |
| 33 |  9 | 282 | 2 | player 1 | 7 | 0 |

The raw path produces the same winners on all three seeds. Forged token refused
and counted; an answer with no prompt refused. CI on `9a4af7b` runs the same
three duels on the runner (Native bridge, step "Drive real duels through the
seat surface") and passes.

Withdrawn on branch `instinct/ocg-seat-cutover` (commit `e6b6f54`): `process()`,
`respond()` and `query_location(viewer, ...)` are gone from the class, and
GDScript has `seat_open`, `seat_token`, `seat_view`, `seat_answer`,
`seat_query_location`, `seat_refusals` and `seat_waiting` instead. A card query
now takes the seat's token, so a caller cannot point a query at the other side.

The cutover is proven by `test_duel.gd`, which drives a real duel through the
seat surface only, on seeds 11, 22 and 33, with a winner required on each. The
GDExtension workflow runs those three seeds. Until that run is green the
cutover is unproven, and `9a4af7b` on `instinct/ocg-seat-audience` remains the
proven head.

## Before you change this path

`docs/duel/PITFALLS.md` lists the traps in the seat, audience and card-script
path, each with the symptom and what catches it. Every one of them fails
silently, so read it first.
