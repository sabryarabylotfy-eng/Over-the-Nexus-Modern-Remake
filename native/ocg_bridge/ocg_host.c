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
    case 132: case 140: case 141: case 142: case 143:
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
        if (refused_type) *refused_type = 0xFFu; /* diagnostic: token resolution */
        ocg_seat_record_refusal(host, OCG_SEAT_BAD_TOKEN, -1);
        return OCG_SEAT_BAD_TOKEN;
    }

    /* Never pump while a prompt is unanswered: the core would re-run the
     * pending processor with the previous response still in its buffer. */
    int any_waiting = 0;
    for (int k = 0; k < 2; ++k)
        if (ocg_seat_waiting(host, k)) any_waiting = 1;
    /* Both seats may have a prompt captured from the same native batch. A
     * waiting prompt for the other seat must not prevent this seat retrieving
     * its own already-captured frame. Never pump while either prompt is open. */
    if (ocg_seat_waiting(host, seat)) {
        const uint32_t n = host->prompt_copy_len[seat];
        if (n == 0) return OCG_SEAT_BAD_ARGUMENT;
        if (n > out_capacity) return OCG_AUDIENCE_BUFFER_TOO_SMALL;
        memcpy(out, host->prompt_copy[seat], n);
        if (out_len) *out_len = n;
        if (prompt_id) *prompt_id = host->prompt_id[seat];
        return OCG_SEAT_OK;
    }
    if (any_waiting) return OCG_SEAT_OK;

    uint32_t raw_len = 0;
    const uint8_t *raw = ocg_duel_process(host->duel, &raw_len);
    if (!raw || raw_len == 0) return OCG_SEAT_OK;

    uint32_t view_len = 0;
    int rc = ocg_duel_view_batch(raw, raw_len, seat, out, out_capacity,
                                 &view_len, refused_type);
    if (rc != OCG_AUDIENCE_OK) {
        if (refused_type && *refused_type == 0u) *refused_type = 0xFEu; /* malformed framing/field */
        return rc;
    }

    /* Validate the entire native batch before changing prompt state. The host
     * stores one prompt frame per seat; multiple prompts for the same seat in
     * one batch are refused rather than silently overwriting an earlier one. */
    {
        uint32_t counts[2] = {0, 0};
        uint8_t prompt_types[2] = {0, 0};
        uint32_t off = 0;
        while (off < raw_len) {
            if (off + 4u > raw_len) return OCG_AUDIENCE_MALFORMED;
            uint32_t fl = 0;
            memcpy(&fl, raw + off, sizeof fl);
            if (fl < 1u || fl > raw_len - off - 4u) return OCG_AUDIENCE_MALFORMED;
            const uint8_t type = raw[off + 4u];
            if (is_prompt_type(type)) {
                if (fl < 2u) return OCG_AUDIENCE_MALFORMED;
                const uint8_t player = raw[off + 5u];
                if (player > 1u) return OCG_AUDIENCE_MALFORMED;
                counts[player]++;
                prompt_types[player] = type;
                if (counts[player] > 1u) {
                    if (refused_type) *refused_type = type;
                    return OCG_AUDIENCE_REFUSED;
                }
                if (4u + fl > sizeof host->prompt_copy[player])
                    return OCG_AUDIENCE_BUFFER_TOO_SMALL;
            }
            off += 4u + fl;
        }
        if (off != raw_len) return OCG_AUDIENCE_MALFORMED;
        for (int player = 0; player < 2; ++player) {
            if (!counts[player]) continue;
            uint32_t pos = 0;
            while (pos < raw_len) {
                uint32_t fl = 0;
                memcpy(&fl, raw + pos, sizeof fl);
                if (raw[pos + 4u] == prompt_types[player] &&
                    raw[pos + 5u] == (uint8_t)player) {
                    /* The cached prompt is later returned directly while the
                     * seat is waiting. Store the same sanitized frame that the
                     * per-seat view would expose; caching raw bytes here would
                     * bypass candidate redaction on every subsequent poll. */
                    uint8_t sanitized[4096];
                    uint8_t sanitize_refused = 0;
                    uint32_t sanitized_len = 0;
                    const int sanitize_rc = ocg_duel_view_batch(
                        raw + pos, 4u + fl, player, sanitized,
                        sizeof sanitized, &sanitized_len, &sanitize_refused);
                    if (sanitize_rc != OCG_AUDIENCE_OK ||
                        sanitized_len != 4u + fl) {
                        if (refused_type) *refused_type = sanitize_refused
                            ? sanitize_refused : prompt_types[player];
                        return sanitize_rc == OCG_AUDIENCE_OK
                            ? OCG_AUDIENCE_REFUSED : sanitize_rc;
                    }
                    /* Keep private validation input separate from display data:
                     * redaction intentionally zeroes some candidate metadata which
                     * the response preflight still needs to validate legal answers.
                     * The raw copy is never returned from seat_view/GDScript. */
                    memcpy(host->prompt_raw_copy[player], raw + pos, 4u + fl);
                    host->prompt_raw_copy_len[player] = 4u + fl;
                    memcpy(host->prompt_copy[player], sanitized, sanitized_len);
                    host->prompt_copy_len[player] = sanitized_len;
                    if (!ocg_seat_waiting(host, player)) ocg_seat_arm_prompt(host, player);
                    break;
                }
                pos += 4u + fl;
            }
        }
    }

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
    /* OCG_DuelSetResponse is void: this call has no transactional accepted/
     * rejected result. Do not describe this as engine acceptance. We complete
     * local prompt consumption only after shape preflight and after issuing the
     * native submission call; the host is single-threaded per duel. */
    ocg_duel_respond(host->duel, data, len);
    int rc = ocg_seat_consume_answer(host, token, prompt_id);
    return rc;
}
