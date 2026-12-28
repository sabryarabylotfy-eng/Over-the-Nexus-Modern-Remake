/* ocg_seat - host-bound seat authority for one duel (#83, slice 3).
 *
 * The bridge used to take a seat as a plain integer argument
 * (`query_location(viewer, ...)`, a response with no owner), so any GDScript
 * caller could ask for the other seat's view or answer a prompt it was never
 * given. This module holds the two seats behind opaque tokens that only the
 * host hands out, and binds each answer to the prompt id the host issued.
 *
 * Rules:
 *   - The host owns two tokens, one per seat, created once when the host opens.
 *     They are never reused, never reissued, and never accepted from a caller
 *     that did not get them from this host.
 *   - A token names exactly one seat. There is no "viewer" parameter anywhere
 *     in this surface.
 *   - A prompt belongs to the seat it was delivered to, and carries a prompt id
 *     that increases for every prompt on that seat. An answer is accepted only
 *     for the seat's current prompt id, and only once: a stale id, a future id,
 *     or a second answer for the same prompt is refused and counted.
 *   - Refusals are never exceptions: the caller gets a result code and the
 *     host counts what happened, so a refusal is visible instead of silent.
 */
#ifndef OCG_SEAT_H
#define OCG_SEAT_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define OCG_SEAT_OK 0
#define OCG_SEAT_BAD_TOKEN 1      /* token is not one of this host's two */
#define OCG_SEAT_NO_PROMPT 2      /* that seat has no prompt waiting */
#define OCG_SEAT_STALE_PROMPT 3   /* prompt id is not the seat's current one */
#define OCG_SEAT_ALREADY_ANSWERED 4 /* the current prompt was already answered */
#define OCG_SEAT_BAD_ARGUMENT 5

#define OCG_SEAT_HISTORY 8

typedef struct ocg_seat_host {
    uint64_t token[2];       /* per seat; zero means "not created" */
    uint32_t prompt_id[2];   /* id of the seat's current prompt, 0 = none */
    uint8_t prompt_open[2];  /* 1 while that prompt is unanswered */
    uint32_t refused[6];     /* counters indexed by the OCG_SEAT_* refusal codes */
    uint32_t last_answered[2]; /* id of the seat's most recent accepted answer */
    uint8_t history[OCG_SEAT_HISTORY][2]; /* last refusal: code, seat */
    uint8_t history_len;
} ocg_seat_host;

/* Create the host and its two tokens. entropy must differ per duel: the same
 * entropy produces the same tokens, which is exactly what the tests want and
 * exactly what a duel must not do. Returns OCG_SEAT_OK or OCG_SEAT_BAD_ARGUMENT
 * (a zero entropy is refused, because it would make token 0 look like "none"). */
int ocg_seat_open(ocg_seat_host *host, uint64_t entropy);

/* Resolve a token to a seat. Returns OCG_SEAT_OK and writes *seat, or
 * OCG_SEAT_BAD_TOKEN. */
int ocg_seat_resolve(const ocg_seat_host *host, uint64_t token, int *seat);

/* Hand the seat a new prompt and return its id. Called by the host when a
 * prompt for that seat is delivered. A seat can only have one prompt open at a
 * time; arming a second one supersedes the first and invalidates its id. */
uint32_t ocg_seat_arm_prompt(ocg_seat_host *host, int seat);

/* The seat's current prompt id, or 0 when nothing is waiting. */
uint32_t ocg_seat_pending(const ocg_seat_host *host, uint64_t token, int *err);

/* Accept one answer for the prompt the token's seat is waiting on.
 * On OCG_SEAT_OK the prompt is closed and a second answer for the same id is
 * refused with OCG_SEAT_ALREADY_ANSWERED. Every refusal is counted. */
int ocg_seat_consume_answer(ocg_seat_host *host, uint64_t token,
                            uint32_t prompt_id);

/* Number of refusals of one kind since the host opened. */
uint32_t ocg_seat_refusals(const ocg_seat_host *host, int code);

#ifdef __cplusplus
}
#endif

#endif
