/* ocg_seat - host-bound seat authority for one duel (#83, slice 3).
 *
 * The bridge used to take a seat as a plain integer argument, so any GDScript
 * caller could ask for the other seat's view or answer a prompt it was never
 * given. This module holds the two seats behind opaque tokens that only the host
 * hands out, and binds each answer to the prompt id the host issued.
 */
#ifndef OCG_SEAT_H
#define OCG_SEAT_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define OCG_SEAT_OK 0
#define OCG_SEAT_BAD_TOKEN 1
#define OCG_SEAT_NO_PROMPT 2
#define OCG_SEAT_STALE_PROMPT 3
#define OCG_SEAT_ALREADY_ANSWERED 4
#define OCG_SEAT_BAD_ARGUMENT 5
/* A view carried a prompt frame for a seat with no prompt id bound to it. Such a
 * prompt cannot be answered - the answer would go to prompt 0 - so the view is
 * refused instead of emitted. This code exists to be counted, not to be handled:
 * a normal duel refuses none. */
#define OCG_SEAT_UNBOUND_PROMPT 6

#define OCG_SEAT_HISTORY 8
/* A batch is pumped once and handed to one seat. Public frames belong to both
 * seats, so the seat that did not pump keeps them here until it polls. */
#define OCG_SEAT_PENDING_CAP (32u * 1024u)

struct ocg_duel; /* ocg_bridge.h */

typedef struct ocg_seat_host {
    struct ocg_duel *duel;
    uint64_t token[2];
    uint32_t prompt_id[2];
    uint8_t prompt_open[2];
    uint8_t prompt_answered[2];
    int last_asked_seat;
    uint8_t prompt_copy[2][4096];
    uint32_t prompt_copy_len[2];
    uint32_t refused[8];
    uint32_t last_answered[2];
    uint8_t history[OCG_SEAT_HISTORY][2];
    uint8_t history_len;
    uint8_t pending[2][OCG_SEAT_PENDING_CAP];
    uint32_t pending_len[2];
    uint32_t pending_frames[2];
    uint32_t pending_dropped[2];
    uint32_t pending_drains[2];
    /* Refusals that name their cause: a view holding a prompt the seat could not
     * answer, with the seat, the message type and the view it came from. */
    uint32_t views;
    uint32_t unbound_prompt;
    uint32_t unbound_last_seat;
    uint32_t unbound_last_view;
    uint8_t unbound_last_type;
} ocg_seat_host;

int ocg_seat_open(ocg_seat_host *host, uint64_t entropy);
int ocg_seat_resolve(const ocg_seat_host *host, uint64_t token, int *seat);
uint32_t ocg_seat_arm_prompt(ocg_seat_host *host, int seat);
uint32_t ocg_seat_pending(const ocg_seat_host *host, uint64_t token, int *err);
int ocg_seat_consume_answer(ocg_seat_host *host, uint64_t token, uint32_t prompt_id);
/* Refuse an answer that cannot be what this prompt asked for, before any prompt
 * state moves. Returns OCG_SEAT_OK when the answer is the right shape. */
int ocg_seat_check_answer_shape(const ocg_seat_host *host, int seat,
                                uint32_t prompt_id, const void *data,
                                uint32_t len);

int ocg_seat_reopen_retry(ocg_seat_host *host, int seat);
int ocg_seat_waiting(const ocg_seat_host *host, int seat);
int ocg_seat_last_asked(const ocg_seat_host *host);
void ocg_seat_record_refusal(ocg_seat_host *host, int code, int seat);
uint32_t ocg_seat_refusals(const ocg_seat_host *host, int code);
/* Count an unbound-prompt refusal and remember where it came from. */
void ocg_seat_note_unbound(ocg_seat_host *host, int seat, uint8_t type);
/* How many unbound-prompt refusals happened, and the last one's seat and type. */
uint32_t ocg_seat_unbound_prompt(const ocg_seat_host *host, int *seat, int *type);
/* Public-frame queue: how many frames are waiting, how many were delivered on a
 * drain, and how many were dropped because the seat never came back for them. */
uint32_t ocg_seat_pending_frames(const ocg_seat_host *host, int seat);
uint32_t ocg_seat_pending_dropped(const ocg_seat_host *host, int seat);
uint32_t ocg_seat_pending_drains(const ocg_seat_host *host, int seat);

/* Duel-bound half (ocg_host.c). */
int ocg_seat_host_bind(ocg_seat_host *host, struct ocg_duel *duel);
int ocg_duel_view(ocg_seat_host *host, uint64_t token, uint8_t *out,
                  uint32_t out_capacity, uint32_t *out_len,
                  uint8_t *refused_type, uint32_t *prompt_id, int *is_retry);
int ocg_duel_answer(ocg_seat_host *host, uint64_t token, uint32_t prompt_id,
                    const void *data, uint32_t len);

#ifdef __cplusplus
}
#endif

#endif
