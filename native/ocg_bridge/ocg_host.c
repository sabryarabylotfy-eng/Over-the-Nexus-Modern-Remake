/* The duel-bound half of the seat layer (#83, slice 3). */
#include "ocg_seat.h"
#include "ocg_bridge.h"
#include "ocg_audience.h"

#include <stdio.h>
#include <string.h>

static int is_prompt_type(uint8_t type) {
    switch (type) {
    case 10: case 11: case 12: case 13: case 14: case 15: case 16: case 18:
    case 19: case 20: case 21: case 22: case 23: case 24: case 25: case 26:
    case 140: case 141: case 142: case 143:
        return 1;
    default:
        return 0;
    }
}

int ocg_seat_host_bind(ocg_seat_host *host, struct ocg_duel *duel) {
    if (!host || !duel) return OCG_SEAT_BAD_ARGUMENT;
    host->duel = duel;
    return OCG_SEAT_OK;
}

static int frame_is(const uint8_t *buf, uint32_t len, uint8_t type) {
    uint32_t off = 0;
    while (off + 4u <= len) {
        uint32_t fl = 0;
        memcpy(&fl, buf + off, sizeof fl);
        off += 4u;
        if (fl < 1u || off + fl > len) break;
        if (buf[off] == type) return 1;
        off += fl;
    }
    return 0;
}

static uint32_t strip_frames(uint8_t *buf, uint32_t len, uint8_t type) {
    uint32_t r = 0, w = 0;
    while (r + 4u <= len) {
        uint32_t fl = 0;
        memcpy(&fl, buf + r, sizeof fl);
        if (fl < 1u || r + 4u + fl > len) break;
        if (buf[r + 4u] != type) {
            if (w != r) memmove(buf + w, buf + r, 4u + fl);
            w += 4u + fl;
        }
        r += 4u + fl;
    }
    return w;
}

int ocg_duel_view(ocg_seat_host *host, uint64_t token, uint8_t *out,
                  uint32_t out_capacity, uint32_t *out_len,
                  uint8_t *refused_type, uint32_t *prompt_id, int *is_retry) {
    if (out_len) *out_len = 0;
    if (refused_type) *refused_type = 0;
    if (prompt_id) *prompt_id = 0;
    if (is_retry) *is_retry = 0;
    if (!host || !host->duel || !out) return OCG_SEAT_BAD_ARGUMENT;
    int seat = -1;
    if (ocg_seat_resolve(host, token, &seat) != OCG_SEAT_OK) {
        ocg_seat_record_refusal(host, OCG_SEAT_BAD_TOKEN, -1);
        return OCG_SEAT_BAD_TOKEN;
    }

    /* Never pump while a prompt is unanswered: the core would re-run the
     * pending processor with the previous response still in its buffer. */
    for (int k = 0; k < 2; k++) {
        if (!ocg_seat_waiting(host, k)) continue;
        if (k == seat && host->prompt_copy_len[seat] > 0) {
            const uint32_t n = host->prompt_copy_len[seat];
            if (n > out_capacity) return OCG_AUDIENCE_BUFFER_TOO_SMALL;
            memcpy(out, host->prompt_copy[seat], n);
            if (out_len) *out_len = n;
            if (prompt_id) *prompt_id = host->prompt_id[seat];
        }
        return OCG_SEAT_OK;
    }

    uint32_t raw_len = 0;
    const uint8_t *raw = ocg_duel_process(host->duel, &raw_len);
    if (!raw || raw_len == 0) return OCG_SEAT_OK;

    /* A prompt in this batch may be addressed to either seat, and the batch is
     * consumed by this one pump. Capture every prompt frame for its own seat
     * before filtering, or a prompt for the other seat is lost for good. */
    {
        uint32_t off = 0;
        while (off + 4u <= raw_len) {
            uint32_t fl = 0;
            memcpy(&fl, raw + off, sizeof fl);
            off += 4u;
            if (fl < 1u || off + fl > raw_len) break;
            const uint8_t type = raw[off];
            if (is_prompt_type(type) && fl >= 2u) {
                const uint8_t player = raw[off + 1u];
                if (player <= 1u && 4u + fl <= sizeof host->prompt_copy[player]) {
                    memcpy(host->prompt_copy[player], raw + off - 4u, 4u + fl);
                    host->prompt_copy_len[player] = 4u + fl;
                    if (!ocg_seat_waiting(host, player)) ocg_seat_arm_prompt(host, player);
                }
            }
            off += fl;
        }
    }

    uint32_t view_len = 0;
    int rc = ocg_duel_view_batch(raw, raw_len, seat, out, out_capacity,
                                 &view_len, refused_type);
    if (rc != OCG_AUDIENCE_OK) return rc;

    if (frame_is(out, view_len, 1u)) {
        if (seat == host->last_asked_seat && host->prompt_copy_len[seat] > 0) {
            const uint32_t n = host->prompt_copy_len[seat];
            if (n > out_capacity) return OCG_AUDIENCE_BUFFER_TOO_SMALL;
            memcpy(out, host->prompt_copy[seat], n);
            ocg_seat_reopen_retry(host, seat);
            if (out_len) *out_len = n;
            if (prompt_id) *prompt_id = host->prompt_id[seat];
            if (is_retry) *is_retry = 1;
            return OCG_SEAT_OK;
        }
        view_len = strip_frames(out, view_len, 1u);
        if (view_len == 0) {
            if (out_len) *out_len = 0;
            return OCG_SEAT_OK;
        }
    }

    {
        uint32_t off = 0;
        while (off + 4u <= view_len) {
            uint32_t fl = 0;
            memcpy(&fl, out + off, sizeof fl);
            off += 4u;
            if (fl < 1u || off + fl > view_len) break;
            if (is_prompt_type(out[off])) {
                if (prompt_id && ocg_seat_waiting(host, seat)) *prompt_id = host->prompt_id[seat];
                break;
            }
            off += fl;
        }
    }
    if (out_len) *out_len = view_len;
    return OCG_SEAT_OK;
}

int ocg_duel_answer(ocg_seat_host *host, uint64_t token, uint32_t prompt_id,
                    const void *data, uint32_t len) {
    if (!host || !host->duel) return OCG_SEAT_BAD_ARGUMENT;
    /* Validate before consuming: a malformed answer must not spend the prompt. */
    int seat = -1;
    if (ocg_seat_resolve(host, token, &seat) != OCG_SEAT_OK) return OCG_SEAT_BAD_TOKEN;
    int shape = ocg_seat_check_answer_shape(host, seat, prompt_id, data, len);
    if (shape != OCG_SEAT_OK) {
        ocg_seat_record_refusal(host, shape, seat);
        return shape;
    }
    int rc = ocg_seat_consume_answer(host, token, prompt_id);
    if (rc != OCG_SEAT_OK) return rc;
    ocg_duel_respond(host->duel, data, len);
    return OCG_SEAT_OK;
}
