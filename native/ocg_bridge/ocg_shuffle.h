/* ocg_shuffle.h - deterministic deck shuffling for the bridge.
 *
 * The pinned core draws in insertion order: OCG_DuelNewCard appends to the
 * deck and Startup() draws straight off it, so a deck handed to the core in
 * list order produces the same opening hand for every seed. EDOPro shuffles
 * in its server before inserting; the bridge has no server, so it shuffles
 * here, before the cards reach the core.
 *
 * The generator is splitmix64 seeded from (seed, team). std::shuffle and
 * rand() are deliberately not used: their output differs between standard
 * libraries, and this project needs the same seed to give the same hand on
 * every machine and every compiler.
 */
#ifndef OCG_SHUFFLE_H
#define OCG_SHUFFLE_H

#include <stdint.h>

static inline uint64_t ocg_splitmix64(uint64_t *state) {
    uint64_t z = (*state += 0x9E3779B97F4A7C15ull);
    z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ull;
    z = (z ^ (z >> 27)) * 0x94D049BB133111EBull;
    return z ^ (z >> 31);
}

/* Fisher-Yates over cards[0..count). Deterministic for a given (seed, team). */
static inline void ocg_shuffle_deck(uint32_t *cards, int count, uint64_t seed, int team) {
    if (!cards || count < 2) return;
    uint64_t state = seed ^ (0xD1B54A32D192ED03ull * (uint64_t)(team + 1));
    for (int i = count - 1; i > 0; --i) {
        const uint64_t r = ocg_splitmix64(&state);
        const int j = (int)(r % (uint64_t)(i + 1));
        const uint32_t tmp = cards[i];
        cards[i] = cards[j];
        cards[j] = tmp;
    }
}

#endif
