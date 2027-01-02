/* Tests for the per-seat audience filter (#83, slice 2).
 * Frames are built by hand from the pinned core's layouts, so this needs no
 * engine and no card data. */
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include "ocg_bridge.h"
#include "ocg_audience.h"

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


static void test_classification_table(void) {
    /* Every type the three real duels in CI actually emit, classified. */
    const uint8_t public_types[] = {1, 5, 32, 40, 41, 60, 61, 63, 64, 65,
                                    70, 71, 72, 73, 74, 75, 76, 83, 91, 92,
                                    93, 94, 96, 100, 101, 102, 130, 131,
                                    132, 133,
                                    110, 111, 112, 113, 114};
    for (unsigned i = 0; i < sizeof public_types; i++)
        assert(ocg_audience_classify(public_types[i]) == OCG_AUD_PUBLIC);
    assert(ocg_audience_classify(33) == OCG_AUD_HAND_SHUFFLE);
    assert(ocg_audience_classify(90) == OCG_AUD_DRAW);
    assert(ocg_audience_classify(50) == OCG_AUD_MOVE);
    assert(ocg_audience_classify(55) == OCG_AUD_SWAP);
    /* MSG_HINT has a dedicated subtype-aware handler. CONFIRM_CARDS is
     * addressed: its first payload byte is the seat that is shown the cards. */
    assert(ocg_audience_classify(2) == OCG_AUD_HINT);
    assert(ocg_audience_classify(31) == OCG_AUD_ADDRESSED);
    const uint8_t location_redacted[] = {53, 54, 160};
    for (unsigned i = 0; i < sizeof location_redacted; i++)
        assert(ocg_audience_classify(location_redacted[i]) == OCG_AUD_LOCATION);
    assert(ocg_audience_classify(62) == OCG_AUD_PUBLIC);
    const uint8_t addressed[] = {10, 11, 12, 13, 14, 15, 16, 18, 19, 20, 21,
                                 22, 23, 24, 25, 26, 140, 141, 142, 143};
    for (unsigned i = 0; i < sizeof addressed; i++)
        assert(ocg_audience_classify(addressed[i]) == OCG_AUD_ADDRESSED);
    /* Types never observed in play and never verified: refused, not passed. */
    const uint8_t unclassified[] = {0, 6, 8, 30, 34, 38, 42, 56,
                                    80, 81, 120, 161, 162, 163,
                                    164, 165, 170, 180, 190, 255};
    for (unsigned i = 0; i < sizeof unclassified; i++)
        assert(ocg_audience_classify(unclassified[i]) == OCG_AUD_REFUSE);
}

static void test_strict_view_refuses_unclassified_types(void) {
    uint8_t view[256]; uint32_t vlen = 0; uint8_t refused_type = 0;
    const uint8_t hint_body[9] = {0};
    /* A batch of one public message passes untouched. */
    const uint8_t phase_body[2] = {0x01, 0x00};
    uint32_t len = put_frame(in, 41, phase_body, 2);
    assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == len && refused_type == 0);

    /* An unclassified type is refused, and nothing is written. */
    len = put_frame(in, 163, hint_body, 9);
    vlen = 12345; refused_type = 0;
    assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_REFUSED);
    assert(vlen == 0);
    assert(refused_type == 163);

    /* An unclassified type is refused too, and it names itself. */
    const uint8_t one[1] = {0};
    len = put_frame(in, 163, one, 1);
    vlen = 12345; refused_type = 0;
    assert(ocg_duel_view_batch(in, len, 1, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_REFUSED);
    assert(vlen == 0 && refused_type == 163);

    /* A public message followed by a refused one refuses the whole batch. */
    uint32_t l1 = put_frame(in, 41, phase_body, 2);
    uint32_t l2 = put_frame(in + l1, 163, hint_body, 9);
    vlen = 12345;
    assert(ocg_duel_view_batch(in, l1 + l2, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_REFUSED);
    assert(vlen == 0 && refused_type == 163);
}

static void test_strict_view_redacts_draw_and_move(void) {
    uint8_t view[256]; uint32_t vlen = 0; uint8_t refused_type = 0;
    const uint32_t codes[2] = {89631139u, 46986414u};
    const uint32_t positions[2] = {0x2u, 0x2u};
    const uint32_t len = put_draw(in, 1, 2, codes, positions);
    /* Seat 0 is not the drawing seat: codes zeroed, count and positions kept. */
    assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == len);
    /* frame: u32 len, u8 type, u8 player, u32 count, then code/position pairs */
    assert(rd(view + 10) == 0u);
    assert(rd(view + 18) == 0u);
    assert(rd(view + 6) == 2u);
    /* The drawing seat keeps its own codes. */
    assert(ocg_duel_view_batch(in, len, 1, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(rd(view + 10) == 89631139u);

    /* A face-down move into the deck keeps no identity for either seat. */
    uint32_t mlen = put_move(in, 12345678u, 0x02, 0x2, 0x01, 0x2);
    assert(ocg_duel_view_batch(in, mlen, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(rd(view + 5) == 0u);
    /* A move into the graveyard is public for both seats. */
    mlen = put_move(in, 12345678u, 0x02, 0x2, 0x10, 0x1);
    assert(ocg_duel_view_batch(in, mlen, 1, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(rd(view + 5) == 12345678u);
}

static uint32_t put_hint(uint8_t *out, uint8_t hint_type, uint8_t player, uint64_t value) {
    uint8_t body[10];
    memset(body, 0, sizeof body);
    body[0] = hint_type;
    body[1] = player;
    memcpy(body + 2, &value, sizeof value);
    return put_frame(out, 2, body, 10);
}

static void test_hint_event_is_addressed_and_other_hints_refuse(void) {
    uint8_t view[256]; uint32_t vlen = 0; uint8_t refused_type = 0;
    const uint32_t event0 = put_hint(in, 1 /* HINT_EVENT */, 0, 27u);
    assert(ocg_duel_view_batch(in, event0, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == event0 && view[4] == 2 && view[5] == 1 && view[6] == 0);
    assert(ocg_duel_view_batch(in, event0, 1, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == 0);

    const uint32_t event1 = put_hint(in, 1 /* HINT_EVENT */, 1, 45u);
    assert(ocg_duel_view_batch(in, event1, 1, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == event1 && view[6] == 1);
    assert(ocg_duel_view_batch(in, event1, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == 0);

    /* HINT_SELECTMSG can carry a card code in its value (playerop.cpp writes
     * pcard->data.code and target->data.code), so it is delivered to the seat it
     * names and to no other seat. */
    const uint32_t selectmsg0 = put_hint(in, 3 /* HINT_SELECTMSG */, 0, 89631139ull);
    assert(ocg_duel_view_batch(in, selectmsg0, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == selectmsg0 && view[5] == 3);
    assert(ocg_duel_view_batch(in, selectmsg0, 1, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == 0);

    /* The announce answers: playerop.cpp writes each one to the player who
     * answered, and each carries only the value that player chose from its own
     * prompt - a race mask, an attribute mask, a number. They reach that seat
     * and no other. */
    const uint8_t announce_hints[3] = {6 /* HINT_RACE */, 7 /* HINT_ATTRIB */, 9 /* HINT_NUMBER */};
    for (int i = 0; i < 3; ++i) {
        const uint32_t frame = put_hint(in, announce_hints[i], 0, 0x1ull);
        assert(ocg_duel_view_batch(in, frame, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
        assert(vlen == frame && view[5] == announce_hints[i] && view[6] == 0);
        assert(ocg_duel_view_batch(in, frame, 1, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
        assert(vlen == 0);
    }

    /* HINT_CODE carries a card code, so it is refused rather than routed. */
    {
        const uint32_t code_hint = put_hint(in, 8 /* HINT_CODE */, 0, 89631139ull);
        vlen = 99; refused_type = 0;
        assert(ocg_duel_view_batch(in, code_hint, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_REFUSED);
        assert(vlen == 0 && refused_type == 2);
    }

    const uint32_t card_hint = put_hint(in, 10 /* HINT_CARD */, 0, 89631139ull);
    vlen = 99; refused_type = 0;
    assert(ocg_duel_view_batch(in, card_hint, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_REFUSED);
    assert(vlen == 0 && refused_type == 2);

    const uint32_t bad_player = put_hint(in, 1, 2, 27u);
    vlen = 99;
    assert(ocg_duel_view_batch(in, bad_player, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);
    assert(vlen == 0);
}

/* MSG_ADD_COUNTER (101): card.cpp:2247 writes u16 counter type, u8 controler,
 * u8 location, u8 sequence, u16 count. card::add_counter only proceeds for an
 * on-field face-up card (card.cpp:2282), so the frame names a card both seats
 * can see. A frame naming any other zone is refused: the same fields would
 * otherwise name a position inside a zone the receiving seat must not see. */
static void test_add_counter_names_only_a_public_zone(void) {
    uint8_t view[256]; uint32_t vlen = 0; uint8_t refused_type = 0;
    uint8_t body[7];
    memset(body, 0, sizeof body);
    body[0] = 0x02; body[1] = 0x00;      /* counter type */
    body[2] = 0;                          /* controler */
    body[3] = 0x04;                       /* MZONE */
    body[4] = 2;                          /* sequence */
    body[5] = 1; body[6] = 0;             /* count */
    const uint32_t counter = put_frame(in, 101, body, sizeof body);
    for (uint8_t seat = 0; seat < 2; ++seat) {
        assert(ocg_duel_view_batch(in, counter, seat, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
        assert(vlen == counter && view[4] == 101);
    }
    /* Removal names the same fields, and is held to the same rule. */
    body[3] = 0x04;
    const uint32_t removal = put_frame(in, 102, body, sizeof body);
    assert(ocg_duel_view_batch(in, removal, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == removal && view[4] == 102);
    body[3] = 0x02; /* hand */
    const uint32_t hidden_removal = put_frame(in, 102, body, sizeof body);
    vlen = 99; refused_type = 0;
    assert(ocg_duel_view_batch(in, hidden_removal, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);
    assert(vlen == 0 && refused_type == 102);
    body[3] = 0x04;

    /* SZONE is the other zone a counter can legally name. */
    body[3] = 0x08;
    const uint32_t spell = put_frame(in, 101, body, sizeof body);
    assert(ocg_duel_view_batch(in, spell, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == spell);

    /* Every other zone is refused rather than shown: hand, deck, extra,
       grave, removed, and a controler byte that is not a seat. */
    const uint8_t hidden_zones[4] = {0x01, 0x02, 0x40, 0x20};
    for (unsigned i = 0; i < sizeof hidden_zones; ++i) {
        body[3] = hidden_zones[i];
        const uint32_t frame = put_frame(in, 101, body, sizeof body);
        vlen = 99; refused_type = 0;
        assert(ocg_duel_view_batch(in, frame, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);
        assert(vlen == 0 && refused_type == 101);
    }
    body[3] = 0x04;
    body[2] = 2; /* not a seat */
    const uint32_t bad_seat = put_frame(in, 101, body, sizeof body);
    assert(ocg_duel_view_batch(in, bad_seat, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);
    assert(vlen == 0);
}

/* MSG_TOSS_COIN (130) and MSG_TOSS_DICE (131): player, count, count results
 * (operations.cpp:6034 and :6112). A result list is public; a malformed one is
 * refused rather than shown. */
static void test_coin_and_dice_results_are_public(void) {
    uint8_t view[256]; uint32_t vlen = 0; uint8_t refused_type = 0;
    const uint8_t coin_body[4] = {0, 2, 1, 0};
    const uint32_t coin = put_frame(in, 130, coin_body, sizeof coin_body);
    assert(ocg_duel_view_batch(in, coin, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == coin && view[4] == 130);

    const uint8_t dice_body[4] = {1, 2, 6, 3};
    const uint32_t dice = put_frame(in, 131, dice_body, sizeof dice_body);
    assert(ocg_duel_view_batch(in, dice, 1, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == dice && view[4] == 131);

    /* A coin result that is not 0 or 1, a die result outside 1-6, a declared
       count that disagrees with the frame, and a player byte that is not a
       seat are all refused. */
    const uint8_t bad_coin[4] = {0, 2, 1, 7};
    const uint32_t f1 = put_frame(in, 130, bad_coin, sizeof bad_coin);
    vlen = 99; refused_type = 0;
    assert(ocg_duel_view_batch(in, f1, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);
    assert(vlen == 0 && refused_type == 130);

    const uint8_t bad_dice[3] = {0, 1, 7};
    const uint32_t f2 = put_frame(in, 131, bad_dice, sizeof bad_dice);
    vlen = 99;
    assert(ocg_duel_view_batch(in, f2, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);
    assert(vlen == 0 && refused_type == 131);

    const uint8_t short_dice[3] = {0, 2, 6};
    const uint32_t f3 = put_frame(in, 131, short_dice, sizeof short_dice);
    vlen = 99;
    assert(ocg_duel_view_batch(in, f3, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);
    assert(vlen == 0);

    const uint8_t bad_player[3] = {2, 1, 3};
    const uint32_t f4 = put_frame(in, 131, bad_player, sizeof bad_player);
    vlen = 99;
    assert(ocg_duel_view_batch(in, f4, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);
    assert(vlen == 0);
}

static void test_ambiguous_hint_fails_closed_and_confirm_is_addressed(void) {
    uint8_t view[256]; uint32_t vlen = 99; uint8_t refused_type = 0;
    const uint32_t hint = put_hint(in, 10 /* HINT_CARD */, 1, 89631139ull);
    assert(ocg_duel_view_batch(in, hint, 1, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_REFUSED);
    assert(vlen == 0 && refused_type == 2);

    /* MSG_CONFIRM_CARDS: u8 player, u32 count, then count x (code, controler,
     * location, sequence). The named seat sees it, the other seat never does. */
    const uint8_t confirm_body[5] = {1, 0, 0, 0, 0};
    const uint32_t confirm = put_frame(in, 31 /* MSG_CONFIRM_CARDS */, confirm_body, sizeof confirm_body);
    vlen = 99; refused_type = 0;
    assert(ocg_duel_view_batch(in, confirm, 1, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == confirm && view[4] == 31);
    assert(ocg_duel_view_batch(in, confirm, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == 0);
}

static void test_card_hint_dropped_for_every_opponent_location(void) {
    uint8_t view[256]; uint32_t vlen = 0; uint8_t refused_type = 0;
    uint8_t body[19] = {0};
    body[0] = 1;
    body[1] = 0x04;
    body[10] = 7;
    const uint64_t value = 89631139ull;
    memcpy(body + 11, &value, sizeof value);
    const uint32_t len = put_frame(in, 160, body, sizeof body);
    assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == 0);
    assert(ocg_duel_view_batch(in, len, 1, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == len);
}

static void test_prompt_reaches_only_the_asked_seat(void) {
    uint8_t view[256]; uint32_t vlen = 0; uint8_t refused_type = 0;
    /* A real MSG_SELECT_CARD body: player, cancelable, u32 min, u32 max,
     * u32 count, then count x (u32 code, loc_info). The prompt types now have
     * exact shapes, so a made-up body is refused before it reaches a seat. */
    uint8_t body[28] = {0};
    body[0] = 1;          /* addressed to seat 1 */
    body[1] = 1;          /* cancelable */
    body[6] = 1;          /* max = 1 */
    body[10] = 1;         /* count = 1 */
    const uint32_t len = put_frame(in, 15 /* MSG_SELECT_CARD */, body, sizeof body);
    /* Addressed to seat 1. */
    assert(ocg_duel_view_batch(in, len, 1, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == len && view[4] == 15);
    assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == 0);
    /* Addressed to seat 0. */
    const uint8_t body0[28] = {0}; /* player + six u32 counts + three flags */
    const uint32_t len0 = put_frame(in, 11 /* MSG_SELECT_IDLECMD */, body0, sizeof body0);
    assert(ocg_duel_view_batch(in, len0, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == len0);
    assert(ocg_duel_view_batch(in, len0, 1, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == 0);
    /* SELECT_PLACE is a prompt too: only its addressed seat receives it. */
    const uint8_t place_body[6] = {1, 1, 0x34, 0x12, 0x00, 0x00}; /* player, count=1, u32 flag */
    const uint32_t place_len = put_frame(in, 18, place_body, sizeof place_body);
    assert(ocg_duel_view_batch(in, place_len, 1, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == place_len);
    assert(ocg_duel_view_batch(in, place_len, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == 0);
    /* A prompt with an impossible player byte is malformed. */
    const uint8_t bad[6] = {0x02, 0x00, 0x00, 0x00, 0x00, 0x00};
    const uint32_t blen = put_frame(in, 15, bad, 6);
    vlen = 999;
    assert(ocg_duel_view_batch(in, blen, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);
    assert(vlen == 0);
}

static uint32_t put_set_at(uint8_t *out, uint32_t code, uint8_t controler,
                           uint8_t location, uint32_t sequence, uint32_t position);

static uint32_t put_set(uint8_t *out, uint32_t code, uint8_t controler, uint8_t location, uint32_t sequence) {
    return put_set_at(out, code, controler, location, sequence, 0x02u);
}

/* The same frame with the position chosen by the caller. A set spell or trap is
 * written with POS_FACEDOWN (0x0A), which is POS_FACEDOWN_ATTACK |
 * POS_FACEDOWN_DEFENSE: face-down, with no battle position decided yet. */
static uint32_t put_set_at(uint8_t *out, uint32_t code, uint8_t controler,
                           uint8_t location, uint32_t sequence, uint32_t position) {
    uint8_t body[14];
    memset(body, 0, sizeof body);
    memcpy(body, &code, 4);
    body[4] = controler;
    body[5] = location;
    memcpy(body + 6, &sequence, 4);
    wr(body + 10, position);
    return put_frame(out, 54, body, 14);
}

static uint32_t put_pos_change(uint8_t *out, uint32_t code, uint8_t controler,
                               uint8_t prev_pos, uint8_t cur_pos) {
    uint8_t body[9];
    memset(body, 0, sizeof body);
    memcpy(body, &code, 4);
    body[4] = controler;
    body[5] = 0x08; /* szone */
    body[6] = 0;
    body[7] = prev_pos;
    body[8] = cur_pos;
    return put_frame(out, 53, body, 9);
}

static void test_addressed_prompts_have_exact_shapes(void) {
    uint8_t view[256]; uint32_t vlen = 0; uint8_t refused_type = 0;

    /* MSG_SELECT_YESNO: player, u64 desc. One byte short is malformed. */
    uint8_t yesno[9] = {0};
    assert(ocg_duel_view_batch(in, put_frame(in, 13, yesno, sizeof yesno), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == 4u + 1u + sizeof yesno);
    vlen = 99;
    assert(ocg_duel_view_batch(in, put_frame(in, 13, yesno, 8), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);
    assert(vlen == 0);

    /* MSG_SELECT_OPTION: player, u8 count, count x u64. A count that does not
     * match the bytes behind it is malformed, not a smaller prompt. */
    uint8_t option[18] = {0};
    option[1] = 2;
    assert(ocg_duel_view_batch(in, put_frame(in, 14, option, sizeof option), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    vlen = 99;
    assert(ocg_duel_view_batch(in, put_frame(in, 14, option, 10), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);
    assert(vlen == 0);

    /* MSG_SELECT_POSITION: player, u32 code, u8 positions - exactly 7. */
    uint8_t position[6] = {0};
    assert(ocg_duel_view_batch(in, put_frame(in, 19, position, sizeof position), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    vlen = 99;
    assert(ocg_duel_view_batch(in, put_frame(in, 19, position, 5), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);

    /* MSG_SELECT_BATTLECMD: a chain count the frame cannot hold is malformed. */
    uint8_t battle[13] = {0};
    battle[0] = 0;
    battle[4] = 1;   /* one chain claimed, 19 bytes each, none present */
    vlen = 99;
    assert(ocg_duel_view_batch(in, put_frame(in, 10, battle, sizeof battle), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);
    assert(vlen == 0);
    /* An empty battle command is legal: player, 0 chains, 0 attacks, m2, ep. */
    uint8_t empty[11] = {0};
    assert(ocg_duel_view_batch(in, put_frame(in, 10, empty, sizeof empty), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == 4u + 1u + sizeof empty);

    /* MSG_CONFIRM_CARDS: player, u32 count, count x 10 bytes. */
    uint8_t confirm[15] = {0};
    confirm[0] = 1;   /* addressed to seat 1 */
    confirm[1] = 1;   /* one card */
    assert(ocg_duel_view_batch(in, put_frame(in, 31, confirm, sizeof confirm), 1,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    vlen = 99;
    assert(ocg_duel_view_batch(in, put_frame(in, 31, confirm, 14), 1,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);
    assert(vlen == 0);
}

static void test_remaining_addressed_prompts_have_exact_shapes(void) {
    uint8_t view[512]; uint32_t vlen = 0; uint8_t refused_type = 0;
    uint8_t body[256];

    /* SELECT_IDLECMD: player, six count-prefixed lists, three boolean flags. */
    memset(body, 0, 28);
    assert(ocg_duel_view_batch(in, put_frame(in, 11, body, 28), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    body[1] = 1; /* claim one summonable entry but provide none */
    assert(ocg_duel_view_batch(in, put_frame(in, 11, body, 28), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);
    memset(body, 0, 28); body[27] = 2; /* invalid trailing flag */
    assert(ocg_duel_view_batch(in, put_frame(in, 11, body, 28), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);

    /* SELECT_PLACE and SELECT_DISFIELD share the fixed 7-byte frame. */
    memset(body, 0, 6);
    assert(ocg_duel_view_batch(in, put_frame(in, 18, body, 6), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(ocg_duel_view_batch(in, put_frame(in, 24, body, 6), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(ocg_duel_view_batch(in, put_frame(in, 18, body, 5), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);

    /* SORT_CHAIN / SORT_CARD: u32 count and 13 bytes per entry. */
    memset(body, 0, 5);
    assert(ocg_duel_view_batch(in, put_frame(in, 21, body, 5), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(ocg_duel_view_batch(in, put_frame(in, 25, body, 5), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    body[1] = 1;
    assert(ocg_duel_view_batch(in, put_frame(in, 21, body, 5), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);

    /* SELECT_COUNTER: count at payload+5; 9 bytes per candidate. */
    memset(body, 0, 9);
    assert(ocg_duel_view_batch(in, put_frame(in, 22, body, 9), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    body[5] = 1;
    assert(ocg_duel_view_batch(in, put_frame(in, 22, body, 9), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);

    /* SELECT_SUM: player/mode + three u32 params + two u32 counts = 22 bytes;
       both mandatory and optional lists have 18-byte entries. */
    memset(body, 0, 22);
    assert(ocg_duel_view_batch(in, put_frame(in, 23, body, 22), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    body[14] = 1; /* mandatory count, but no mandatory entry */
    assert(ocg_duel_view_batch(in, put_frame(in, 23, body, 22), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);
    memset(body, 0, 22); body[18] = 1; /* optional count, no optional entry */
    assert(ocg_duel_view_batch(in, put_frame(in, 23, body, 22), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);

    /* SELECT_UNSELECT_CARD: two count-prefixed lists of 14-byte entries. */
    memset(body, 0, 19);
    assert(ocg_duel_view_batch(in, put_frame(in, 26, body, 19), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    body[11] = 1;
    assert(ocg_duel_view_batch(in, put_frame(in, 26, body, 19), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);
    memset(body, 0, 19); body[15] = 1;
    assert(ocg_duel_view_batch(in, put_frame(in, 26, body, 19), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);

    /* ANNOUNCE_RACE/ATTRIB have fixed layouts; CARD/NUMBER are count-sized. */
    memset(body, 0, 10);
    assert(ocg_duel_view_batch(in, put_frame(in, 140, body, 10), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(ocg_duel_view_batch(in, put_frame(in, 140, body, 9), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);
    assert(ocg_duel_view_batch(in, put_frame(in, 141, body, 6), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(ocg_duel_view_batch(in, put_frame(in, 141, body, 5), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);
    memset(body, 0, 2);
    assert(ocg_duel_view_batch(in, put_frame(in, 142, body, 2), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(ocg_duel_view_batch(in, put_frame(in, 143, body, 2), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    body[1] = 1;
    assert(ocg_duel_view_batch(in, put_frame(in, 142, body, 2), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);
    assert(ocg_duel_view_batch(in, put_frame(in, 143, body, 2), 0,
                               view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);
}

static void test_set_and_position_redaction(void) {
    uint8_t view[256]; uint32_t vlen = 0; uint8_t refused_type = 0;
    /* Seat 1 sets a card: seat 1 keeps the code, seat 0 sees a set card. */
    const uint32_t len = put_set(in, 12345678u, 1, 0x08, 2);
    assert(ocg_duel_view_batch(in, len, 1, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(rd(view + 5) == 12345678u);
    assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(vlen == len);
    assert(rd(view + 5) == 0u);
    /* Location and sequence still reach the other seat. */
    assert(view[5 + 5] == 0x08);

    /* A set spell or trap is written with POS_FACEDOWN (0x0A), not 0x08: the
     * card is face-down and its battle position is not decided. This is the
     * frame that stopped seed 11, and the rule it teaches is that the position
     * check is one rule for the field, not a list of the two values one writer
     * happened to produce. */
    const uint32_t facedown = put_set_at(in, 11223344u, 1, 0x08, 0, 0x0Au);
    assert(ocg_duel_view_batch(in, facedown, 1, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(rd(view + 5) == 11223344u);
    assert(ocg_duel_view_batch(in, facedown, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(rd(view + 5) == 0u);

    /* A position that is not a position at all is still refused. */
    const uint32_t nonsense = put_set_at(in, 11223344u, 1, 0x08, 0, 0x0Fu);
    assert(ocg_duel_view_batch(in, nonsense, 1, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);

    /* A face-down position change keeps its code private. */
    const uint32_t flip = put_pos_change(in, 87654321u, 1, 0x08, 0x08);
    assert(ocg_duel_view_batch(in, flip, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(rd(view + 5) == 0u);
    /* A face-up reveal (POS_FACEUP, 0x05) is accepted and its code stays public;
     * the core writes the combined face-up value, not just the single bits. */
    const uint32_t faceup = put_pos_change(in, 87654321u, 1, 0x08, 0x05);
    assert(ocg_duel_view_batch(in, faceup, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(rd(view + 5) == 87654321u);

    /* A byte with a bit above the four defined position bits is still refused. */
    const uint32_t unnamed = put_pos_change(in, 87654321u, 1, 0x08, 0x16);
    assert(ocg_duel_view_batch(in, unnamed, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_MALFORMED);

    /* A reveal (face-down to face-up) is public for both seats. */
    const uint32_t reveal = put_pos_change(in, 87654321u, 1, 0x08, 0x04);
    assert(ocg_duel_view_batch(in, reveal, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
    assert(rd(view + 5) == 87654321u);
}

/* Widening the position rule must not widen disclosure. For every position the
 * validator accepts, an opponent's copy of MSG_SET has the code zeroed and the
 * owner's copy keeps it. This is a property over the accepted set rather than a
 * case for the one value that was added, so a later widening cannot reopen the
 * leak without failing here. */
static void test_set_redacts_the_code_at_every_accepted_position(void) {
    static const uint8_t accepted[] = {0x02u, 0x08u, 0x0Au};
    const uint32_t code = 76543210u;
    for (unsigned i = 0; i < sizeof accepted / sizeof accepted[0]; ++i) {
        uint8_t view[256];
        uint32_t vlen = 0;
        uint8_t refused_type = 0;
        const uint32_t len = put_set_at(in, code, 1, 0x08, 0, accepted[i]);
        assert(ocg_duel_view_batch(in, len, 1, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
        assert(rd(view + 5) == code);
        assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
        if (rd(view + 5) != 0u) {
            fprintf(stderr, "MSG_SET leaked the code at position 0x%02X\n", accepted[i]);
            assert(0);
        }
    }
}

/* The seat rule for a position change, over every position the validator now
 * accepts. A change that starts and ends face-down hides the code; anything else
 * is a reveal and the code is public. Widening the accepted set must not widen
 * what a seat can see, and this fails loudly if it ever does. */
static void test_position_change_disclosure_over_the_accepted_set(void) {
    static const uint8_t prevs[] = {0x02u, 0x08u, 0x0Au};
    const uint32_t code = 24681357u;
    for (unsigned i = 0; i < sizeof prevs / sizeof prevs[0]; ++i) {
        for (unsigned cur = 0x01u; cur <= 0x0Fu; ++cur) {
            uint8_t view[256];
            uint32_t vlen = 0;
            uint8_t refused_type = 0;
            const uint32_t len = put_pos_change(in, code, 1, prevs[i], (uint8_t)cur);
            assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused_type) == OCG_AUDIENCE_OK);
            const int stays_facedown = (prevs[i] & 0x0Au) != 0u && ((uint8_t)cur & 0x0Au) != 0u;
            const uint32_t seen = rd(view + 5);
            if (stays_facedown && seen != 0u) {
                fprintf(stderr, "POS_CHANGE leaked the code: prev=0x%02X cur=0x%02X\n", prevs[i], cur);
                assert(0);
            }
            if (!stays_facedown && seen != code) {
                fprintf(stderr, "POS_CHANGE hid a public reveal: prev=0x%02X cur=0x%02X\n", prevs[i], cur);
                assert(0);
            }
        }
    }
}

static void test_public_shapes_and_hand_shuffle_redaction(void) {
    uint8_t view[512]; uint32_t vlen = 0; uint8_t refused = 0;
    uint8_t body[64] = {0};

    /* Fixed writer layouts: RETRY, WIN, SHUFFLE_DECK, NEW_TURN, NEW_PHASE,
       SUMMONING/SPSUMMONING, SUMMONED, CHAINING and chain indices. */
    assert(ocg_duel_view_batch(in, put_frame(in, 1, body, 0), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    body[0] = 2;
    assert(ocg_duel_view_batch(in, put_frame(in, 5, body, 2), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    body[0] = 0;
    assert(ocg_duel_view_batch(in, put_frame(in, 32, body, 1), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(ocg_duel_view_batch(in, put_frame(in, 40, body, 1), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    body[0] = 0x01; body[1] = 0x00;
    assert(ocg_duel_view_batch(in, put_frame(in, 41, body, 2), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    memset(body, 0, sizeof body); body[5] = 0x04;
    assert(ocg_duel_view_batch(in, put_frame(in, 60, body, 14), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(ocg_duel_view_batch(in, put_frame(in, 62, body, 14), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(ocg_duel_view_batch(in, put_frame(in, 61, body, 0), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(ocg_duel_view_batch(in, put_frame(in, 63, body, 0), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    body[28] = 1; /* chain count at payload offset 29 is tested separately below */
    memset(body, 0, sizeof body); body[5] = 0x04; body[14] = 1; body[15] = 0x04; body[28] = 1;
    assert(ocg_duel_view_batch(in, put_frame(in, 70, body, 32), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    body[0] = 1;
    assert(ocg_duel_view_batch(in, put_frame(in, 71, body, 1), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(ocg_duel_view_batch(in, put_frame(in, 72, body, 1), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(ocg_duel_view_batch(in, put_frame(in, 73, body, 1), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(ocg_duel_view_batch(in, put_frame(in, 74, body, 0), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    body[0] = 0; wr(body + 1, 800);
    assert(ocg_duel_view_batch(in, put_frame(in, 91, body, 5), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    memset(body, 0, sizeof body); body[1] = 0x04; body[11] = 0x04;
    assert(ocg_duel_view_batch(in, put_frame(in, 110, body, 20), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    memset(body, 0, sizeof body); body[1] = 0x04; body[20] = 0x04;
    assert(ocg_duel_view_batch(in, put_frame(in, 111, body, 38), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(ocg_duel_view_batch(in, put_frame(in, 113, body, 0), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(ocg_duel_view_batch(in, put_frame(in, 114, body, 0), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);

    /* MSG_SHUFFLE_HAND: player=1, count=2, then two card codes. */
    uint8_t hand[13] = {1, 2, 0, 0, 0};
    wr(hand + 5, 89631139u); wr(hand + 9, 46986414u);
    const uint32_t hlen = put_frame(in, 33, hand, sizeof hand);
    assert(ocg_duel_view_batch(in, hlen, 1, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(rd(view + 10) == 89631139u && rd(view + 14) == 46986414u);
    assert(ocg_duel_view_batch(in, hlen, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(rd(view + 10) == 0u && rd(view + 14) == 0u);

    /* Count mismatch and invalid owner fail closed. */
    hand[1] = 3;
    assert(ocg_duel_view_batch(in, put_frame(in, 33, hand, sizeof hand), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
    hand[1] = 2; hand[0] = 2;
    assert(ocg_duel_view_batch(in, put_frame(in, 33, hand, sizeof hand), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);

    /* Variable target list: count one, one 10-byte loc_info. */
    memset(body, 0, sizeof body); body[0] = 1; body[5] = 0x04;
    assert(ocg_duel_view_batch(in, put_frame(in, 83, body, 14), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    body[0] = 2;
    assert(ocg_duel_view_batch(in, put_frame(in, 83, body, 14), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
}

static void test_malformed_public_frames_are_refused(void) {
    uint8_t view[256]; uint32_t vlen = 123; uint8_t refused = 0;
    uint8_t bad[40] = {0};
    /* Public fixed frames with extra/truncated bytes must not pass. */
    assert(ocg_duel_view_batch(in, put_frame(in, 1, bad, 1), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
    assert(vlen == 0);
    assert(ocg_duel_view_batch(in, put_frame(in, 40, bad, 2), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
    assert(vlen == 0);
    bad[0] = 2;
    assert(ocg_duel_view_batch(in, put_frame(in, 91, bad, 4), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
    assert(vlen == 0);
}

static void test_location_messages_reject_invalid_fields(void) {
    uint8_t view[256]; uint32_t vlen = 0; uint8_t refused = 0;
    uint8_t body[19] = {0};

    /* POS_CHANGE: controller, MZONE/SZONE, 8-bit sequence and legal positions. */
    body[4] = 1; body[5] = 0x04; body[6] = 6; body[7] = 0x08; body[8] = 0x04;
    assert(ocg_duel_view_batch(in, put_frame(in, 53, body, 9), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    body[4] = 2;
    assert(ocg_duel_view_batch(in, put_frame(in, 53, body, 9), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
    body[4] = 1; body[5] = 0x02;
    assert(ocg_duel_view_batch(in, put_frame(in, 53, body, 9), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
    /* A position is a combination of the four bits the core defines, so 0x03 and
     * 0x0C are positions; a byte with a bit above 0x08, or 0x00, is not. */
    body[5] = 0x04; body[7] = 0x03;
    assert(ocg_duel_view_batch(in, put_frame(in, 53, body, 9), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    body[7] = 0x13;
    assert(ocg_duel_view_batch(in, put_frame(in, 53, body, 9), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
    body[7] = 0x00;
    assert(ocg_duel_view_batch(in, put_frame(in, 53, body, 9), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
    body[7] = 0x08;

    /* SET: must identify a field zone, a valid sequence and a facedown position. */
    memset(body, 0, sizeof body); body[4] = 1; body[5] = 0x08;
    wr(body + 10, 0x08u);
    assert(ocg_duel_view_batch(in, put_frame(in, 54, body, 14), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    body[5] = 0x01;
    assert(ocg_duel_view_batch(in, put_frame(in, 54, body, 14), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
    body[5] = 0x08; wr(body + 10, 0x01u);
    assert(ocg_duel_view_batch(in, put_frame(in, 54, body, 14), 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);

    /* CARD_HINT: loc_info controller/location/position are validated before drop/keep. */
    memset(body, 0, sizeof body); body[0] = 1; body[1] = 0x02; body[10] = 7;
    assert(ocg_duel_view_batch(in, put_frame(in, 160, body, 19), 1, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    body[0] = 2;
    assert(ocg_duel_view_batch(in, put_frame(in, 160, body, 19), 1, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
    body[0] = 1; body[1] = 0x03;
    assert(ocg_duel_view_batch(in, put_frame(in, 160, body, 19), 1, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
}

static void test_battle_idle_and_chain_prompts_hide_deck_and_opponent_identity(void) {
    uint8_t view[512]; uint32_t vlen = 0; uint8_t refused = 0;
    uint8_t body[128];

    /* SELECT_BATTLECMD (10): chain candidate from own Deck and an opponent
     * attack candidate. Neither identity nor sequence/description escapes. */
    memset(body, 0, sizeof body);
    body[0] = 0u;
    const uint32_t one = 1u;
    memcpy(body + 1u, &one, 4u); /* one chain candidate */
    wr(body + 5u, 111u); body[9u] = 0u; body[10u] = 0x01u;
    const uint32_t seq = 4u, desc = 0xAABBCCDDu;
    memcpy(body + 11u, &seq, 4u); memcpy(body + 15u, &desc, 4u);
    memcpy(body + 19u, &desc, 4u); body[23u] = 1u;
    memcpy(body + 24u, &one, 4u); /* one attack candidate */
    wr(body + 28u, 222u); body[32u] = 1u; body[33u] = 0x04u; body[34u] = 5u;
    body[36u] = 1u; body[37u] = 1u;
    const uint32_t battle_len = put_frame(in, 10u, body, 38u);
    assert(ocg_duel_view_batch(in, battle_len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(rd(view + 10u) == 0u && rd(view + 16u) == 0u && rd(view + 20u) == 0u);
    assert(rd(view + 33u) == 0u && view[39u] == 0u);

    /* SELECT_IDLECMD (11): group 0 has own Deck card (hidden), group 1 own
     * hand card (identity retained), and group 5 opponent activation (hidden). */
    memset(body, 0, sizeof body);
    body[0] = 0u;
    memcpy(body + 1u, &one, 4u); /* group 0 */
    wr(body + 5u, 333u); body[9u] = 0u; body[10u] = 0x01u;
    memcpy(body + 11u, &seq, 4u);
    memcpy(body + 15u, &one, 4u); /* group 1 */
    wr(body + 19u, 444u); body[23u] = 0u; body[24u] = 0x02u;
    memcpy(body + 25u, &seq, 4u);
    /* groups 2..4 are empty; group 5 count is after their four-byte counts */
    const uint32_t group5_count_offset = 41u;
    memcpy(body + group5_count_offset, &one, 4u);
    wr(body + 45u, 555u); body[49u] = 1u; body[50u] = 0x04u;
    memcpy(body + 51u, &seq, 4u);
    const uint64_t desc64 = UINT64_C(0x1122334455667788);
    memcpy(body + 55u, &desc64, 8u); body[63u] = 1u;
    /* three trailing boolean flags at body offsets 64..66 */
    const uint32_t idle_len = put_frame(in, 11u, body, 67u);
    assert(ocg_duel_view_batch(in, idle_len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(rd(view + 10u) == 0u && rd(view + 16u) == 0u);
    assert(rd(view + 24u) == 444u && rd(view + 30u) == 0u);
    assert(rd(view + 50u) == 0u && rd(view + 56u) == 0u && rd(view + 60u) == 0u && view[68u] == 0u);

    /* SELECT_CHAIN (16): own Deck, opponent-facedown, and own face-up
     * candidates. Only the face-up own candidate keeps its code; exact
     * sequence is zeroed for every entry. */
    memset(body, 0, sizeof body);
    body[0] = 0u;
    const uint32_t three = 3u;
    memcpy(body + 11u, &three, 4u);
    uint8_t *entry = body + 15u;
    wr(entry, 666u); entry[4] = 0u; entry[5] = 0x01u;
    memcpy(entry + 6u, &seq, 4u); memcpy(entry + 14u, &desc, 4u);
    entry += 23u;
    wr(entry, 777u); entry[4] = 1u; entry[5] = 0x04u;
    const uint32_t facedown = 0x02u;
    memcpy(entry + 6u, &seq, 4u); memcpy(entry + 10u, &facedown, 4u);
    memcpy(entry + 14u, &desc, 4u); entry[22u] = 1u;
    entry += 23u;
    wr(entry, 888u); entry[4] = 0u; entry[5] = 0x04u;
    const uint32_t faceup = 0x01u;
    memcpy(entry + 6u, &seq, 4u); memcpy(entry + 10u, &faceup, 4u);
    memcpy(entry + 14u, &desc, 4u); entry[22u] = 1u;
    const uint32_t chain_len = put_frame(in, 16u, body, 84u);
    assert(ocg_duel_view_batch(in, chain_len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(rd(view + 20u) == 0u && rd(view + 26u) == 0u && rd(view + 30u) == 0u);
    assert(rd(view + 43u) == 0u && rd(view + 49u) == 0u && rd(view + 53u) == 0u);
    assert(rd(view + 66u) == 888u && rd(view + 72u) == 0u);
}

static void test_effect_and_position_prompts_do_not_leak_hidden_codes(void) {
    uint8_t view[256]; uint32_t vlen = 0; uint8_t refused = 0;
    uint8_t effect_body[23] = {0};
    effect_body[0] = 0u; /* prompt owner */
    wr(effect_body + 1u, 777u);
    effect_body[5u] = 1u;       /* opponent controller */
    effect_body[6u] = 0x04u;    /* MZONE */
    const uint32_t sequence = 0u, facedown = 0x08u;
    memcpy(effect_body + 7u, &sequence, 4u);
    memcpy(effect_body + 11u, &facedown, 4u);
    const uint32_t effect_len = put_frame(in, 12u, effect_body, sizeof effect_body);
    assert(ocg_duel_view_batch(in, effect_len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(vlen == effect_len && rd(view + 6u) == 0u);

    const uint32_t faceup = 0x01u;
    memcpy(effect_body + 11u, &faceup, 4u);
    const uint32_t faceup_effect_len = put_frame(in, 12u, effect_body, sizeof effect_body);
    assert(ocg_duel_view_batch(in, faceup_effect_len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(rd(view + 6u) == 777u);

    /* SELECT_POSITION carries no loc_info, so even its addressed seat cannot
     * establish ownership/visibility from the frame. Hide the code for both
     * seats instead of guessing from a player byte. */
    uint8_t position_body[6] = {0};
    wr(position_body + 1u, 888u);
    position_body[5u] = 0x05u;
    const uint32_t position_len = put_frame(in, 19u, position_body, sizeof position_body);
    assert(ocg_duel_view_batch(in, position_len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(vlen == position_len && rd(view + 6u) == 0u);
    /* Addressed prompts are not copied to the other seat at all. */
    assert(ocg_duel_view_batch(in, position_len, 1, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(vlen == 0u);
    /* The same identity is also hidden when the prompt is addressed to seat 1. */
    position_body[0] = 1u;
    const uint32_t position_seat1_len = put_frame(in, 19u, position_body, sizeof position_body);
    assert(ocg_duel_view_batch(in, position_seat1_len, 1, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(vlen == position_seat1_len && rd(view + 6u) == 0u);
}

/* SELECT_EFFECTYN: player, u32 code, controller, location, u32 sequence,
 * u32 position, u64 description. The payload is 24 bytes counting the type
 * byte, so the record is 28 and the hidden description is the last 8 bytes at
 * frame offset 20. Only a view buffer of exactly the record size can prove the
 * redaction stays inside the frame: the roomier buffers used elsewhere in this
 * file swallow a one-byte overrun, which is how it survived review. */
static void test_effectyn_redaction_stays_inside_an_exact_sized_view(void) {
    uint8_t in[28]; uint32_t vlen = 0; uint8_t refused = 0;
    /* A canary directly behind the record catches the stray byte in an
     * ordinary -O2 build; the sanitizer catches it too, but the canary means
     * this guard does not depend on one. */
    struct { uint8_t record[28]; uint8_t canary; } out;
    memset(&out, 0, sizeof out);
    out.canary = 0xA5u;
    memset(in, 0, sizeof in);
    wr(in, 24u);        /* payload length, includes the type byte */
    in[4] = 12u;        /* MSG_SELECT_EFFECTYN */
    in[5] = 0u;         /* prompt owner */
    wr(in + 6u, 777u);  /* effect code */
    in[10u] = 1u;       /* opponent controller: the identity is hidden */
    in[11u] = 0x04u;    /* MZONE */
    const uint32_t sequence = 0u, facedown = 0x08u;
    const uint32_t description_lo = 0xDEADBEEFu, description_hi = 0xFEEDFACEu;
    memcpy(in + 12u, &sequence, 4u);
    memcpy(in + 16u, &facedown, 4u);
    memcpy(in + 20u, &description_lo, 4u);
    memcpy(in + 24u, &description_hi, 4u);

    assert(ocg_duel_view_batch(in, sizeof in, 0, out.record, sizeof out.record, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(vlen == sizeof out.record);
    assert(rd(out.record + 6u) == 0u);   /* hidden effect code */
    assert(rd(out.record + 20u) == 0u);  /* description, first four bytes */
    assert(rd(out.record + 24u) == 0u);  /* description, last four bytes of the record */
    assert(out.canary == 0xA5u);         /* nothing written past the record */
}

static void test_sum_and_counter_prompts_redact_hidden_opponent_candidates(void) {
    uint8_t view[512]; uint32_t vlen = 0; uint8_t refused = 0;
    uint8_t body[128];

    /* SELECT_COUNTER (22): this writer can include cards from both players.
     * It has no position field, so opponent-controlled identities are hidden. */
    memset(body, 0, sizeof body);
    body[0] = 0; /* prompt owner */
    const uint32_t counter_count = 2u;
    const uint16_t required = 3u;
    memcpy(body + 3, &required, 2u);
    memcpy(body + 5, &counter_count, 4u);
    wr(body + 9, 111u); body[13] = 1u; body[14] = 0x04u; body[16] = 2u;
    wr(body + 18, 222u); body[22] = 0u; body[23] = 0x04u; body[25] = 1u;
    const uint32_t counter_len = put_frame(in, 22u, body, 27u);
    assert(ocg_duel_view_batch(in, counter_len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(rd(view + 14u) == 0u);
    assert(view[21u] == 0u && view[22u] == 0u); /* hidden counter amount */
    assert(rd(view + 23u) == 222u);
    assert(view[30u] == 1u);

    /* SELECT_SUM (23): both mandatory and optional lists contain code,
     * loc_info and sum_param. Hide both identity and sum parameter for hidden
     * opponent cards, including in the mandatory prefix. */
    memset(body, 0, sizeof body);
    body[0] = 0u; /* prompt owner */
    body[1] = 0u; /* mode */
    const uint32_t minimum = 1u, maximum = 3u, mandatory_count = 1u, optional_count = 3u;
    memcpy(body + 6, &minimum, 4u);
    memcpy(body + 10, &maximum, 4u);
    memcpy(body + 14, &mandatory_count, 4u);
    /* Mandatory candidate: opponent-facedown. */
    wr(body + 18, 333u); body[22] = 1u; body[23] = 0x04u;
    const uint32_t facedown = 0x08u, sum_value = 0x1234u;
    memcpy(body + 28, &facedown, 4u);
    memcpy(body + 32, &sum_value, 4u);
    memcpy(body + 36, &optional_count, 4u);
    /* Optional candidate 1: opponent-facedown. */
    wr(body + 40, 444u); body[44] = 1u; body[45] = 0x04u;
    memcpy(body + 50, &facedown, 4u); memcpy(body + 54, &sum_value, 4u);
    /* Optional candidate 2: opponent face-up, so it stays visible. */
    wr(body + 58, 555u); body[62] = 1u; body[63] = 0x04u;
    const uint32_t faceup = 0x01u;
    memcpy(body + 68, &faceup, 4u); memcpy(body + 72, &sum_value, 4u);
    /* Optional candidate 3: own Deck card. Deck identity stays hidden even
     * from its owner, unlike the explicit SELECT_CARD search exception. */
    wr(body + 76u, 666u); body[80u] = 0u; body[81u] = 0x01u;
    memcpy(body + 86u, &faceup, 4u); memcpy(body + 90u, &sum_value, 4u);
    const uint32_t sum_len = put_frame(in, 23u, body, 94u);
    assert(ocg_duel_view_batch(in, sum_len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    /* Mandatory first entry starts at full-frame offset 27. */
    assert(rd(view + 23u) == 0u && rd(view + 37u) == 0u);
    /* Optional first is at 45; second face-up entry is at 63. */
    assert(rd(view + 45u) == 0u && rd(view + 59u) == 0u);
    assert(rd(view + 63u) == 555u && rd(view + 77u) == sum_value);
    /* Own Deck entry starts at frame offset 81; the addressed seat sees its own
     * Deck card identity and its sum parameter (owner decision, 2026-12-30). */
    assert(rd(view + 81u) == 666u && rd(view + 95u) == sum_value);
}

static void test_swap_redacts_each_hidden_identity_independently(void) {
    uint8_t view[256]; uint32_t vlen = 0; uint8_t refused = 0;
    uint8_t body[28] = {0};
    uint32_t sequence0 = 0u, sequence1 = 1u, facedown = 0x02u, faceup = 0x01u;
    wr(body, 13500473u);       /* card 1 code */
    body[4] = 1u; body[5] = 0x04u; memcpy(body + 6, &sequence0, 4);
    memcpy(body + 10, &facedown, 4);
    wr(body + 14, 46986414u);  /* card 2 code */
    body[18] = 0u; body[19] = 0x08u; memcpy(body + 20, &sequence1, 4);
    memcpy(body + 24, &faceup, 4);
    const uint32_t len = put_frame(in, 55u, body, sizeof body);

    /* Seat 0 does not know the opponent's facedown code, but does see the
     * other card because it is face-up. */
    assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(vlen == len && rd(view + 5u) == 0u);
    assert(rd(view + 19u) == 46986414u);
    /* Seat 1 is the original controller of card 1; its identity remains known. */
    assert(ocg_duel_view_batch(in, len, 1, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(vlen == len && rd(view + 5u) == 13500473u);
    assert(rd(view + 19u) == 46986414u);

    /* A facedown card controlled by seat 0 is visible only to seat 0. */
    body[18] = 0u; memcpy(body + 24, &facedown, 4);
    const uint32_t hidden_own_len = put_frame(in, 55u, body, sizeof body);
    assert(ocg_duel_view_batch(in, hidden_own_len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(rd(view + 19u) == 46986414u);
    assert(ocg_duel_view_batch(in, hidden_own_len, 1, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(rd(view + 19u) == 0u);

    /* SORT_CARD (25) has no position field, so opponent-controlled
     * candidates are conservatively redacted. Its frame is 32 payload bytes
     * (6 + 2 x 13), so the body is 31: the swap body above is 28 and cannot
     * hold it. Passing a 31-byte length for a 28-byte array read three bytes
     * past the array, which only a sanitizer could see. */
    uint8_t sort_body[31] = {0};
    sort_body[0] = 0u;
    const uint32_t sort_candidates = 2u;
    memcpy(sort_body + 1u, &sort_candidates, 4u);
    /* Own Main Deck card: its identity/order is hidden even from its owner. */
    wr(sort_body + 5u, 666u); sort_body[9] = 0u;
    const uint32_t deck_location = 0x01u;
    memcpy(sort_body + 10u, &deck_location, 4u);
    /* Opponent MZONE card: no position is present in SORT_CARD, so hide it. */
    wr(sort_body + 18u, 777u); sort_body[22] = 1u;
    const uint32_t mzone_location = 0x04u;
    memcpy(sort_body + 23u, &mzone_location, 4u);
    const uint32_t sort_len = put_frame(in, 25u, sort_body, sizeof sort_body);
    assert(ocg_duel_view_batch(in, sort_len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(rd(view + 10u) == 0u);
    assert(rd(view + 23u) == 0u);

    /* Invalid controller/location/position data fails closed. */
    body[4] = 2u;
    const uint32_t malformed = put_frame(in, 55u, body, sizeof body);
    assert(ocg_duel_view_batch(in, malformed, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
    assert(vlen == 0u && refused == 55u);
}

static void test_lp_and_flip_messages_are_exact_public_frames(void) {
    uint8_t view[128]; uint32_t vlen = 0; uint8_t refused = 0;
    uint8_t body[14] = {0};
    const uint32_t sequence0 = 0u;
    const uint32_t amount = 250u;
    body[0] = 1u; memcpy(body + 1, &amount, 4);

    const uint8_t lp_types[] = {92u, 94u, 100u};
    for (unsigned i = 0; i < sizeof lp_types; ++i) {
        const uint32_t len = put_frame(in, lp_types[i], body, 5u);
        assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
        assert(vlen == len && memcmp(view, in, len) == 0);
    }
    /* LPUPDATE permits zero LP; this is a resulting public state, not a delta. */
    body[0] = 1u; memset(body + 1, 0, 4);
    uint32_t len = put_frame(in, 94u, body, 5u);
    assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    body[0] = 2u;
    len = put_frame(in, 92u, body, 5u);
    assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
    assert(vlen == 0u && refused == 92u);

    const uint32_t faceup_attack = 0x01u;
    memset(body, 0, sizeof body);
    wr(body, 89631139u);
    body[4] = 1u; body[5] = 0x04u;
    memcpy(body + 6, &sequence0, 4);
    memcpy(body + 10, &faceup_attack, 4);
    len = put_frame(in, 64u, body, 14u);
    assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(vlen == len && rd(view + 5u) == 89631139u);
    const uint32_t facedown_attack = 0x02u;
    memcpy(body + 10, &facedown_attack, 4);
    len = put_frame(in, 64u, body, 14u);
    assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
    memcpy(body + 10, &faceup_attack, 4);
    const uint32_t bad_sequence = 7u;
    memcpy(body + 6, &bad_sequence, 4);
    len = put_frame(in, 64u, body, 14u);
    assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
    const uint32_t flip_done = put_frame(in, 65u, NULL, 0u);
    assert(ocg_duel_view_batch(in, flip_done, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);

    const uint32_t attack_disabled = put_frame(in, 112u, NULL, 0u);
    assert(ocg_duel_view_batch(in, attack_disabled, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    len = put_frame(in, 112u, body, 1u);
    assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
}

static void test_hidden_opponent_candidates_are_redacted_in_prompts(void) {
    uint8_t view[512]; uint32_t vlen = 0; uint8_t refused = 0;
    uint8_t body[128];

    /* SELECT_CARD: the opponent's facedown candidate is hidden; its face-up
     * candidate and the seat's own facedown candidate remain identifiable. */
    memset(body, 0, sizeof body);
    body[0] = 0; /* prompt owner */
    body[1] = 0; /* not cancelable */
    wr(body + 2, 1u); /* min */
    wr(body + 6, 3u); /* max */
    wr(body + 10, 3u); /* candidates */
    const uint32_t card_frame_len = 14u + 3u * 14u;
    uint8_t *entry = body + 14u;
    wr(entry, 46986414u); entry[4] = 1; entry[5] = 0x04; wr(entry + 10, 0x0Au);
    entry += 14u;
    wr(entry, 89631139u); entry[4] = 1; entry[5] = 0x04; wr(entry + 10, 0x01u);
    entry += 14u;
    wr(entry, 55144522u); entry[4] = 0; entry[5] = 0x04; wr(entry + 10, 0x0Au);
    uint32_t len = put_frame(in, 15, body, card_frame_len);
    assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(vlen == len);
    assert(rd(view + 19u) == 0u);
    assert(rd(view + 33u) == 89631139u);
    assert(rd(view + 47u) == 55144522u);

    /* SELECT_TRIBUTE has no position field, so opponent-owned codes are
     * conservatively hidden while own candidates remain visible. */
    memset(body, 0, sizeof body);
    body[0] = 0; wr(body + 2, 1u); wr(body + 6, 2u); wr(body + 10, 2u);
    entry = body + 14u;
    wr(entry, 111u); entry[4] = 1; entry[5] = 0x04; entry[10] = 1;
    entry += 11u;
    wr(entry, 222u); entry[4] = 0; entry[5] = 0x04; entry[10] = 1;
    len = put_frame(in, 20, body, 36u);
    assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(rd(view + 19u) == 0u);
    assert(view[29u] == 0u); /* opponent release value is private too */
    assert(rd(view + 30u) == 222u);

    /* SELECT_UNSELECT_CARD contains two candidate lists. Both lists must be
     * redacted using each entry's controller and position, not just the first. */
    memset(body, 0, sizeof body);
    body[0] = 0; body[1] = 1; body[2] = 1;
    wr(body + 3, 0u); wr(body + 7, 2u);
    wr(body + 11, 1u); /* one selectable */
    entry = body + 15u;
    wr(entry, 333u); entry[4] = 1; entry[5] = 0x04; wr(entry + 10, 0x08u);
    entry += 14u;
    wr(entry, 1u); /* zero unselectable candidates */
    entry += 4u;
    wr(entry, 444u); entry[4] = 0; entry[5] = 0x01u; wr(entry + 10, 0x01u);
    len = put_frame(in, 26, body, 15u + 14u + 4u + 14u);
    assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(rd(view + 20u) == 0u);
    /* A card owned by the addressed seat 0 is shown to it even in its Deck. */
    assert(rd(view + 38u) == 444u);
}


/* Owner decision, 2026-12-30: SELECT_SUM (23) and SELECT_UNSELECT_CARD (26) show
 * the addressed seat the identities of cards in its own Deck. The same cards
 * stay redacted in a prompt addressed to the other seat, so this is a decision
 * about the owner's own cards and not a relaxation of the seat privacy contract.
 * SORT_CARD (25) is deliberately unchanged and keeps Deck identity private. */
static void test_own_deck_identity_is_shown_to_its_owner_only(void) {
    uint8_t view[512]; uint32_t vlen = 0; uint8_t refused = 0;
    uint8_t body[128];

    /* SELECT_UNSELECT_CARD: one selectable candidate, controller 0, in Deck. */
    memset(body, 0, sizeof body);
    body[0] = 0u; /* prompt owner: seat 0 */
    body[1] = 1u; body[2] = 1u;
    wr(body + 3, 0u); wr(body + 7, 2u);
    wr(body + 11, 1u);
    uint8_t *entry = body + 15u;
    wr(entry, 444u); entry[4] = 0u; entry[5] = 0x01u; wr(entry + 10, 0x01u);
    entry += 14u;
    wr(entry, 0u); /* no unselectable candidates */
    uint32_t len = put_frame(in, 26u, body, 15u + 14u + 4u);
    assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(rd(view + 20u) == 444u);

    /* The same frame addressed to seat 1 keeps the card hidden from it. */
    body[0] = 1u;
    len = put_frame(in, 26u, body, 15u + 14u + 4u);
    assert(ocg_duel_view_batch(in, len, 1, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(rd(view + 20u) == 0u);

    /* SELECT_SUM: one mandatory and one optional candidate, both controller 0
     * and both in Deck. */
    memset(body, 0, sizeof body);
    body[0] = 0u; body[1] = 0u;
    const uint32_t minimum = 1u, maximum = 1u;
    const uint32_t mandatory_count = 1u, optional_count = 1u;
    const uint32_t facedown = 0x08u, sum_value = 0x1234u;
    memcpy(body + 6, &minimum, 4u); memcpy(body + 10, &maximum, 4u);
    memcpy(body + 14, &mandatory_count, 4u);
    wr(body + 18, 555u); body[22] = 0u; body[23] = 0x01u;
    memcpy(body + 28, &facedown, 4u); memcpy(body + 32, &sum_value, 4u);
    memcpy(body + 36, &optional_count, 4u);
    wr(body + 40, 666u); body[44] = 0u; body[45] = 0x01u;
    memcpy(body + 50, &facedown, 4u); memcpy(body + 54, &sum_value, 4u);
    len = put_frame(in, 23u, body, 58u);
    assert(ocg_duel_view_batch(in, len, 0, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(rd(view + 23u) == 555u && rd(view + 37u) == sum_value);
    assert(rd(view + 45u) == 666u && rd(view + 59u) == sum_value);

    /* Addressed to seat 1, both Deck candidates are redacted with their sums. */
    body[0] = 1u;
    len = put_frame(in, 23u, body, 58u);
    assert(ocg_duel_view_batch(in, len, 1, view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(rd(view + 23u) == 0u && rd(view + 37u) == 0u);
    assert(rd(view + 45u) == 0u && rd(view + 59u) == 0u);
}

/* MSG_EQUIP (93) and MSG_CARD_TARGET (96) carry two loc_infos and name only
 * field positions; MSG_CHAIN_NEGATED (75) and MSG_CHAIN_DISABLED (76) carry one
 * u8 chain count. Anything outside those shapes is refused, so a frame that
 * named a hand, deck or grave position never reaches a seat. */
static void test_card_target_equip_and_chain_counts(void) {
    uint8_t view[256]; uint32_t vlen = 0; uint8_t refused = 0;
    uint8_t body[20];
    memset(body, 0, sizeof body);
    body[0] = 0; body[1] = 0x04;   /* seat 0, MZONE */
    body[10] = 1; body[11] = 0x08; /* seat 1, SZONE */

    for (unsigned i = 0; i < 2; ++i) {
        const uint8_t type = i ? 96u : 93u;
        assert(ocg_duel_view_batch(in, put_frame(in, type, body, 20), 0,
                                   view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
        assert(ocg_duel_view_batch(in, put_frame(in, type, body, 20), 1,
                                   view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
        /* A hidden zone in either loc_info is refused, not shown. */
        body[1] = 0x02;
        vlen = 99;
        assert(ocg_duel_view_batch(in, put_frame(in, type, body, 20), 0,
                                   view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
        assert(vlen == 0);
        body[1] = 0x04;
        body[11] = 0x01;
        assert(ocg_duel_view_batch(in, put_frame(in, type, body, 20), 1,
                                   view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
        body[11] = 0x08;
        /* A sequence outside the five field zones, and a wrong frame length. */
        wr(body + 2, 5);
        assert(ocg_duel_view_batch(in, put_frame(in, type, body, 20), 0,
                                   view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
        wr(body + 2, 0);
        assert(ocg_duel_view_batch(in, put_frame(in, type, body, 19), 0,
                                   view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
    }

    uint8_t count[2] = {3, 0};
    assert(ocg_duel_view_batch(in, put_frame(in, 75, count, 1), 0,
                               view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(ocg_duel_view_batch(in, put_frame(in, 76, count, 1), 1,
                               view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    /* The core clamps the count into [1, chain size] before writing it. */
    count[0] = 0;
    assert(ocg_duel_view_batch(in, put_frame(in, 75, count, 1), 0,
                               view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
    assert(ocg_duel_view_batch(in, put_frame(in, 76, count, 1), 0,
                               view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
    count[0] = 1;
    assert(ocg_duel_view_batch(in, put_frame(in, 75, count, 2), 0,
                               view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
}

/* MSG_ROCK_PAPER_SCISSORS (132) is a 2-byte frame whose only payload byte is a
 * flag the core writes as 0 or 1 (playerop.cpp:1118 and :1125); MSG_HAND_RES
 * (133) is a 2-byte frame carrying the packed result (playerop.cpp:1132). */
static void test_rock_paper_scissors_and_hand_result(void) {
    uint8_t view[256]; uint32_t vlen = 0; uint8_t refused = 0;
    uint8_t flag[2] = {0, 0};
    for (uint8_t f = 0; f <= 1; ++f) {
        flag[0] = f;
        assert(ocg_duel_view_batch(in, put_frame(in, 132, flag, 1), 0,
                                   view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
        assert(ocg_duel_view_batch(in, put_frame(in, 132, flag, 1), 1,
                                   view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    }
    flag[0] = 2;
    assert(ocg_duel_view_batch(in, put_frame(in, 132, flag, 1), 0,
                               view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
    flag[0] = 0;
    assert(ocg_duel_view_batch(in, put_frame(in, 132, flag, 2), 0,
                               view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
    uint8_t res[1] = {0x09};
    assert(ocg_duel_view_batch(in, put_frame(in, 133, res, 1), 0,
                               view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(ocg_duel_view_batch(in, put_frame(in, 133, res, 1), 1,
                               view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_OK);
    assert(ocg_duel_view_batch(in, put_frame(in, 133, res, 2), 0,
                               view, sizeof view, &vlen, &refused) == OCG_AUDIENCE_MALFORMED);
}

int main(void) {
    test_draw_redacted_for_the_other_seat();
    test_move_visibility();
    test_malformed_and_limits();
    test_unknown_types_are_counted();
    test_classification_table();
    test_strict_view_refuses_unclassified_types();
    test_strict_view_redacts_draw_and_move();
    test_hint_event_is_addressed_and_other_hints_refuse();
    test_add_counter_names_only_a_public_zone();
    test_coin_and_dice_results_are_public();
    test_ambiguous_hint_fails_closed_and_confirm_is_addressed();
    test_card_hint_dropped_for_every_opponent_location();
    test_prompt_reaches_only_the_asked_seat();
    test_set_and_position_redaction();
    test_set_redacts_the_code_at_every_accepted_position();
    test_position_change_disclosure_over_the_accepted_set();
    test_addressed_prompts_have_exact_shapes();
    test_remaining_addressed_prompts_have_exact_shapes();
    test_public_shapes_and_hand_shuffle_redaction();
    test_malformed_public_frames_are_refused();
    test_location_messages_reject_invalid_fields();
    test_hidden_opponent_candidates_are_redacted_in_prompts();
    test_battle_idle_and_chain_prompts_hide_deck_and_opponent_identity();
    test_effect_and_position_prompts_do_not_leak_hidden_codes();
    test_effectyn_redaction_stays_inside_an_exact_sized_view();
    test_sum_and_counter_prompts_redact_hidden_opponent_candidates();
    test_swap_redacts_each_hidden_identity_independently();
    test_own_deck_identity_is_shown_to_its_owner_only();
    test_lp_and_flip_messages_are_exact_public_frames();
    test_card_target_equip_and_chain_counts();
    test_rock_paper_scissors_and_hand_result();
    printf("AUDIENCE TESTS PASSED\n");
    return 0;
}
