/* Per-seat audience filtering for the raw OCG message stream (#83, slice 2).
 * Kept in its own translation unit so it can be tested without linking the
 * core. See ocg_bridge.h for the rules and the message layouts. */
#include "ocg_bridge.h"

#include <string.h>

#define OCG_MSG_MOVE 50
#define OCG_MSG_DRAW 90

#define OCG_LOC_GRAVE 0x10u
#define OCG_POS_FACEUP 0x1u
#define OCG_POS_FACEUP_ATTACK 0x1u
#define OCG_POS_FACEUP_DEFENSE 0x4u

static uint32_t rd_u32(const uint8_t *p) {
    uint32_t v = 0;
    memcpy(&v, p, sizeof v);
    return v;
}

static void wr_u32(uint8_t *p, uint32_t v) { memcpy(p, &v, sizeof v); }

static int move_is_public(const uint8_t *payload, uint32_t payload_len) {
    /* payload: code(4) from(12) to(12) reason(4) */
    if (payload_len != 32) return 0;
    /* loc_info carries 2 padding bytes after its two u8 fields because the
       core writes the struct by value: controller, location, pad, sequence,
       position. */
    const uint8_t from_location = payload[5];
    const uint32_t from_position = rd_u32(payload + 12);
    const uint8_t to_location = payload[17];
    const uint32_t to_position = rd_u32(payload + 24);
    if (from_position & (OCG_POS_FACEUP_ATTACK | OCG_POS_FACEUP_DEFENSE)) return 1;
    if (to_position & (OCG_POS_FACEUP_ATTACK | OCG_POS_FACEUP_DEFENSE)) return 1;
    if (from_location == OCG_LOC_GRAVE || to_location == OCG_LOC_GRAVE) return 1;
    return 0;
}

int ocg_duel_filter_batch(const uint8_t *in, uint32_t in_len, int seat,
                          uint8_t *out, uint32_t out_capacity, uint32_t *out_len,
                          uint32_t *unknown_types) {
    if (out_len) *out_len = 0;
    if (unknown_types) *unknown_types = 0;
    if (!in || !out || seat < 0 || seat > 1) return OCG_AUDIENCE_MALFORMED;

    uint32_t read = 0;
    uint32_t write = 0;
    uint32_t unknown = 0;

    while (read < in_len) {
        if (read + 4u > in_len) return OCG_AUDIENCE_MALFORMED;
        const uint32_t frame_len = rd_u32(in + read);
        if (frame_len < 1u || frame_len > in_len - read - 4u) return OCG_AUDIENCE_MALFORMED;
        if (write + 4u + frame_len > out_capacity) return OCG_AUDIENCE_BUFFER_TOO_SMALL;

        memcpy(out + write, in + read, 4u + frame_len);
        uint8_t *payload = out + write + 4u;
        const uint8_t type = payload[0];

        if (type == OCG_MSG_DRAW) {
            if (frame_len < 5u) return OCG_AUDIENCE_MALFORMED;
            const uint8_t owner = payload[1];
            const uint32_t count = rd_u32(payload + 2);
            /* frame_len counts the type byte: 1 + 1 player + 4 count + 8n */
            if ((uint64_t)6u + (uint64_t)count * 8u != frame_len) return OCG_AUDIENCE_MALFORMED;
            if (owner != (uint8_t)seat) {
                for (uint32_t i = 0; i < count; ++i) wr_u32(payload + 6u + i * 8u, 0u);
            }
        } else if (type == OCG_MSG_MOVE) {
            if (frame_len != 33u) return OCG_AUDIENCE_MALFORMED;
            if (!move_is_public(payload + 1, frame_len - 1u)) wr_u32(payload + 1, 0u);
        } else {
            unknown++;
        }

        write += 4u + frame_len;
        read += 4u + frame_len;
    }

    if (out_len) *out_len = write;
    if (unknown_types) *unknown_types = unknown;
    return OCG_AUDIENCE_OK;
}

