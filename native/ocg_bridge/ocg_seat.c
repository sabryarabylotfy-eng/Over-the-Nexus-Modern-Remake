/* Host-bound seat authority (#83, slice 3). See ocg_seat.h. */
#include "ocg_seat.h"

#include <string.h>

static uint64_t splitmix64(uint64_t *state) {
    uint64_t z = (*state += 0x9E3779B97F4A7C15ull);
    z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ull;
    z = (z ^ (z >> 27)) * 0x94D049BB133111EBull;
    return z ^ (z >> 31);
}

void ocg_seat_record_refusal(ocg_seat_host *host, int code, int seat) {
    if (code > 0 && code <= OCG_SEAT_UNBOUND_PROMPT) host->refused[code]++;
    if (host->history_len < OCG_SEAT_HISTORY) {
        host->history[host->history_len][0] = (uint8_t)code;
        host->history[host->history_len][1] = (uint8_t)(seat < 0 ? 0xff : seat);
        host->history_len++;
    }
}

int ocg_seat_open(ocg_seat_host *host, uint64_t entropy) {
    if (!host || entropy == 0) return OCG_SEAT_BAD_ARGUMENT;
    memset(host, 0, sizeof *host);
    host->last_asked_seat = -1;
    uint64_t state = entropy;
    for (int seat = 0; seat < 2; seat++) {
        uint64_t token = splitmix64(&state);
        while (token == 0 || token == host->token[0]) token = splitmix64(&state);
        host->token[seat] = token;
    }
    return OCG_SEAT_OK;
}

int ocg_seat_resolve(const ocg_seat_host *host, uint64_t token, int *seat) {
    if (!host || token == 0) {
        if (seat) *seat = -1;
        return OCG_SEAT_BAD_TOKEN;
    }
    for (int s = 0; s < 2; s++) {
        if (host->token[s] != 0 && host->token[s] == token) {
            if (seat) *seat = s;
            return OCG_SEAT_OK;
        }
    }
    if (seat) *seat = -1;
    return OCG_SEAT_BAD_TOKEN;
}

uint32_t ocg_seat_arm_prompt(ocg_seat_host *host, int seat) {
    if (!host || seat < 0 || seat > 1) return 0;
    host->prompt_id[seat] += 1;
    if (host->prompt_id[seat] == 0) host->prompt_id[seat] = 1;
    host->prompt_open[seat] = 1;
    host->prompt_answered[seat] = 0;
    host->last_asked_seat = seat;
    return host->prompt_id[seat];
}

uint32_t ocg_seat_pending(const ocg_seat_host *host, uint64_t token, int *err) {
    int seat = -1;
    if (ocg_seat_resolve(host, token, &seat) != OCG_SEAT_OK) {
        if (err) *err = OCG_SEAT_BAD_TOKEN;
        return 0;
    }
    if (err) *err = host->prompt_open[seat] ? OCG_SEAT_OK : OCG_SEAT_NO_PROMPT;
    return host->prompt_open[seat] ? host->prompt_id[seat] : 0;
}

int ocg_seat_consume_answer(ocg_seat_host *host, uint64_t token, uint32_t prompt_id) {
    if (!host) return OCG_SEAT_BAD_ARGUMENT;
    int seat = -1;
    if (ocg_seat_resolve(host, token, &seat) != OCG_SEAT_OK) {
        ocg_seat_record_refusal(host, OCG_SEAT_BAD_TOKEN, -1);
        return OCG_SEAT_BAD_TOKEN;
    }
    if (!host->prompt_open[seat]) {
        if (host->prompt_answered[seat] && prompt_id == host->last_answered[seat]) {
            ocg_seat_record_refusal(host, OCG_SEAT_ALREADY_ANSWERED, seat);
            return OCG_SEAT_ALREADY_ANSWERED;
        }
        ocg_seat_record_refusal(host, OCG_SEAT_NO_PROMPT, seat);
        return OCG_SEAT_NO_PROMPT;
    }
    if (prompt_id != host->prompt_id[seat]) {
        ocg_seat_record_refusal(host, OCG_SEAT_STALE_PROMPT, seat);
        return OCG_SEAT_STALE_PROMPT;
    }
    if (host->prompt_answered[seat]) {
        ocg_seat_record_refusal(host, OCG_SEAT_ALREADY_ANSWERED, seat);
        return OCG_SEAT_ALREADY_ANSWERED;
    }
    host->prompt_answered[seat] = 1;
    host->prompt_open[seat] = 0;
    host->last_answered[seat] = prompt_id;
    return OCG_SEAT_OK;
}

/* What a response to this prompt type has to look like, read from the pinned
 * core's own readers. The point is not completeness for its own sake: the core's
 * ProgressiveBuffer::at<T> returns zero when the buffer is short, so a one-byte
 * answer to a four-byte question was silently read as choice 0. Anything not
 * listed here is refused rather than guessed. */
static int answer_shape(uint8_t type, uint32_t *bytes, int *multiple) {
    *multiple = 0;
    switch (type) {
        case 10: case 11: case 12: case 13: case 16: case 19:
        case 142: case 143:
            *bytes = 4; return 1;
        case 14:
            /* MSG_SELECT_OPTION: the core reads returns.at<int32_t>(0)
             * (playerop.cpp), so the answer is a 4-byte index. A one-byte
             * answer leaves the rest of the int32 zero and the engine always
             * takes option 0, which is what a real Poison of the Old Man
             * prompt showed: index 1 sent, recovery (option 0) resolved. */
            *bytes = 4; return 1;
        case 22:
            *bytes = 16; return 1;
        case 26: case 140: case 141:
            *bytes = 8; return 1;
        case 21: case 25:
            *bytes = 1; *multiple = 1; return 1;
        default:
            return 0;
    }
}

int ocg_seat_check_answer_shape(const ocg_seat_host *host, int seat,
                                uint32_t prompt_id, const void *data,
                                uint32_t len) {
    if (!host || seat < 0 || seat > 1) return OCG_SEAT_BAD_ARGUMENT;
    if (!host->prompt_open[seat]) {
        if (host->prompt_answered[seat] && prompt_id == host->last_answered[seat])
            return OCG_SEAT_ALREADY_ANSWERED;
        return OCG_SEAT_NO_PROMPT;
    }
    if (prompt_id != host->prompt_id[seat]) return OCG_SEAT_STALE_PROMPT;
    /* prompt_copy holds the frame with its 4-byte length prefix, so the message
     * type sits at offset 4. */
    if (host->prompt_copy_len[seat] < 5u) return OCG_SEAT_BAD_ARGUMENT;
    const uint8_t type = host->prompt_copy[seat][4];
    if (!data || len == 0) return OCG_SEAT_BAD_ARGUMENT;

    /* SELECT_PLACE and SELECT_DISFIELD answer with one (player, location,
     * sequence) triple per requested placement. The count is byte 2 of the
     * prompt payload (absolute frame offset 6). */
    if (type == 18u || type == 24u) {
        if (host->prompt_copy_len[seat] < 11u) return OCG_SEAT_BAD_ARGUMENT;
        const uint32_t count = host->prompt_copy[seat][6];
        return len == count * 3u ? OCG_SEAT_OK : OCG_SEAT_BAD_ARGUMENT;
    }

    /* MSG_SELECT_CARD (15) and MSG_SELECT_TRIBUTE (20) answer with a signed
     * count followed by that many 32-bit candidate indices, and the count is the
     * client's own choice anywhere inside the range the engine asked for. The
     * old rule demanded one specific count - min, or 1 when min was 0 - so it
     * refused every legal answer that was not exactly that long, including
     * declining an optional selection (min 0) and choosing more than min cards
     * when max allowed it. Accept the whole range instead, in four-byte steps. */
    if (type == 15u || type == 20u) {
        if (host->prompt_copy_len[seat] < 19u) return OCG_SEAT_BAD_ARGUMENT;
        uint32_t min = 0, max = 0, count = 0;
        memcpy(&min, host->prompt_copy[seat] + 7, 4);
        memcpy(&max, host->prompt_copy[seat] + 11, 4);
        memcpy(&count, host->prompt_copy[seat] + 15, 4);
        if (max < min) return OCG_SEAT_BAD_ARGUMENT;
        if (max > count) return OCG_SEAT_BAD_ARGUMENT;
        /* A cancelable prompt accepts the bare int32 -1 that declines it. */
        if (host->prompt_copy[seat][6] != 0u && len == 4u) return OCG_SEAT_OK;
        if (len < 8u + min * 4u) return OCG_SEAT_BAD_ARGUMENT;
        if (len > 8u + max * 4u) return OCG_SEAT_BAD_ARGUMENT;
        if ((len - 8u) % 4u != 0u) return OCG_SEAT_BAD_ARGUMENT;
        return OCG_SEAT_OK;
    }
    if (type == 21u || type == 25u) {
        if (host->prompt_copy_len[seat] < 10u) return OCG_SEAT_BAD_ARGUMENT;
        uint32_t count = 0;
        memcpy(&count, host->prompt_copy[seat] + 6, 4);
        return len == count ? OCG_SEAT_OK : OCG_SEAT_BAD_ARGUMENT;
    }
    if (type == 23u) {
        if (host->prompt_copy_len[seat] < 23u) return OCG_SEAT_BAD_ARGUMENT;
        uint32_t mandatory = 0, selectable = 0;
        memcpy(&mandatory, host->prompt_copy[seat] + 19, 4);
        /* Each mandatory SELECT_SUM card is code(4) + loc_info(10) +
         * sum_param(4) = 18 wire bytes, not 14. Use 64-bit arithmetic so
         * malformed counts cannot wrap the offset before the bounds check. */
        const uint64_t offset = 23u + (uint64_t)mandatory * 18u;
        if (offset + 4u > host->prompt_copy_len[seat]) return OCG_SEAT_BAD_ARGUMENT;
        memcpy(&selectable, host->prompt_copy[seat] + offset, 4);
        const uint32_t chosen = selectable > 0 ? 1u : 0u;
        return len == 8u + chosen * 4u ? OCG_SEAT_OK : OCG_SEAT_BAD_ARGUMENT;
    }

    uint32_t bytes = 0;
    int multiple = 0;
    if (!answer_shape(type, &bytes, &multiple)) return OCG_SEAT_BAD_ARGUMENT;
    if (multiple) {
        if (len % bytes != 0) return OCG_SEAT_BAD_ARGUMENT;
    } else if (len != bytes) {
        return OCG_SEAT_BAD_ARGUMENT;
    }
    return OCG_SEAT_OK;
}

int ocg_seat_reopen_retry(ocg_seat_host *host, int seat) {
    if (!host || seat < 0 || seat > 1) return OCG_SEAT_BAD_ARGUMENT;
    if (host->prompt_id[seat] == 0) return OCG_SEAT_NO_PROMPT;
    host->prompt_open[seat] = 1;
    host->prompt_answered[seat] = 0;
    host->last_asked_seat = seat;
    return OCG_SEAT_OK;
}

int ocg_seat_waiting(const ocg_seat_host *host, int seat) {
    if (!host || seat < 0 || seat > 1) return 0;
    return host->prompt_open[seat] && !host->prompt_answered[seat];
}

int ocg_seat_last_asked(const ocg_seat_host *host) {
    return host ? host->last_asked_seat : -1;
}

uint32_t ocg_seat_refusals(const ocg_seat_host *host, int code) {
    if (!host || code <= 0 || code > OCG_SEAT_UNBOUND_PROMPT) return 0;
    return host->refused[code];
}

void ocg_seat_note_unbound(ocg_seat_host *host, int seat, uint8_t type) {
    if (!host) return;
    ocg_seat_record_refusal(host, OCG_SEAT_UNBOUND_PROMPT, seat);
    host->unbound_prompt++;
    host->unbound_last_seat = (uint32_t)(seat < 0 ? 0xFF : seat);
    host->unbound_last_type = type;
    host->unbound_last_view = host->views;
}

uint32_t ocg_seat_unbound_prompt(const ocg_seat_host *host, int *seat, int *type) {
    if (!host) return 0;
    if (seat) *seat = host->unbound_last_seat == 0xFFu ? -1 : (int)host->unbound_last_seat;
    if (type) *type = (int)host->unbound_last_type;
    return host->unbound_prompt;
}
