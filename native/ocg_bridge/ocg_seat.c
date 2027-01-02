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
    if (code > 0 && code <= OCG_SEAT_BAD_ARGUMENT) host->refused[code]++;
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
static uint16_t seat_read_u16(const uint8_t *p) {
    uint16_t value = 0;
    memcpy(&value, p, sizeof value);
    return value;
}

static uint32_t seat_read_u32(const uint8_t *p) {
    uint32_t value = 0;
    memcpy(&value, p, sizeof value);
    return value;
}

static int32_t seat_read_i32(const uint8_t *p) {
    int32_t value = 0;
    memcpy(&value, p, sizeof value);
    return value;
}

static uint32_t seat_popcount32(uint32_t value) {
    uint32_t count = 0;
    while (value) { value &= value - 1u; ++count; }
    return count;
}

static uint32_t seat_popcount64(uint64_t value) {
    uint32_t count = 0;
    while (value) { value &= value - 1ull; ++count; }
    return count;
}

/* Decode the pinned core's parse_response_cards wire formats:
 * 0: i32 mode, u32 count, count * u32 indexes
 * 1: i32 mode, u32 count, count * u16 indexes
 * 2: i32 mode, u32 count, count * u8 indexes
 * 3: i32 mode, ceil(candidate_count/8) selection bitmap
 * -1: four-byte cancellation, only when the prompt permits it.
 * Returns 1 for a selection, 2 for cancellation, 0 for malformed input. */
static int seat_decode_card_selection(const void *data, uint32_t len,
                                      uint32_t candidate_count,
                                      int cancelable, uint8_t *selected,
                                      uint32_t selected_capacity,
                                      uint32_t *selected_count) {
    if (selected_count) *selected_count = 0;
    if (!data || !selected || !selected_count ||
        candidate_count > selected_capacity || len < 4u)
        return 0;
    memset(selected, 0, selected_capacity);
    const uint8_t *bytes = (const uint8_t *)data;
    const int32_t mode = seat_read_i32(bytes);

    if (mode == -1)
        return cancelable && len == 4u ? 2 : 0;
    if (mode < 0 || mode > 3) return 0;

    if (mode == 3) {
        const uint32_t mask_bytes = (candidate_count + 7u) / 8u;
        if (len != 4u + mask_bytes) return 0;
        for (uint32_t i = 0; i < candidate_count; ++i) {
            if (bytes[4u + i / 8u] & (uint8_t)(1u << (i % 8u))) {
                selected[i] = 1u;
                ++*selected_count;
            }
        }
        /* The pinned core iterates only candidate_count bits and ignores
         * unused high bits in the final byte. Preserve that permissive reader
         * behavior rather than rejecting bytes the engine itself ignores. */
        return 1;
    }

    if (len < 8u) return 0;
    const uint32_t count = seat_read_u32(bytes + 4u);
    const uint32_t width = mode == 0 ? 4u : (mode == 1 ? 2u : 1u);
    if (count > candidate_count ||
        (uint64_t)8u + (uint64_t)count * width != len)
        return 0;

    for (uint32_t i = 0; i < count; ++i) {
        uint32_t index = 0;
        const uint8_t *entry = bytes + 8u + i * width;
        if (width == 4u) index = seat_read_u32(entry);
        else if (width == 2u) index = seat_read_u16(entry);
        else index = entry[0];
        if (index >= candidate_count || selected[index]) return 0;
        selected[index] = 1u;
    }
    *selected_count = count;
    return 1;
}

static int seat_answer_select_cards(const uint8_t *frame, uint8_t type,
                                    const void *data, uint32_t len) {
    uint32_t min = 0, max = 0, candidates = 0;
    uint8_t selected[4096];
    uint32_t chosen = 0;
    int allow_cancel = 0;
    if (type == 15u || type == 20u) {
        if (seat_read_u32(frame) < 15u) return 0;
        allow_cancel = frame[6] != 0u;
        min = seat_read_u32(frame + 7u);
        max = seat_read_u32(frame + 11u);
        candidates = seat_read_u32(frame + 15u);
        const uint64_t entry_size = type == 15u ? 14ull : 11ull;
        if (15ull + (uint64_t)candidates * entry_size != seat_read_u32(frame))
            return 0;
        if (type == 15u && min == 0u) allow_cancel = 1;
    } else { /* SELECT_SUM (23): optional count follows mandatory 18-byte entries */
        if (seat_read_u32(frame) < 23u) return 0;
        min = seat_read_u32(frame + 11u);
        max = seat_read_u32(frame + 15u);
        const uint32_t mandatory = seat_read_u32(frame + 19u);
        const uint64_t optional_count_at = 23ull + (uint64_t)mandatory * 18ull;
        if (optional_count_at + 4ull > (uint64_t)seat_read_u32(frame) + 4ull) return 0;
        candidates = seat_read_u32(frame + optional_count_at);
        if (optional_count_at + 4ull + (uint64_t)candidates * 18ull !=
            (uint64_t)seat_read_u32(frame) + 4ull) return 0;
    }
    if (candidates > sizeof selected) return 0;
    const int decoded = seat_decode_card_selection(data, len, candidates,
                                                   allow_cancel, selected,
                                                   sizeof selected, &chosen);
    if (decoded == 0) return 0;
    if (decoded == 2) return type != 23u;
    if (type == 15u)
        return chosen >= min && chosen <= max;
    if (type == 20u) {
        if (chosen > max) return 0;
        /* Tribute's min is total release value, not the number of cards.
         * The last byte of each 11-byte candidate is its release value. */
        uint32_t release_total = 0;
        for (uint32_t i = 0; i < candidates; ++i)
            if (selected[i]) release_total += frame[19u + i * 11u + 10u];
        return release_total >= min;
    }
    /* SELECT_SUM uses a more complex sum_param solver in the core. Here we
     * validate the exact response encoding, unique in-range indexes, and the
     * core's count bounds when max is nonzero; the core remains authoritative
     * for the actual sum equation. */
    return max == 0u || (chosen >= min && chosen <= max);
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
    /* Validate against the original native prompt. The display copy is
     * intentionally redacted (e.g. opponent release/counter/sum metadata);
     * using it here would reject otherwise-legal responses. This raw buffer is
     * private to the native host and is never exposed to GDScript. */
    const uint8_t *frame = host->prompt_raw_copy[seat];
    if (host->prompt_raw_copy_len[seat] < 5u) return OCG_SEAT_BAD_ARGUMENT;
    const uint32_t frame_len = seat_read_u32(frame);
    if (frame_len < 1u ||
        (uint64_t)frame_len + 4ull != host->prompt_raw_copy_len[seat])
        return OCG_SEAT_BAD_ARGUMENT;
    const uint8_t type = frame[4];
    if (!data || len == 0) return OCG_SEAT_BAD_ARGUMENT;

    switch (type) {
    case 10: case 11: /* battle/idle command packed i32 */
    case 142:          /* announce-card code i32 */
        return len == 4u ? OCG_SEAT_OK : OCG_SEAT_BAD_ARGUMENT;

    case 12: case 13: { /* effect-yes/no and yes/no: i32 boolean */
        if (len != 4u) return OCG_SEAT_BAD_ARGUMENT;
        const int32_t value = seat_read_i32((const uint8_t *)data);
        return (value == 0 || value == 1) ? OCG_SEAT_OK : OCG_SEAT_BAD_ARGUMENT;
    }

    case 14: case 143: { /* option/number: i32 index */
        if (len != 4u || frame_len < 3u) return OCG_SEAT_BAD_ARGUMENT;
        const uint32_t count = frame[6];
        if ((uint64_t)frame_len != 3ull + (uint64_t)count * 8ull)
            return OCG_SEAT_BAD_ARGUMENT;
        const int32_t value = seat_read_i32((const uint8_t *)data);
        return value >= 0 && (uint32_t)value < count
            ? OCG_SEAT_OK : OCG_SEAT_BAD_ARGUMENT;
    }

    case 132: { /* rock-paper-scissors: i32 in 1..3, or the core retries
                   (playerop.cpp:1114-1121). */
        if (len != 4u) return OCG_SEAT_BAD_ARGUMENT;
        const int32_t value = seat_read_i32((const uint8_t *)data);
        return (value >= 1 && value <= 3) ? OCG_SEAT_OK : OCG_SEAT_BAD_ARGUMENT;
    }

    case 15: case 20: case 23:
        return seat_answer_select_cards(frame, type, data, len)
            ? OCG_SEAT_OK : OCG_SEAT_BAD_ARGUMENT;

    case 16: { /* SELECT_CHAIN: i32 index, or -1 only when not forced */
        if (len != 4u || frame_len < 16u) return OCG_SEAT_BAD_ARGUMENT;
        const int32_t value = seat_read_i32((const uint8_t *)data);
        const uint8_t forced = frame[7];
        const uint32_t count = seat_read_u32(frame + 16u);
        if ((uint64_t)frame_len != 16ull + (uint64_t)count * 23ull)
            return OCG_SEAT_BAD_ARGUMENT;
        if (value == -1) return forced == 0u ? OCG_SEAT_OK : OCG_SEAT_BAD_ARGUMENT;
        return value >= 0 && (uint32_t)value < count
            ? OCG_SEAT_OK : OCG_SEAT_BAD_ARGUMENT;
    }

    case 18: case 24: { /* SELECT_PLACE / DISFIELD: count x (player,loc,seq) */
        if (frame_len != 7u) return OCG_SEAT_BAD_ARGUMENT;
        const uint32_t count = frame[6];
        if ((uint64_t)count * 3ull != len) return OCG_SEAT_BAD_ARGUMENT;
        const uint32_t forbidden = seat_read_u32(frame + 7u);
        uint32_t occupied = forbidden;
        const uint8_t prompt_player = frame[5];
        const uint8_t *bytes = (const uint8_t *)data;
        for (uint32_t i = 0; i < count; ++i) {
            const uint8_t selected_player = bytes[i * 3u];
            const uint8_t location = bytes[i * 3u + 1u];
            const uint8_t sequence = bytes[i * 3u + 2u];
            if (selected_player > 1u ||
                (location != 0x04u && location != 0x08u) ||
                sequence > (location == 0x04u ? 6u : 7u))
                return OCG_SEAT_BAD_ARGUMENT;
            const uint32_t shift = (location == 0x08u ? 8u : 0u) +
                                   (selected_player == prompt_player ? 0u : 16u);
            const uint32_t bit = 1u << (sequence + shift);
            if (occupied & bit) return OCG_SEAT_BAD_ARGUMENT;
            occupied |= bit;
        }
        return OCG_SEAT_OK;
    }

    case 19: { /* SELECT_POSITION: one permitted POS_* value as i32 */
        if (frame_len != 7u || len != 4u) return OCG_SEAT_BAD_ARGUMENT;
        const uint32_t value = seat_read_u32((const uint8_t *)data);
        const uint8_t allowed = frame[10];
        return (value == 0x01u || value == 0x02u ||
                value == 0x04u || value == 0x08u) &&
               (value & allowed) != 0u
            ? OCG_SEAT_OK : OCG_SEAT_BAD_ARGUMENT;
    }

    case 21: case 25: { /* SORT_CHAIN / SORT_CARD: -1 or a permutation */
        if (frame_len < 6u) return OCG_SEAT_BAD_ARGUMENT;
        const uint32_t count = seat_read_u32(frame + 6u);
        if ((uint64_t)frame_len != 6ull + (uint64_t)count * 13ull)
            return OCG_SEAT_BAD_ARGUMENT;
        if (len == 1u && ((const uint8_t *)data)[0] == 0xFFu)
            return OCG_SEAT_OK;
        /* The core reads each permutation entry as int8_t; valid non-negative
         * indexes are therefore 0..127. Larger candidate lists cannot be
         * represented by this response reader without wrapping into negatives. */
        if (count > 128u || len != count) return OCG_SEAT_BAD_ARGUMENT;
        /* Keep the first out-of-range slot addressable so the 129-card regression
         * fails on the explicit core-int8 limit, not on incidental stack OOB. */
        uint8_t seen[129] = {0};
        const uint8_t *bytes = (const uint8_t *)data;
        for (uint32_t i = 0; i < count; ++i) {
            const uint8_t index = bytes[i];
            if ((uint32_t)index >= count || seen[index]) return OCG_SEAT_BAD_ARGUMENT;
            seen[index] = 1u;
        }
        return OCG_SEAT_OK;
    }

    case 22: { /* SELECT_COUNTER: one signed int16 per candidate */
        if (frame_len < 10u) return OCG_SEAT_BAD_ARGUMENT;
        const uint32_t count = seat_read_u32(frame + 10u);
        const uint16_t required = seat_read_u16(frame + 8u);
        if ((uint64_t)frame_len != 10ull + (uint64_t)count * 9ull ||
            (uint64_t)count * 2ull != len) return OCG_SEAT_BAD_ARGUMENT;
        uint32_t total = 0;
        const uint8_t *answer = (const uint8_t *)data;
        for (uint32_t i = 0; i < count; ++i) {
            int16_t value = 0;
            memcpy(&value, answer + i * 2u, sizeof value);
            const uint16_t available = seat_read_u16(frame + 14u + i * 9u + 7u);
            if (value < 0 || (uint16_t)value > available)
                return OCG_SEAT_BAD_ARGUMENT;
            total += (uint16_t)value;
        }
        return total == required ? OCG_SEAT_OK : OCG_SEAT_BAD_ARGUMENT;
    }

    case 26: { /* SELECT_UNSELECT_CARD: -1, or {1, candidate index} */
        if (frame_len < 20u) return OCG_SEAT_BAD_ARGUMENT;
        if (len == 4u && seat_read_i32((const uint8_t *)data) == -1)
            return (frame[6] || frame[7]) ? OCG_SEAT_OK : OCG_SEAT_BAD_ARGUMENT;
        if (len != 8u || seat_read_i32((const uint8_t *)data) != 1)
            return OCG_SEAT_BAD_ARGUMENT;
        const uint32_t selectable = seat_read_u32(frame + 16u);
        const uint64_t unselect_count_at = 20ull + (uint64_t)selectable * 14ull;
        if (unselect_count_at + 4ull > (uint64_t)frame_len + 4ull)
            return OCG_SEAT_BAD_ARGUMENT;
        const uint32_t unselectable = seat_read_u32(frame + unselect_count_at);
        if (unselect_count_at + 4ull + (uint64_t)unselectable * 14ull !=
            (uint64_t)frame_len + 4ull) return OCG_SEAT_BAD_ARGUMENT;
        const uint32_t index = seat_read_u32((const uint8_t *)data + 4u);
        return index < selectable + unselectable
            ? OCG_SEAT_OK : OCG_SEAT_BAD_ARGUMENT;
    }

    case 140: { /* ANNOUNCE_RACE: u64 mask with exactly count allowed bits */
        if (frame_len != 11u || len != 8u) return OCG_SEAT_BAD_ARGUMENT;
        uint64_t selected = 0;
        memcpy(&selected, data, sizeof selected);
        const uint64_t available = (uint64_t)seat_read_u32(frame + 7u) |
                                   ((uint64_t)seat_read_u32(frame + 11u) << 32u);
        return (selected & ~available) == 0u &&
               seat_popcount64(selected) == frame[6]
            ? OCG_SEAT_OK : OCG_SEAT_BAD_ARGUMENT;
    }

    case 141: { /* ANNOUNCE_ATTRIB: u32 mask with exactly count allowed bits */
        if (frame_len != 7u || len != 4u) return OCG_SEAT_BAD_ARGUMENT;
        const uint32_t selected = seat_read_u32((const uint8_t *)data);
        const uint32_t available = seat_read_u32(frame + 7u);
        return (selected & ~available) == 0u &&
               seat_popcount32(selected) == frame[6]
            ? OCG_SEAT_OK : OCG_SEAT_BAD_ARGUMENT;
    }

    default:
        /* No response shape has been proved for this message family. */
        return OCG_SEAT_BAD_ARGUMENT;
    }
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
    if (!host || code <= 0 || code > OCG_SEAT_BAD_ARGUMENT) return 0;
    return host->refused[code];
}
