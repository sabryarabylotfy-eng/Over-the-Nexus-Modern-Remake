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

static uint32_t put_select_counter_prompt(uint8_t *out) {
    uint8_t body[27] = {0};
    body[0] = 0u; /* prompt owner */
    const uint16_t required = 3u;
    memcpy(body + 3u, &required, 2u);
    const uint32_t count = 2u;
    memcpy(body + 5u, &count, 4u);
    /* Candidate 0 is seat 0's face-up card with two counters. */
    wr32(body + 9u, 111u); body[13u] = 0u; body[14u] = 0x04u; body[16u] = 2u;
    /* Candidate 1 is seat 1's card with two counters; the host view hides it. */
    wr32(body + 18u, 222u); body[22u] = 1u; body[23u] = 0x04u; body[25u] = 2u;
    wr32(out, 28u); out[4] = 22u;
    memcpy(out + 5u, body, sizeof body);
    return 32u;
}

static void test_counter_preflight_uses_raw_metadata_not_redacted_view(void) {
    ocg_duel duel; ocg_seat_host host; init_host(&duel, &host);
    duel.batch_len = put_select_counter_prompt(duel.batch);
    uint8_t view[128], refused = 0; uint32_t len = 0, pid = 0; int retry = 0;

    assert(ocg_duel_view(&host, host.token[0], view, sizeof view, &len,
                         &refused, &pid, &retry) == OCG_SEAT_OK);
    assert(len == 32u && pid != 0u);
    /* UI/cache copy redacts opponent code and counter availability. */
    assert(rd32(view + 23u) == 0u);
    assert(view[30u] == 0u && view[31u] == 0u);
    assert(rd32(host.prompt_copy[0] + 23u) == 0u);
    assert(view[30u] == host.prompt_copy[0][30u]);
    /* The private preflight copy retains the actual engine metadata. */
    assert(rd32(host.prompt_raw_copy[0] + 23u) == 222u);
    assert(host.prompt_raw_copy[0][30u] == 2u &&
           host.prompt_raw_copy[0][31u] == 0u);

    const int16_t legal_split[2] = {1, 2};
    assert(ocg_duel_answer(&host, host.token[0], pid, legal_split,
                           sizeof legal_split) == OCG_SEAT_OK);
    assert(duel.response_calls == 1u);
    assert(ocg_seat_waiting(&host, 0) == 0);
}

static uint32_t put_select_tribute_prompt(uint8_t *out) {
    uint8_t body[36] = {0};
    body[0] = 0u; /* prompt owner */
    body[1] = 0u; /* not cancelable */
    const uint32_t minimum = 1u, maximum = 2u, count = 2u;
    memcpy(body + 2u, &minimum, 4u);
    memcpy(body + 6u, &maximum, 4u);
    memcpy(body + 10u, &count, 4u);
    /* Own candidate with release value 1. */
    wr32(body + 14u, 111u); body[18u] = 0u; body[19u] = 0x04u; body[24u] = 1u;
    /* Opponent candidate with release value 1; code and release are hidden in UI. */
    wr32(body + 25u, 222u); body[29u] = 1u; body[30u] = 0x04u; body[35u] = 1u;
    wr32(out, 37u); out[4] = 20u;
    memcpy(out + 5u, body, sizeof body);
    return 41u;
}

static void test_tribute_preflight_uses_raw_release_value(void) {
    ocg_duel duel; ocg_seat_host host; init_host(&duel, &host);
    duel.batch_len = put_select_tribute_prompt(duel.batch);
    uint8_t view[128], refused = 0; uint32_t len = 0, pid = 0; int retry = 0;
    assert(ocg_duel_view(&host, host.token[0], view, sizeof view, &len,
                         &refused, &pid, &retry) == OCG_SEAT_OK);
    assert(len == 41u && pid != 0u);
    assert(rd32(view + 30u) == 0u);
    assert(view[40u] == 0u);
    assert(rd32(host.prompt_raw_copy[0] + 30u) == 222u);
    assert(host.prompt_raw_copy[0][40u] == 1u);

    /* Select only the opponent candidate. It contributes release value 1 in
     * the pinned engine, even though that metadata is absent from the UI copy. */
    const uint8_t response[12] = {0,0,0,0, 1,0,0,0, 1,0,0,0};
    assert(ocg_duel_answer(&host, host.token[0], pid, response,
                           sizeof response) == OCG_SEAT_OK);
    assert(duel.response_calls == 1u);
    assert(ocg_seat_waiting(&host, 0) == 0);
}

int main(void) {
    test_both_seats_receive_prompts_from_one_batch();
    test_duplicate_same_seat_prompts_fail_closed();
    test_cached_select_card_prompt_is_already_sanitized();
    test_counter_preflight_uses_raw_metadata_not_redacted_view();
    test_tribute_preflight_uses_raw_release_value();
    puts("HOST LIFECYCLE TESTS PASSED");
    return 0;
}
