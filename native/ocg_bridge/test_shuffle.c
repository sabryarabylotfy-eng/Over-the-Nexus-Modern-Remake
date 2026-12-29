/* Unit tests for the deterministic deck shuffle. No core, no engine. */
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include "ocg_shuffle.h"

static void fill(uint32_t *cards, int count) {
    for (int i = 0; i < count; ++i) cards[i] = 1000u + (uint32_t)i;
}

static int same(const uint32_t *a, const uint32_t *b, int count) {
    return memcmp(a, b, sizeof(uint32_t) * (size_t)count) == 0;
}

static int is_permutation(const uint32_t *out, int count) {
    int seen[64] = {0};
    for (int i = 0; i < count; ++i) {
        int idx = (int)(out[i] - 1000u);
        if (idx < 0 || idx >= count || seen[idx]) return 0;
        seen[idx] = 1;
    }
    for (int i = 0; i < count; ++i) if (!seen[i]) return 0;
    return 1;
}

int main(void) {
    const int n = 40;
    uint32_t base[40], a[40], b[40], c[40], d[40];
    fill(base, n);

    memcpy(a, base, sizeof a); ocg_shuffle_deck(a, n, 11u, 0);
    memcpy(b, base, sizeof b); ocg_shuffle_deck(b, n, 11u, 0);
    memcpy(c, base, sizeof c); ocg_shuffle_deck(c, n, 22u, 0);
    memcpy(d, base, sizeof d); ocg_shuffle_deck(d, n, 11u, 1);

    assert(is_permutation(a, n));
    assert(same(a, b, n));            /* same seed and team: same hand */
    assert(!same(a, c, n));           /* different seed: different hand */
    assert(!same(a, d, n));           /* different team: different hand */
    assert(!same(a, base, n));        /* it actually reorders */

    /* Degenerate sizes are a no-op, not a crash. */
    uint32_t one[1] = {1000u};
    ocg_shuffle_deck(one, 1, 11u, 0);
    assert(one[0] == 1000u);
    ocg_shuffle_deck(NULL, 5, 11u, 0);

    /* A 40-card deck must not keep the list order at the top of the deck. */
    int same_prefix = 1;
    for (int i = 0; i < 5; ++i) if (a[i] != base[i]) same_prefix = 0;
    assert(!same_prefix);

    printf("SHUFFLE TESTS PASSED\n");
    return 0;
}
