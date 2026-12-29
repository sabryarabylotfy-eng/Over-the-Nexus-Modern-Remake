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

/* The invariant this function exists to hold: a view that carries a prompt for a
 * seat must carry the prompt id that binds an answer to it. A prompt frame with
 * no id is not an answerable prompt - the answer would be submitted against
 * prompt 0 and the core would never hear about it - so the view is refused
 * rather than handed over. The seat is left waiting on the prompt it already
 * has, and the caller's next poll re-delivers it with its real id. */
static int bind_prompt_id(ocg_seat_host *host, int seat, const uint8_t *buf,
                          uint32_t len, uint32_t *prompt_id) {
    uint32_t off = 0;
    while (off + 4u <= len) {
        uint32_t fl = 0;
        memcpy(&fl, buf + off, sizeof fl);
        off += 4u;
        if (fl < 1u || off + fl > len) break;
        if (is_prompt_type(buf[off])) {
            const uint8_t type = buf[off];
            const int owner = fl >= 2u ? (int)buf[off + 1u] : -1;
            if (owner != seat || !ocg_seat_waiting(host, seat) ||
                host->prompt_id[seat] == 0) {
                ocg_seat_note_unbound(host, seat, type);
                fprintf(stderr,
                        "[seat] view %u refused: prompt type %u for seat %d carried no prompt id "
                        "(frame owner %d, waiting %d, prompt id %u)\n",
                        host->views, (unsigned)type, seat, owner,
                        ocg_seat_waiting(host, seat), host->prompt_id[seat]);
                return OCG_SEAT_UNBOUND_PROMPT;
            }
            if (prompt_id) *prompt_id = host->prompt_id[seat];
            return OCG_SEAT_OK;
        }
        off += fl;
    }
    return OCG_SEAT_OK;
}

uint32_t ocg_seat_pending_frames(const ocg_seat_host *host, int seat) {
    if (!host || seat < 0 || seat > 1) return 0;
    return host->pending_frames[seat];
}

uint32_t ocg_seat_pending_dropped(const ocg_seat_host *host, int seat) {
    if (!host || seat < 0 || seat > 1) return 0;
    return host->pending_dropped[seat];
}

uint32_t ocg_seat_pending_drains(const ocg_seat_host *host, int seat) {
    if (!host || seat < 0 || seat > 1) return 0;
    return host->pending_drains[seat];
}

/* A pumped batch is filtered for one seat and handed to it. Every public frame
 * in it also belongs to the other seat, which never pumps that batch, so keep
 * those frames for it. Private frames never enter here: the audience filter
 * decides, and the queue only ever carries what the filter calls public. */
static uint32_t queue_public_frames(ocg_seat_host *host, int seat,
                                    const uint8_t *raw, uint32_t raw_len) {
    uint32_t routed = 0;
    uint32_t off = 0;
    while (off + 4u <= raw_len) {
        uint32_t fl = 0;
        memcpy(&fl, raw + off, sizeof fl);
        if (fl < 1u || off + 4u + fl > raw_len) break;
        const uint32_t total = 4u + fl;
        const uint8_t type = raw[off + 4u];
        if (ocg_audience_classify(type) == OCG_AUD_PUBLIC) {
            if (host->pending_len[seat] + total > OCG_SEAT_PENDING_CAP) {
                /* Drop the oldest whole frames, and count it. A silent drop is
                 * the bug this queue exists to fix. */
                uint32_t drop = 0;
                while (drop + 4u <= host->pending_len[seat]) {
                    uint32_t dl = 0;
                    memcpy(&dl, host->pending[seat] + drop, sizeof dl);
                    if (dl < 1u || drop + 4u + dl > host->pending_len[seat]) break;
                    drop += 4u + dl;
                    if (host->pending_len[seat] - drop + total <= OCG_SEAT_PENDING_CAP) break;
                }
                if (drop > host->pending_len[seat]) drop = host->pending_len[seat];
                memmove(host->pending[seat], host->pending[seat] + drop,
                        host->pending_len[seat] - drop);
                host->pending_len[seat] -= drop;
                host->pending_dropped[seat]++;
            }
            if (host->pending_len[seat] + total <= OCG_SEAT_PENDING_CAP) {
                memcpy(host->pending[seat] + host->pending_len[seat], raw + off, total);
                host->pending_len[seat] += total;
                host->pending_frames[seat]++;
                routed++;
            }
        }
        off += total;
    }
    return routed;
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

    host->views++;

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
        if (bind_prompt_id(host, seat, out, n, prompt_id) != OCG_SEAT_OK)
            return OCG_SEAT_UNBOUND_PROMPT;
        if (out_len) *out_len = n;
        return OCG_SEAT_OK;
    }
    /* Frames owed to this seat from a batch it did not pump. Draining here,
     * before anything new is pumped, is what stops them being lost. */
    if (host->pending_len[seat] > 0) {
        uint32_t n = host->pending_len[seat];
        if (n > out_capacity) {
            /* The view buffer is smaller than the queue: hand over what fits and
             * keep the rest, so nothing is silently discarded. */
            uint32_t keep = 0;
            while (keep + 4u <= n) {
                uint32_t fl = 0;
                memcpy(&fl, host->pending[seat] + keep, sizeof fl);
                if (fl < 1u || keep + 4u + fl > n) break;
                if (keep + 4u + fl > out_capacity) break;
                keep += 4u + fl;
            }
            n = keep;
        }
        if (n > 0) {
            memcpy(out, host->pending[seat], n);
            /* The frames are taken off the queue whether or not they are usable:
             * a frame that cannot be handed over must not be handed over twice. */
            memmove(host->pending[seat], host->pending[seat] + n, host->pending_len[seat] - n);
            host->pending_len[seat] -= n;
            host->pending_drains[seat]++;
            if (bind_prompt_id(host, seat, out, n, prompt_id) != OCG_SEAT_OK)
                return OCG_SEAT_UNBOUND_PROMPT;
            if (out_len) *out_len = n;
            return OCG_SEAT_OK;
        }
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
                    memcpy(host->prompt_copy[player], raw + pos, 4u + fl);
                    host->prompt_copy_len[player] = 4u + fl;
                    if (!ocg_seat_waiting(host, player)) ocg_seat_arm_prompt(host, player);
                    break;
                }
                pos += 4u + fl;
            }
        }
    }

    {
        /* Give the other seat the public half of this batch. */
        const int other = 1 - seat;
        const uint32_t routed = queue_public_frames(host, other, raw, raw_len);
        if (routed > 0) {
            fprintf(stderr, "[seat] batch pumped by seat %d: %u public frames queued for seat %d (depth %u, dropped %u)\n",
                    seat, routed, other, host->pending_len[other], host->pending_dropped[other]);
        }
    }

    if (frame_is(out, view_len, 1u)) {
        if (seat == host->last_asked_seat && host->prompt_copy_len[seat] > 0) {
            const uint32_t n = host->prompt_copy_len[seat];
            if (n > out_capacity) return OCG_AUDIENCE_BUFFER_TOO_SMALL;
            memcpy(out, host->prompt_copy[seat], n);
            ocg_seat_reopen_retry(host, seat);
            if (bind_prompt_id(host, seat, out, n, prompt_id) != OCG_SEAT_OK)
                return OCG_SEAT_UNBOUND_PROMPT;
            if (out_len) *out_len = n;
            if (is_retry) *is_retry = 1;
            return OCG_SEAT_OK;
        }
        view_len = strip_frames(out, view_len, 1u);
        if (view_len == 0) {
            if (out_len) *out_len = 0;
            return OCG_SEAT_OK;
        }
    }

    if (bind_prompt_id(host, seat, out, view_len, prompt_id) != OCG_SEAT_OK)
        return OCG_SEAT_UNBOUND_PROMPT;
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
