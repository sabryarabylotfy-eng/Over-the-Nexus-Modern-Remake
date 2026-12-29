/* Host lifecycle regression tests using a deterministic fake native duel.
 * These tests exercise capture, per-seat retrieval, duplicate prompt refusal,
 * malformed-answer preservation and the void native response call boundary. */
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include "ocg_seat.h"
#include "ocg_bridge.h"
#include "ocg_audience.h"

struct ocg_duel {
    uint8_t batch[256];
    uint32_t batch_len;
    int pumped;
    int response_calls;
    uint8_t last_response[16];
    uint32_t last_response_len;
};

static uint32_t rd32(const uint8_t *p) {
    uint32_t v = 0; memcpy(&v, p, 4); return v;
}
static void wr32(uint8_t *p, uint32_t v) { memcpy(p, &v, 4); }

static uint32_t put_prompt(uint8_t *out, uint8_t seat) {
    uint8_t body[9] = {0};
    body[0] = seat; /* SELECT_YESNO: player + u64 description */
    return (wr32(out, 10u), out[4] = 13u, memcpy(out + 5, body, sizeof body),
            14u);
}

const uint8_t *ocg_duel_process(ocg_duel *d, uint32_t *len) {
    if (len) *len = 0;
    if (!d || d->pumped) return NULL;
    d->pumped = 1;
    if (len) *len = d->batch_len;
    return d->batch;
}
void ocg_duel_respond(ocg_duel *d, const void *data, uint32_t len) {
    if (!d || !data || len > sizeof d->last_response) return;
    memcpy(d->last_response, data, len);
    d->last_response_len = len;
    d->response_calls++;
}

static void init_host(ocg_duel *duel, ocg_seat_host *host) {
    memset(duel, 0, sizeof *duel);
    assert(ocg_seat_open(host, 0xA11CEu) == OCG_SEAT_OK);
    assert(ocg_seat_host_bind(host, duel) == OCG_SEAT_OK);
}

static void test_both_seats_receive_prompts_from_one_batch(void) {
    ocg_duel duel; ocg_seat_host host; init_host(&duel, &host);
    duel.batch_len = put_prompt(duel.batch, 0);
    duel.batch_len += put_prompt(duel.batch + duel.batch_len, 1);

    uint8_t view[128], refused = 0; uint32_t len = 0, pid0 = 0, pid1 = 0; int retry = 0;
    assert(ocg_duel_view(&host, host.token[0], view, sizeof view, &len, &refused, &pid0, &retry) == OCG_SEAT_OK);
    assert(len == 14u && view[4] == 13u && view[5] == 0u && pid0 != 0u);
    /* Seat 0 is waiting, but seat 1 must still retrieve its already-captured prompt. */
    len = 0;
    assert(ocg_duel_view(&host, host.token[1], view, sizeof view, &len, &refused, &pid1, &retry) == OCG_SEAT_OK);
    assert(len == 14u && view[4] == 13u && view[5] == 1u && pid1 != 0u);

    const uint8_t short_answer = 0;
    assert(ocg_duel_answer(&host, host.token[0], pid0, &short_answer, 1) == OCG_SEAT_BAD_ARGUMENT);
    assert(ocg_seat_waiting(&host, 0) == 1 && duel.response_calls == 0);
    const uint8_t valid_answer[4] = {0};
    assert(ocg_duel_answer(&host, host.token[0], pid0, valid_answer, sizeof valid_answer) == OCG_SEAT_OK);
    assert(ocg_seat_waiting(&host, 0) == 0 && duel.response_calls == 1);
    assert(ocg_duel_answer(&host, host.token[1], pid1, valid_answer, sizeof valid_answer) == OCG_SEAT_OK);
    assert(ocg_seat_waiting(&host, 1) == 0 && duel.response_calls == 2);
}

static void test_duplicate_same_seat_prompts_fail_closed(void) {
    ocg_duel duel; ocg_seat_host host; init_host(&duel, &host);
    duel.batch_len = put_prompt(duel.batch, 0);
    duel.batch_len += put_prompt(duel.batch + duel.batch_len, 0);

    uint8_t view[128], refused = 0; uint32_t len = 99, pid = 0; int retry = 0;
    assert(ocg_duel_view(&host, host.token[0], view, sizeof view, &len, &refused, &pid, &retry) == OCG_AUDIENCE_REFUSED);
    assert(len == 0 && pid == 0 && refused == 13u);
    assert(ocg_seat_waiting(&host, 0) == 0);
    assert(host.prompt_copy_len[0] == 0 && host.prompt_copy_len[1] == 0);
    assert(duel.response_calls == 0);
}

/* A view that carries a prompt the host never bound is not emitted. The pending
 * queue is the one place a frame can outlive the state that produced it, so the
 * leak is forced here rather than imagined: a prompt frame is put straight into
 * seat 0's queue, which is exactly what a misrouted public frame would do. */
static void test_prompt_without_id_is_refused(void) {
    ocg_duel duel; ocg_seat_host host; init_host(&duel, &host);
    duel.pumped = 1; /* nothing comes from the core; the frame comes from the queue */
    host.pending_len[0] = put_prompt(host.pending[0], 0);
    host.pending_frames[0] = 1;

    uint8_t view[128], refused = 0; uint32_t len = 99, pid = 7; int retry = 0;
    const int rc = ocg_duel_view(&host, host.token[0], view, sizeof view, &len, &refused, &pid, &retry);
    assert(rc == OCG_SEAT_UNBOUND_PROMPT);
    assert(len == 0 && pid == 0);
    assert(host.pending_len[0] == 0); /* taken off the queue once, never handed over twice */
    int seat = -1, type = -1;
    assert(ocg_seat_unbound_prompt(&host, &seat, &type) == 1);
    assert(seat == 0 && type == 13);
    assert(ocg_seat_refusals(&host, OCG_SEAT_UNBOUND_PROMPT) == 1);
    /* Not wedged: the next poll finds nothing to hand over and says so, instead of
     * re-emitting the refused frame or claiming progress. */
    len = 99; pid = 7;
    assert(ocg_duel_view(&host, host.token[0], view, sizeof view, &len, &refused, &pid, &retry) == OCG_SEAT_OK);
    assert(len == 0 && pid == 0);
    assert(ocg_seat_refusals(&host, OCG_SEAT_UNBOUND_PROMPT) == 1);
}

int main(void) {
    test_both_seats_receive_prompts_from_one_batch();
    test_duplicate_same_seat_prompts_fail_closed();
    test_prompt_without_id_is_refused();
    puts("HOST LIFECYCLE TESTS PASSED");
    return 0;
}
