# Reconciling this branch with PR #109

Written 30 December, while #109 (`chatgpt/fix-seat-redaction-and-response-validation`,
head `c6e10d42c11297f75d331fd1b16a258d49419b92`, base `3e2aee1`) was open and
unmerged. This note exists so the next person does not have to rediscover the
overlap. It is a note about two branches; it is not a review of #109 and nothing
here was posted there.

Our branch is `instinct/duel-field-real`. It has to work on its own if #109 never
lands, so nothing here was resolved by deleting our own coverage.

## What #109 already covers

- `native/ocg_bridge/ocg_audience.c`, the public classifier
  (`ocg_audience_classify`): it adds `case 92` (MSG_RECOVER), `case 94`
  (MSG_LPUPDATE) and `case 100` (MSG_PAY_LPCOST) as public. We added 92 and 94.
  Theirs is a superset.
- `native/ocg_bridge/ocg_seat.c`, `ocg_seat_check_answer_shape` (line 244 in
  their head): it requires a four-byte index for MSG_SELECT_OPTION
  (`case 14: case 143`, line 278). **This independently corroborates the type 14
  finding**: the answer to MSG_SELECT_OPTION is a four-byte index, not one byte,
  because the core reads `returns.at<int32_t>(0)` in `playerop.cpp`. Two branches
  arriving at the same rule from different directions is the strongest evidence
  we have for it, and it is worth remembering rather than rediscovering.

## What #109 does not cover, and we keep

- **Hint routing.** Their `ocg_audience.c` still refuses every MSG_HINT subtype
  except EVENT (1) and SELECTMSG (3), and a refused frame fails the whole batch.
  A real duel dies on the first other hint subtype and loses the damage frame
  behind it. Ours routes every hint to the seat it is addressed to and nowhere
  else.
- **The public-frame queue between seats.** A batch is pumped once and filtered
  for one seat, so the other seat never sees the public frames in it. Their
  `ocg_host.c` change is about sanitising the cached prompt and keeping a private
  raw copy for preflight; it has no queue, and `ocg_seat.h` has no queue fields.
  Ours adds `pending[2]`, `pending_len`, `pending_frames`, `pending_dropped`,
  `pending_drains` and `queue_public_frames()`.

## The two conflicting hunks, and the order to resolve them in

A trial merge (throwaway worktree, aborted, nothing pushed) conflicts in exactly
two files. `ocg_host.c` and `ocg_seat.h` merge cleanly: our queue and their
`prompt_raw_copy` sit in different places.

1. `native/ocg_bridge/ocg_audience.c`, in `ocg_audience_classify`, ours around
   line 340 and theirs around line 599.
   Both add 91/92/94 to the same switch; theirs also adds 100. Duplicate case
   labels do not compile, so this is a hard conflict.
   **Resolve by taking theirs** (91/92/94/100) and keeping our comment style if
   it still reads. Nothing is lost: their set contains ours.

2. `native/ocg_bridge/ocg_seat.c`, ours around line 104 (`answer_shape`) against
   their rewritten helpers (`seat_read_u16`, `seat_answer_select_cards`,
   `ocg_seat_check_answer_shape`).
   Their rewrite **deletes the function our edit lives in**. Taking their side
   drops our `case 14: *bytes = 4` line.
   **Resolve by taking theirs, and only because their preflight carries the same
   four-byte rule for case 14.** The fix is not lost; the location moves. If that
   ever stops being true, the rule has to go back in by hand.

Order: resolve `ocg_seat.c` first, because it is the one where dropping our side
is only safe by inspection, then `ocg_audience.c`, then re-run the bridge tests
and the burn and beater duels. A clean merge is not evidence; the duels are.

## What was not established

- PR #104 reads `closed` with `merged: false` on the surface we have. So do #100
  and #103, which were squash-merged with merge commits, so that flag is not
  trustworthy here. #104's real outcome needs the full PR object, and until
  someone has it, treat #104 as **open**.
- PR #106's head moved to `1c0763525e5420445bf7768b5553b37ecc710105` while its
  body still claims `348cdd4` as the exact head, so its stated test results do
  not describe the current head. The type 14 finding above applies to both.
