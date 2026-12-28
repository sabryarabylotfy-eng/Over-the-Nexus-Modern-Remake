/* Tests for the per-seat audience filter (#83, slice 2).
 * Frames are built by hand from the pinned core's layouts, so this needs no
 * engine and no card data. */
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include "ocg_bridge.h"

static uint32_t rd(const uint8_t *p) { uint32_t v; memcpy(&v, p, 4); return v; }
static void wr(uint8_t *p, uint32_t v) { memcpy(p, &v, 4); }

static uint32_t put_frame(uint8_t *out, uint8_t type, const uint8_t *body, uint32_t body_len) {
    const uint32_t payload = 1u + body_len;
    wr(out, payload);
    out[4] = type;
    if (body_len) memcpy(out + 5, body, body_len);
    return 4u + payload;
}

/* MSG_DRAW: u8 player, u32 count, count*(u32 code, u32 position) */
static uint32_t put_draw(uint8_t *out, uint8_t player, uint32_t count,
                         const uint32_t *codes, const uint32_t *positions) {
    uint8_t body[1 + 4 + 8 * 4];
    uint32_t n = 0;
    body[n++] = player;
    wr(body + n, count); n += 4;
    for (uint32_t i = 0; i < count; ++i) {
        wr(body + n, codes[i]); n += 4;
        wr(body + n, positions[i]); n += 4;
    }
    return put_frame(out, 90, body, n);
}

/* MSG_MOVE: u32 code, from(10), to(10), u32 reason - the core writes loc_info
   field by field (u8 controler, u8 location, u32 sequence, u32 position). */
static uint32_t put_move(uint8_t *out, uint32_t code,
                         uint8_t from_loc, uint32_t from_pos,
                         uint8_t to_loc, uint32_t to_pos) {
    uint8_t body[28];
    memset(body, 0, sizeof body);
    wr(body, code);
    body[4] = 0;            /* from controller */
    body[5] = from_loc;
    wr(body + 6, 0);        /* from sequence */
    wr(body + 10, from_pos);
    body[14] = 1;           /* to controller */
    body[15] = to_loc;
    wr(body + 16, 0);       /* to sequence */
    wr(body + 20, to_pos);
    wr(body + 24, 0x40);    /* reason */
    return put_frame(out, 50, body, 28);
}

static uint8_t in[512], out[512];
static uint32_t out_len = 0, unknown = 0;

static void test_draw_redacted_for_the_other_seat(void) {
    const uint32_t codes[2] = {89631139u, 46986414u};
    const uint32_t positions[2] = {0x2u, 0x2u};
    const uint32_t len = put_draw(in, 1, 2, codes, positions);

    /* payload = out + 4: [0]=type [1]=player [2..5]=count [6..]=cards */
    const uint8_t *p;

    /* The drawing seat keeps both codes. */
    assert(ocg_duel_filter_batch(in, len, 1, out, sizeof out, &out_len, &unknown) == OCG_AUDIENCE_OK);
    p = out + 4;
    assert(rd(p + 2) == 2u);                              /* count is public */
    assert(rd(p + 6) == 89631139u && rd(p + 14) == 46986414u);
    assert(rd(p + 10) == 0x2u && rd(p + 18) == 0x2u);     /* positions are public */

    /* Every other seat sees the draw but not the identities. */
    assert(ocg_duel_filter_batch(in, len, 0, out, sizeof out, &out_len, &unknown) == OCG_AUDIENCE_OK);
    p = out + 4;
    assert(rd(p + 2) == 2u);
    assert(rd(p + 6) == 0u && rd(p + 14) == 0u);
    assert(rd(p + 10) == 0x2u && rd(p + 18) == 0x2u);
}

static void test_move_visibility(void) {
    /* Face-down hand -> deck: the identity stays hidden from everyone. */
    uint32_t len = put_move(in, 12345678u, 0x02, 0x2, 0x01, 0x2);
    assert(ocg_duel_filter_batch(in, len, 0, out, sizeof out, &out_len, &unknown) == OCG_AUDIENCE_OK);
    assert(rd(out + 5) == 0u);

    /* To the graveyard: public, so the code survives. */
    len = put_move(in, 12345678u, 0x02, 0x2, 0x10, 0x1);
    assert(ocg_duel_filter_batch(in, len, 0, out, sizeof out, &out_len, &unknown) == OCG_AUDIENCE_OK);
    assert(rd(out + 5) == 12345678u);

    /* Face-up on the field: public. */
    len = put_move(in, 87654321u, 0x02, 0x2, 0x04, 0x1);
    assert(ocg_duel_filter_batch(in, len, 1, out, sizeof out, &out_len, &unknown) == OCG_AUDIENCE_OK);
    assert(rd(out + 5) == 87654321u);
}

static void test_malformed_and_limits(void) {
    /* Truncated frame. */
    uint32_t len = put_draw(in, 0, 1, (const uint32_t[]){1u}, (const uint32_t[]){0x2u});
    assert(ocg_duel_filter_batch(in, len - 1, 0, out, sizeof out, &out_len, &unknown) == OCG_AUDIENCE_MALFORMED);
    assert(out_len == 0u);

    /* Draw whose declared count disagrees with its length. */
    len = put_draw(in, 0, 2, (const uint32_t[]){1u, 2u}, (const uint32_t[]){0x2u, 0x2u});
    in[5 + 1 + 0] = 3; /* claim three cards in a two-card payload */
    assert(ocg_duel_filter_batch(in, len, 0, out, sizeof out, &out_len, &unknown) == OCG_AUDIENCE_MALFORMED);

    /* Move with the wrong payload size. */
    len = put_move(in, 5u, 0x02, 0x2, 0x10, 0x1);
    assert(ocg_duel_filter_batch(in, len - 1, 0, out, sizeof out, &out_len, &unknown) == OCG_AUDIENCE_MALFORMED);

    /* Zero-length frame. */
    wr(in, 0u);
    assert(ocg_duel_filter_batch(in, 4u, 0, out, sizeof out, &out_len, &unknown) == OCG_AUDIENCE_MALFORMED);

    /* Out buffer too small. */
    len = put_draw(in, 0, 1, (const uint32_t[]){7u}, (const uint32_t[]){0x2u});
    assert(ocg_duel_filter_batch(in, len, 0, out, 8u, &out_len, &unknown) == OCG_AUDIENCE_BUFFER_TOO_SMALL);

    /* Seat outside 0..1. */
    assert(ocg_duel_filter_batch(in, len, 2, out, sizeof out, &out_len, &unknown) == OCG_AUDIENCE_MALFORMED);
}

static void test_unknown_types_are_counted(void) {
    const uint8_t body[1] = {0x02};
    const uint32_t len = put_frame(in, 41, body, 1); /* MSG_NEW_PHASE */
    assert(ocg_duel_filter_batch(in, len, 0, out, sizeof out, &out_len, &unknown) == OCG_AUDIENCE_OK);
    assert(unknown == 1u);
    assert(out_len == len);
    assert(out[4] == 41);
}

int main(void) {
    test_draw_redacted_for_the_other_seat();
    test_move_visibility();
    test_malformed_and_limits();
    test_unknown_types_are_counted();
    printf("AUDIENCE TESTS PASSED\n");
    return 0;
}
