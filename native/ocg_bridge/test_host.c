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

static uint32_t put_select_card_prompt(uint8_t *out, uint8_t seat) {
    uint8_t body[28] = {0}; /* 14-byte header + one 14-byte candidate */
    body[0] = seat;
    body[1] = 0;
    const uint32_t one = 1u;
    memcpy(body + 2, &one, 4);
    memcpy(body + 6, &one, 4);
    memcpy(body + 10, &one, 4);
    const uint32_t hidden_code = 46986414u;
    memcpy(body + 14, &hidden_code, 4);
    body[18] = (uint8_t)(1u - seat); /* opponent controls this candidate */
    body[19] = 0x04u;                /* MZONE */
    const uint32_t facedown = 0x0Au;
    memcpy(body + 24, &facedown, 4);
    wr32(out, 29u); /* type byte + 28-byte body */
    out[4] = 15u;
    memcpy(out + 5, body, sizeof body);
    return 33u;
}

static void test_cached_select_card_prompt_is_already_sanitized(void) {
    ocg_duel duel; ocg_seat_host host; init_host(&duel, &host);
    duel.batch_len = put_select_card_prompt(duel.batch, 0u);
    uint8_t view[128], refused = 0; uint32_t len = 0, pid = 0; int retry = 0;

    /* Seat 1 pumps the one shared native batch. The host also caches seat 0's
     * prompt for later. That cache must be sanitized before it is stored. */
    assert(ocg_duel_view(&host, host.token[1], view, sizeof view, &len,
                         &refused, &pid, &retry) == OCG_SEAT_OK);
    assert(len == 0u);
    assert(host.prompt_copy_len[0] == 33u);
    assert(rd32(host.prompt_copy[0] + 19u) == 0u);

    /* First and repeated retrievals for seat 0 both return the redacted card. */
    len = 0;
    assert(ocg_duel_view(&host, host.token[0], view, sizeof view, &len,
                         &refused, &pid, &retry) == OCG_SEAT_OK);
    assert(len == 33u && pid != 0u && rd32(view + 19u) == 0u);
    len = 0;
    assert(ocg_duel_view(&host, host.token[0], view, sizeof view, &len,
                         &refused, &pid, &retry) == OCG_SEAT_OK);
    assert(len == 33u && rd32(view + 19u) == 0u);
}

int main(void) {
    test_both_seats_receive_prompts_from_one_batch();
    test_duplicate_same_seat_prompts_fail_closed();
    test_cached_select_card_prompt_is_already_sanitized();
    puts("HOST LIFECYCLE TESTS PASSED");
    return 0;
}
