/* Host-bound seat authority (#83, slice 3). See ocg_seat.h for the rules. */
#include "ocg_seat.h"

#include <string.h>

/* splitmix64: the same generator the deck shuffle uses, so token derivation
 * needs no platform RNG and stays reproducible in tests. */
static uint64_t splitmix64(uint64_t *state) {
    uint64_t z = (*state += 0x9E3779B97F4A7C15ull);
    z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ull;
    z = (z ^ (z >> 27)) * 0x94D049BB133111EBull;
    return z ^ (z >> 31);
}

static void record_refusal(ocg_seat_host *host, int code, int seat) {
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
    uint64_t state = entropy;
    for (int seat = 0; seat < 2; seat++) {
        uint64_t token = splitmix64(&state);
        /* A zero token would read as "no token", and two equal tokens would
         * make one seat reachable with the other's authority. */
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
    if (host->prompt_id[seat] == 0) host->prompt_id[seat] = 1; /* never wrap to "none" */
    host->prompt_open[seat] = 1;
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

int ocg_seat_consume_answer(ocg_seat_host *host, uint64_t token,
                            uint32_t prompt_id) {
    if (!host) return OCG_SEAT_BAD_ARGUMENT;
    int seat = -1;
    int rc = ocg_seat_resolve(host, token, &seat);
    if (rc != OCG_SEAT_OK) {
        record_refusal(host, OCG_SEAT_BAD_TOKEN, -1);
        return OCG_SEAT_BAD_TOKEN;
    }
    if (!host->prompt_open[seat]) {
        if (host->last_answered[seat] != 0 && prompt_id == host->last_answered[seat]) {
            record_refusal(host, OCG_SEAT_ALREADY_ANSWERED, seat);
            return OCG_SEAT_ALREADY_ANSWERED;
        }
        record_refusal(host, OCG_SEAT_NO_PROMPT, seat);
        return OCG_SEAT_NO_PROMPT;
    }
    if (prompt_id != host->prompt_id[seat]) {
        /* An older id means the answer is late; a newer one means the caller is
         * guessing at ids. Both are refusals, not answers. */
        record_refusal(host, OCG_SEAT_STALE_PROMPT, seat);
        return OCG_SEAT_STALE_PROMPT;
    }
    host->prompt_open[seat] = 0;
    host->last_answered[seat] = prompt_id;
    return OCG_SEAT_OK;
}

uint32_t ocg_seat_refusals(const ocg_seat_host *host, int code) {
    if (!host || code <= 0 || code > OCG_SEAT_BAD_ARGUMENT) return 0;
    return host->refused[code];
}
