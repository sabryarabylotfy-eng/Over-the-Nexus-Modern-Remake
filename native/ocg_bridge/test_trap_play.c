/* A real duel in which the player seat sets Trap Hole from hand and activates
 * it on the opponent's summon, with every batch passed through the strict
 * per-seat view.
 *
 * The point is not the unit shapes: test_audience.c proves the filter accepts a
 * frame it is handed. This proves a duel that a person actually plays survives
 * the strict view. The player's Axe of Despair also puts MSG_EQUIP (93) into the
 * stream, which the filter refused before #163, so a regression there shows up
 * here as a refusal rather than as a dead seat in play.
 *
 * Needs OCG_CARDS_BIN and OCG_SCRIPTS_DIR, the same as test_bridge. */
#include "ocg_bridge.h"
#include "ocg_seat.h"
#include "ocg_audience.h"
#include "ocgapi_constants.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct { uint32_t code, alias, type, level, attribute; uint64_t race;
    int32_t atk, def; uint32_t lscale, rscale, link; uint16_t setcode; } __attribute__((packed)) REC;
typedef struct { int force_failure; int calls; int fail_after; } LOOKUP_STATE;
static REC *g_cards; static uint32_t g_n;
static REC *find_card(uint32_t code) {
    uint32_t lo = 0, hi = g_n;
    while (lo < hi) { uint32_t mid = (lo + hi) / 2;
        if (g_cards[mid].code < code) lo = mid + 1;
        else if (g_cards[mid].code > code) hi = mid; else return &g_cards[mid]; }
    return NULL;
}
static void lookup(void *user, uint32_t code, ocg_card *out) {
    LOOKUP_STATE *state = (LOOKUP_STATE *)user;
    memset(out, 0, sizeof *out);
    if (state) {
        state->calls++;
        if (state->force_failure || (state->fail_after > 0 && state->calls > state->fail_after)) return;
    }
    REC *r = find_card(code);
    if (!r) { out->code = code; return; }
    out->code = r->code; out->alias = r->alias; out->type = r->type; out->level = r->level;
    out->attribute = r->attribute; out->race = r->race; out->atk = r->atk; out->def = r->def;
    out->lscale = r->lscale; out->rscale = r->rscale; out->link_marker = r->link;
    out->setcodes[0] = r->setcode;
}
static uint32_t g_log_prompt;
static long type_count[256];
static long strict_refusals;
static long trap_prompts;
static void log_respond(ocg_duel *d, const void *data, uint32_t len) {
    int32_t v = 0;
    if (len >= 4) memcpy(&v, data, 4); else if (len >= 1) v = *(const uint8_t *)data;
    if (getenv("OCG_TRACE")) fprintf(stderr, "ANS t=%u v=%d len=%u\n", g_log_prompt, (int)v, len);
    ocg_duel_respond(d, data, len);
}
#define ocg_duel_respond log_respond

static uint32_t rd32(const uint8_t *b, uint32_t o) { uint32_t v; memcpy(&v, b + o, 4); return v; }
static uint32_t deck0[] = {
    4206964,4206964,4206964,
40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825,40619825
};





static uint32_t deck1[] = {
13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848,13039848
};

/* Idle and battle commands are only legal when the core offers them: it answers
   MSG_RETRY for an index it did not offer. Remember the last prompt's flags so a
   retry answers something the engine will accept. */
static uint8_t idle_to_bp, idle_to_ep;
static uint32_t idle_first = 0xff;
static uint8_t battle_to_m2, battle_to_ep;
static uint32_t battle_first = 0xff;
static uint8_t unselect_finishable;
static uint32_t sort_count;
/* The driver always takes the first legal action, so a game where a card hands
   the same monster back every turn can summon for ever. After this many idle
   commands in one turn it leaves the main phase instead. */
#define IDLE_STREAK_LIMIT 200u
static uint32_t idle_streak;

static uint32_t idle_retry_choice(void) {
    if (idle_to_ep) return 7u;
    if (idle_to_bp) return 6u;
    return idle_first != 0xff ? idle_first : 0u;
}

static uint32_t battle_retry_choice(void) {
    if (battle_to_ep) return 3u;
    if (battle_to_m2) return 2u;
    return battle_first != 0xff ? battle_first : 3u;
}


/* ---- host mode: same policy, driven only through the seat surface -------- */
static int host_send(ocg_seat_host *host, uint64_t token, uint32_t pid,
                     uint8_t type, const void *data, uint32_t len) {
    int32_t v = 0;
    if (len >= 4) memcpy(&v, data, 4); else if (len >= 1) v = *(const uint8_t *)data;
    if (getenv("OCG_TRACE")) fprintf(stderr, "ANS t=%u v=%d len=%u\n", type, (int)v, len);
    return ocg_duel_answer(host, token, pid, data, len);
}

static int host_answer(ocg_seat_host *host, uint64_t token, uint32_t pid,
                       const uint8_t *m, uint32_t ml) {
    const uint8_t t = m[0];
    if (t == 10) {
        uint32_t o = 2;
        uint32_t act = rd32(m, o); o += 4 + act * 19u;
        uint32_t atk = rd32(m, o); o += 4 + atk * 8u;
        uint8_t to_m2 = (o < ml) ? m[o] : 0;
        uint8_t to_ep = (o + 1 < ml) ? m[o + 1] : 0;
        uint32_t v = (act > 0) ? 5u : (atk > 0) ? 1u : (to_m2 ? 2u : 3u);
        if (act > 0) v = 5u;
        (void)to_ep;
        return host_send(host, token, pid, t, &v, 4);
    }
    if (t == 11) {
        uint32_t o = 2, cnt[5];
        for (int k = 0; k < 5; k++) { cnt[k] = rd32(m, o); o += 4 + cnt[k] * ((k == 2) ? 7u : 10u); }
        uint32_t act = rd32(m, o); o += 4 + act * 19u;
        uint8_t to_bp = (o < ml) ? m[o] : 0;
        uint8_t to_ep = (o + 1 < ml) ? m[o + 1] : 0;
        uint32_t v;
        if (act > 0) v = 5u;
        else if (cnt[0] > 0) v = 0u;
        else if (cnt[4] > 0) v = 4u;
        else if (cnt[2] > 0) v = 3u;
        else if (to_bp) v = 6u;
        else if (to_ep) v = 7u;
        else v = 0u;
        return host_send(host, token, pid, t, &v, 4);
    }
    if (t == 16) {
        uint8_t forced = m[3]; uint32_t c = rd32(m, 12);
        int32_t r = (forced && c > 0) ? 0 : -1;
        return host_send(host, token, pid, t, &r, 4);
    }
    if (t == 15 || t == 20) {
        uint32_t mn = rd32(m, 3), mx = rd32(m, 7), cntc = rd32(m, 11);
        uint32_t k = mn ? mn : (mx ? 1u : 0u);
        if (k > cntc) k = cntc;
        uint32_t resp[66]; resp[0] = 0; resp[1] = k;
        for (uint32_t i = 0; i < k; i++) resp[2 + i] = i;
        return host_send(host, token, pid, t, resp, 4 * (2 + k));
    }
    if (t == 26) {
        int32_t r[2]; r[0] = (m[2] || m[3]) ? -1 : 1; r[1] = 0;
        return host_send(host, token, pid, t, r, 8);
    }
    if (t == 21 || t == 25) {
        uint32_t c = rd32(m, 2); uint8_t r[64];
        if (c > 64u) c = 64u;
        for (uint32_t i = 0; i < c; i++) r[i] = (uint8_t)i;
        return host_send(host, token, pid, t, r, c);
    }
    if (t == 18 || t == 24) {
        uint8_t pl = m[1], cntp = m[2]; uint32_t flag = rd32(m, 3);
        uint8_t resp[32]; int pt = 0;
        for (uint8_t k = 0; k < cntp && k < 10; k++) {
            int found = 0;
            for (int sq = 0; sq < 8 && !found; sq++) {
                uint32_t bit = (1u << sq) << 8;
                if (!(flag & bit)) { resp[pt] = pl; resp[pt+1] = 0x08; resp[pt+2] = (uint8_t)sq; pt += 3; flag |= bit; found = 1; }
            }
            for (int sq = 0; sq < 7 && !found; sq++) {
                uint32_t bit = 1u << sq;
                if (!(flag & bit)) { resp[pt] = pl; resp[pt+1] = 0x04; resp[pt+2] = (uint8_t)sq; pt += 3; flag |= bit; found = 1; }
            }
        }
        return host_send(host, token, pid, t, resp, (uint32_t)pt);
    }
    if (t == 19) { uint8_t positions = m[6]; uint32_t v = 0x1;
        if (positions & 0x1) v = 0x1; else if (positions & 0x4) v = 0x4;
        else if (positions & 0x8) v = 0x8; else v = 0x2;
        return host_send(host, token, pid, t, &v, 4); }
    if (t == 12 || t == 13) { uint32_t v = 0; return host_send(host, token, pid, t, &v, 4); }
    if (t == 14) { uint8_t v = 0; return host_send(host, token, pid, t, &v, 1); }
    if (t == 23) { uint32_t nmust = rd32(m, 15); uint32_t o = 19 + nmust * 14u; uint32_t nsel = rd32(m, o);
        uint32_t k = (nsel > 0) ? 1u : 0u; uint32_t r[3] = {0, k, 0};
        return host_send(host, token, pid, t, r, 4 * (2 + k)); }
    if (t == 22) { uint32_t r[4] = {0, 1, 0, 0}; return host_send(host, token, pid, t, r, 16); }
    if (t == 140 || t == 141) { uint32_t r[2] = {1, 1}; return host_send(host, token, pid, t, r, 8); }
    if (t == 142 || t == 143) { uint32_t r = 0; return host_send(host, token, pid, t, &r, 4); }
    return 99;
}

static int host_answer_retry(ocg_seat_host *host, uint64_t token, uint32_t pid,
                             const uint8_t *m, uint32_t ml) {
    if (m[0] == 11) {
        uint32_t o = 2, cnt[5];
        for (int k = 0; k < 5; k++) { cnt[k] = rd32(m, o); o += 4 + cnt[k] * ((k == 2) ? 7u : 10u); }
        uint32_t act = rd32(m, o); o += 4 + act * 19u;
        uint8_t to_bp = (o < ml) ? m[o] : 0;
        uint8_t to_ep = (o + 1 < ml) ? m[o + 1] : 0;
        uint32_t v;
        if (to_ep) v = 7u;
        else if (to_bp) v = 6u;
        else if (act > 0) v = 5u;
        else if (cnt[0] > 0) v = 0u;
        else v = 7u;
        return host_send(host, token, pid, m[0], &v, 4);
    }
    if (m[0] == 10) {
        uint32_t o = 2;
        uint32_t act = rd32(m, o); o += 4 + act * 19u;
        uint32_t atk = rd32(m, o); o += 4 + atk * 8u;
        uint8_t to_m2 = (o < ml) ? m[o] : 0;
        uint8_t to_ep = (o + 1 < ml) ? m[o + 1] : 0;
        uint32_t v;
        if (to_ep) v = 3u;
        else if (to_m2) v = 2u;
        else if (atk > 0) v = 1u;
        else v = 3u;
        return host_send(host, token, pid, m[0], &v, 4);
    }
    return host_answer(host, token, pid, m, ml);
}

static int run_host_mode(ocg_duel *d, unsigned long seed) {
    ocg_seat_host host;
    if (ocg_seat_open(&host, seed ? seed : 1ull) != OCG_SEAT_OK) { printf("host open failed\n"); return 1; }
    if (ocg_seat_host_bind(&host, d) != OCG_SEAT_OK) { printf("host bind failed\n"); return 1; }
    static uint8_t probe[64]; uint32_t plen = 0, ppid = 0; uint8_t prtype = 0; int pretry = 0;
    if (ocg_duel_view(&host, 0x5EED1234ull, probe, sizeof probe, &plen, &prtype, &ppid, &pretry) != OCG_SEAT_BAD_TOKEN) {
        printf("forged token was accepted\n"); return 5;
    }
    static uint8_t view[1 << 16];
    long turns = 0, answered = 0, retries = 0;
    long seat0_opp = 0, seat0_own = 0;
    int ended = 0; uint8_t winner = 0;
    for (int step = 0; step < 200000 && !ended; step++) {
        int did = 0;
        for (int s = 0; s < 2 && !ended; s++) {
            uint32_t vlen = 0, pid = 0; uint8_t rtype = 0; int is_retry = 0;
            int rc = ocg_duel_view(&host, host.token[s], view, sizeof view, &vlen, &rtype, &pid, &is_retry);
            if (rc != OCG_SEAT_OK) { printf("view failed rc=%d type=%u\n", rc, rtype); return 3; }
            const uint8_t *pm = NULL; uint32_t pml = 0;
            uint32_t off = 0;
            while (off + 4 <= vlen) {
                uint32_t ml = rd32(view, off); off += 4;
                if (!ml || off + ml > vlen) break;
                const uint8_t *m = view + off;
                if (m[0] == 5) { ended = 1; winner = m[1]; }
                else if (m[0] == 40) turns++;
                else if (m[0] == 90 && s == 0) {
                    uint8_t owner = m[1]; uint32_t cnt = rd32(m, 2);
                    int any = 0;
                    for (uint32_t i = 0; i < cnt; i++) if (rd32(m, 6u + i * 8u)) any = 1;
                    if (owner == 0) { if (any) seat0_own++; } else { if (any) seat0_opp++; }
                }
                if ((m[0] >= 10 && m[0] <= 16) || (m[0] >= 18 && m[0] <= 26) || (m[0] >= 140 && m[0] <= 143)) { pm = m; pml = ml; }
                off += ml;
            }
            if (pm && getenv("OCG_TRACE")) fprintf(stderr, "SEEN seat=%d type=%u pid=%u retry=%d vlen=%u\n", s, pm[0], pid, is_retry, vlen);
            if (pid) {
                if (!pm) { printf("prompt id with no prompt frame\n"); return 6; }
                int r = is_retry ? host_answer_retry(&host, host.token[s], pid, pm, pml)
                                 : host_answer(&host, host.token[s], pid, pm, pml);
                if (r != OCG_SEAT_OK) { printf("answer refused rc=%d type=%u\n", r, pm[0]); return 4; }
                answered++;
                if (is_retry) retries++;
                did = 1;
            }
        }
        if (!did && !ended && turns == 0 && step > 2000) break;
    }
    printf("host mode: seed=%lu turns=%ld answered=%ld retries=%ld refused=%u forged=%u\n",
           seed, turns, answered, retries,
           ocg_seat_refusals(&host, OCG_SEAT_STALE_PROMPT) + ocg_seat_refusals(&host, OCG_SEAT_ALREADY_ANSWERED),
           ocg_seat_refusals(&host, OCG_SEAT_BAD_TOKEN));
    if (ended) printf("  WIN player=%u through the seat surface\n", winner);
    else printf("  no winner through the seat surface\n");
    printf("  seat0 view: own_draws_with_codes=%ld opponent_draws_with_codes=%ld\n", seat0_own, seat0_opp);
    if (seat0_opp != 0) { fprintf(stderr, "seat view leaked an opponent draw identity\n"); return 8; }
    if (seat0_own == 0) { fprintf(stderr, "seat view hid the owner's own draws; the test proves nothing\n"); return 9; }
    printf("  types: 96=%ld 93=%ld 75=%ld 76=%ld | strict_refusals=%ld | trap_prompts=%ld\n",
           type_count[96], type_count[93], type_count[75], type_count[76], strict_refusals, trap_prompts);
    return ended ? 0 : 2;
}

int main(int argc, char **argv) {
    unsigned long seed = (argc > 1) ? strtoul(argv[1], NULL, 10) : 11;
    const char *cards_path = getenv("OCG_CARDS_BIN");
    if (!cards_path) cards_path = "/tmp/cards/cards.bin";
    FILE *f = fopen(cards_path, "rb");
    if (!f) { printf("no cards.bin\n"); return 1; }
    char magic[4];
    if (fread(magic, 1, 4, f) != 4 || memcmp(magic, "OCGD", 4)) return 1;
    if (fread(&g_n, 4, 1, f) != 1) return 1;
    g_cards = malloc((size_t)g_n * sizeof(REC));
    if (fread(g_cards, sizeof(REC), g_n, f) != g_n) return 1;
    fclose(f);
    LOOKUP_STATE lookup_state = {0, 0, 0};
    ocg_duel *d = ocg_duel_new(seed, getenv("OCG_SCRIPTS_DIR") ? getenv("OCG_SCRIPTS_DIR") : "/tmp/scripts/CardScripts-master", lookup, &lookup_state);
    if (!d) { printf("duel create failed\n"); return 1; }
    int n = (int)(sizeof deck0 / sizeof deck0[0]);
    int n1 = (int)(sizeof deck1 / sizeof deck1[0]);
    int added0 = ocg_duel_add_deck(d, 0, deck0, n);
    int added1 = ocg_duel_add_deck(d, 1, deck1, n1);
    if (added0 != n || added1 != n1) {
        fprintf(stderr, "deck setup failed: %s (team0=%d team1=%d)\\n",
                ocg_duel_last_error(d), added0, added1);
        ocg_duel_free(d);
        free(g_cards);
        return 1;
    }
    if (getenv("OCG_TEST_FORCE_CARD_LOOKUP_FAILURE")) {
        /* add_deck validates 42 cards for each seat before the core receives
           the cards. Fail on the first subsequent callback, whether it occurs
           during NewCard, start, or process. */
        lookup_state.force_failure = 1;
        int injected = ocg_duel_test_force_lookup_failure(d, deck0[0]);
        ocg_duel_start(d);
        uint32_t failed_len = 0;
        const uint8_t *failed_buf = ocg_duel_process(d, &failed_len);
        const char *fatal = ocg_duel_last_error(d);
        int ok = injected && failed_buf == NULL && failed_len == 0 &&
                 strstr(fatal, "fatal card lookup failure") != NULL;
        uint32_t query_len = 0;
        const uint8_t *query = ocg_duel_query_location(d, 0, 0, LOCATION_DECK, 1, &query_len);
        ok = ok && query == NULL && query_len == 0 &&
             strstr(ocg_duel_last_error(d), "fatal card lookup failure") != NULL;
        printf("fatal_lookup_latch=%s error=%s\\n", ok ? "PASS" : "FAIL", fatal);
        ocg_duel_free(d);
        free(g_cards);
        return ok ? 0 : 3;
    }
    ocg_duel_start(d);
    if (argc > 2 && strcmp(argv[2], "host") == 0) {
        int rc = run_host_mode(d, seed);
        ocg_duel_free(d);
        free(g_cards);
        return rc;
    }
    long msgs = 0, turns = 0, acts = 0, summons = 0, attacks = 0, retries = 0;
    long own_draws_with_codes = 0, opponent_draws = 0, opponent_draws_with_codes = 0;
    int ended = 0, force_ep = 0; uint8_t winner = 0, reason = 0; uint32_t last_prompt = 0;
    for (int step = 0; step < 200000 && !ended; step++) {
        uint32_t len = 0;
        const uint8_t *buf = ocg_duel_process(d, &len);
        if (!buf || !len) {
            if (ocg_duel_last_error(d)[0]) break;
            continue;
        }
        {
            static uint8_t viewbuf[1 << 16];
            uint32_t vlen = 0; uint8_t refused_type = 0;
            uint32_t o2 = 0;
            while (o2 + 4u <= len) {
                uint32_t ml = rd32(buf, o2); o2 += 4u;
                if (!ml || o2 + ml > len) break;
                type_count[buf[o2]]++;
                o2 += ml;
            }
            for (int seat = 0; seat < 2; ++seat) {
                if (ocg_duel_view_batch(buf, len, seat, viewbuf, sizeof viewbuf, &vlen, &refused_type) != OCG_AUDIENCE_OK) {
                    printf("STRICT VIEW REFUSED type=%u seat=%d\n", refused_type, seat);
                    strict_refusals++;
                }
            }
        }
        /* #83 audience filter, checked against the engine's own bytes: every
           real batch must parse, keep its length, and hide the opponent's
           drawn codes while keeping ours. Layout drift shows up here. */
        {
            static uint8_t filtered[1 << 16];
            uint32_t flen = 0, unknown = 0;
            if (ocg_duel_filter_batch(buf, len, 0, filtered, sizeof filtered, &flen, &unknown) != OCG_AUDIENCE_OK) {
                fprintf(stderr, "audience filter rejected a real batch (len=%u)\n", len);
                {
                    uint32_t o = 0; int idx = 0;
                    while (o + 4 <= len && idx < 12) {
                        uint32_t ml = rd32(buf, o); o += 4;
                        if (!ml || o + ml > len) { fprintf(stderr, "  frame %d: bad length %u\n", idx, ml); break; }
                        const uint8_t *m = buf + o;
                        fprintf(stderr, "  frame %d: type=%u len=%u hex=", idx, m[0], ml);
                        for (uint32_t b = 0; b < ml && b < 40u; ++b) fprintf(stderr, "%02x", m[b]);
                        fprintf(stderr, "\n");
                        o += ml; idx++;
                    }
                }
                ocg_duel_free(d); free(g_cards); return 1;
            }
            if (flen != len) {
                fprintf(stderr, "audience filter changed the batch length (%u -> %u)\n", len, flen);
                ocg_duel_free(d); free(g_cards); return 1;
            }
            uint32_t foff = 0;
            while (foff + 4 <= flen) {
                uint32_t ml2 = rd32(filtered, foff); foff += 4;
                if (!ml2 || foff + ml2 > flen) break;
                const uint8_t *mm = filtered + foff;
                if (mm[0] == MSG_DRAW && ml2 >= 6) {
                    uint8_t owner = mm[1];
                    uint32_t cnt = rd32(mm, 2);
                    int any_nonzero = 0;
                    for (uint32_t i = 0; i < cnt && 6u + i * 8u + 4u <= ml2; ++i)
                        if (rd32(mm, 6u + i * 8u)) any_nonzero = 1;
                    if (owner == 0) { if (any_nonzero) own_draws_with_codes++; }
                    else { opponent_draws++; if (any_nonzero) opponent_draws_with_codes++; }
                }
                foff += ml2;
            }
        }

        uint32_t off = 0;
        while (off + 4 <= len) {
            uint32_t ml = rd32(buf, off); off += 4;
            if (!ml || off + ml > len) break;
            const uint8_t *m = buf + off; uint8_t t = m[0]; msgs++; g_log_prompt = t;
            if (t == MSG_NEW_TURN) { turns++; idle_streak = 0; }
            else if (t == MSG_WIN) { ended = 1; winner = m[1]; reason = m[2]; }
            else if (t == MSG_RETRY) {
                retries++; force_ep = 1;
                if (last_prompt == MSG_SELECT_IDLECMD) { uint32_t v = idle_retry_choice(); ocg_duel_respond(d, &v, 4); }
                else if (last_prompt == MSG_SELECT_BATTLECMD) { uint32_t v = battle_retry_choice(); ocg_duel_respond(d, &v, 4); }
                else if (last_prompt == MSG_SELECT_CHAIN) { int32_t r = -1; ocg_duel_respond(d, &r, 4); }
                else if (last_prompt == MSG_SELECT_CARD || last_prompt == MSG_SELECT_TRIBUTE) { uint32_t r[2] = {0, 0}; ocg_duel_respond(d, r, 8); }
                else if (last_prompt == MSG_SELECT_UNSELECT_CARD) {
                    int32_t r[2]; r[0] = unselect_finishable ? -1 : 1; r[1] = 0;
                    ocg_duel_respond(d, r, 8);
                }
                else if (last_prompt == MSG_SORT_CHAIN || last_prompt == MSG_SORT_CARD) {
                    uint8_t r[64];
                    for (uint32_t i = 0; i < sort_count && i < 64u; i++) r[i] = (uint8_t)i;
                    ocg_duel_respond(d, r, sort_count);
                }
            }
            else if (t == MSG_SELECT_IDLECMD) {
                last_prompt = t; uint32_t o = 2, cnt[5];
                for (int k = 0; k < 5; k++) { cnt[k] = rd32(m, o); o += 4 + cnt[k] * ((k == 2) ? 7u : 10u); }
                const uint32_t list4 = 2u + 4u + cnt[0] * 10u + 4u + cnt[1] * 10u + 4u + cnt[2] * 7u + 4u + cnt[3] * 10u;
                int32_t set_trap = -1;
                for (uint32_t i = 0; i < cnt[4]; ++i) {
                    uint32_t e = list4 + i * 10u;
                    if (e + 4u > ml) break;
                    if (rd32(m, e) == 4206964u) { set_trap = (int32_t)i; break; }
                }
                uint32_t act = rd32(m, o); o += 4 + act * 19u;
                uint8_t to_bp = (o < ml) ? m[o] : 0;
                uint8_t to_ep = (o + 1 < ml) ? m[o + 1] : 0;
                idle_to_bp = to_bp; idle_to_ep = to_ep;
                if (act > 0) idle_first = 5u;
                else if (cnt[0] > 0) idle_first = 0u;
                else if (cnt[1] > 0) idle_first = 1u;
                else if (cnt[2] > 0) idle_first = 2u;
                else if (cnt[3] > 0) idle_first = 3u;
                else if (cnt[4] > 0) idle_first = 4u;
                else idle_first = 0xff;
                uint32_t v;
                idle_streak++;
                if (idle_streak > IDLE_STREAK_LIMIT) {
                    v = to_ep ? 7u : (to_bp ? 6u : (idle_first != 0xff ? idle_first : 0u));
                    if (to_ep || to_bp) idle_streak = 0;
                }
                else if (force_ep) { v = idle_retry_choice(); force_ep = 0; }
                else if (m[1] == 0 && set_trap >= 0) { v = ((uint32_t)set_trap << 16) | 4u; }
                else if (m[1] == 0 && cnt[4] > 0) { v = 4u; }
                else if (act > 0) { v = 5u; acts++; }
                else if (cnt[0] > 0) { v = 0u; summons++; }
                else if (cnt[4] > 0) { v = (0u << 16) | 4u; }
                else if (cnt[2] > 0) { v = (0u << 16) | 3u; }
                else if (to_bp) { v = (0u << 16) | 6u; }
                else if (to_ep) { v = (0u << 16) | 7u; }
                else { v = 0u; }
                ocg_duel_respond(d, &v, 4);
            }
            else if (t == MSG_SELECT_BATTLECMD) {
                last_prompt = t; uint32_t o = 2;
                uint32_t act = rd32(m, o); o += 4 + act * 19u;
                uint32_t atk = rd32(m, o); o += 4 + atk * 8u;
                uint8_t to_m2 = (o < ml) ? m[o] : 0;
                uint8_t to_ep = (o + 1 < ml) ? m[o + 1] : 0;
                battle_to_m2 = to_m2; battle_to_ep = to_ep;
                if (act > 0) battle_first = 0u;
                else if (atk > 0) battle_first = 1u;
                else battle_first = 0xff;
                uint32_t v;
                if (force_ep) { v = battle_retry_choice(); force_ep = 0; }
                else if (act > 0) { v = 0u; acts++; }
                else if (atk > 0) { v = 1u; attacks++; }
                else if (to_m2) { v = 2u; }
                else if (to_ep) { v = 3u; }
                else { v = 3u; }
                ocg_duel_respond(d, &v, 4);
            }
            else if (t == MSG_SELECT_CARD || t == MSG_SELECT_TRIBUTE) {
                last_prompt = t;
                uint32_t mn = rd32(m, 3), mx = rd32(m, 7), cntc = rd32(m, 11);
                uint32_t k = mn ? mn : (mx ? 1u : 0u);
                if (k > cntc) k = cntc;
                uint32_t resp[66]; resp[0] = 0; resp[1] = k;
                for (uint32_t i = 0; i < k; i++) resp[2 + i] = i;
                ocg_duel_respond(d, resp, 4 * (2 + k));
            }
            else if (t == MSG_SELECT_CHAIN) {
                last_prompt = t;
                uint8_t forced = m[3]; uint32_t c = rd32(m, 12);
                int32_t r = -1;
                for (uint32_t i = 0; i < c; ++i) {
                    uint32_t base = 16u + i * 23u;
                    if (base + 4u > ml) break;
                    if (rd32(m, base) == 4206964u) { r = (int32_t)i; trap_prompts++; break; }
                }
                if (r < 0 && forced && c > 0) r = 0;
                ocg_duel_respond(d, &r, 4);
            }
            else if (t == MSG_SELECT_PLACE || t == MSG_SELECT_DISFIELD) {
                uint8_t pl = m[1], cntp = m[2]; uint32_t flag = rd32(m, 3);
                uint8_t resp[32]; int pt = 0;
                for (uint8_t k = 0; k < cntp && k < 10; k++) {
                    int found = 0;
                    for (int sq = 0; sq < 8 && !found; sq++) {
                        uint32_t bit = (1u << sq) << 8;
                        if (!(flag & bit)) { resp[pt] = pl; resp[pt+1] = 0x08; resp[pt+2] = (uint8_t)sq; pt += 3; flag |= bit; found = 1; }
                    }
                    for (int sq = 0; sq < 7 && !found; sq++) {
                        uint32_t bit = 1u << sq;
                        if (!(flag & bit)) { resp[pt] = pl; resp[pt+1] = 0x04; resp[pt+2] = (uint8_t)sq; pt += 3; flag |= bit; found = 1; }
                    }
                }
                ocg_duel_respond(d, resp, (uint32_t)pt);
            }
            else if (t == MSG_SELECT_POSITION) {
                uint8_t positions = m[6]; uint32_t v = 0x1;
                if (positions & 0x1) v = 0x1; else if (positions & 0x4) v = 0x4;
                else if (positions & 0x8) v = 0x8; else v = 0x2;
                ocg_duel_respond(d, &v, 4);
            }
            else if (t == MSG_SELECT_YESNO || t == MSG_SELECT_EFFECTYN) { uint32_t v = 0; ocg_duel_respond(d, &v, 4); }
            else if (t == MSG_SELECT_OPTION) { uint8_t v = 0; ocg_duel_respond(d, &v, 1); }
            else if (t == MSG_SELECT_UNSELECT_CARD) {
                /* u8 player, u8 finishable, u8 cancelable, u32 min, u32 max, then the two lists.
                   Response: int32 -1 to finish, or int32 1 followed by the chosen index. */
                last_prompt = t;
                unselect_finishable = (uint8_t)((m[2] || m[3]) ? 1 : 0);
                int32_t r[2]; r[0] = unselect_finishable ? -1 : 1; r[1] = 0;
                ocg_duel_respond(d, r, 8);
            }
            else if (t == MSG_SELECT_SUM) {
                uint32_t nmust = rd32(m, 15); uint32_t o = 19 + nmust * 14u; uint32_t nsel = rd32(m, o);
                uint32_t k = (nsel > 0) ? 1u : 0u; uint32_t r[3] = {0, k, 0};
                ocg_duel_respond(d, r, 4 * (2 + k));
            }
            else if (t == MSG_SORT_CHAIN || t == MSG_SORT_CARD) {
                /* The core reads one int8 per card: returns.at<int8_t>(i). */
                last_prompt = t;
                uint32_t c = rd32(m, 2); uint8_t r[64];
                if (c > 64u) c = 64u;
                sort_count = c;
                for (uint32_t i = 0; i < c; i++) r[i] = (uint8_t)i;
                ocg_duel_respond(d, r, c);
            }
            else if (t == MSG_SELECT_COUNTER) { uint32_t r[4] = {0, 1, 0, 0}; ocg_duel_respond(d, r, 16); }
            else if (t == MSG_ANNOUNCE_RACE || t == MSG_ANNOUNCE_ATTRIB) { uint32_t r[2] = {1, 1}; ocg_duel_respond(d, r, 8); }
            else if (t == MSG_ANNOUNCE_NUMBER || t == MSG_ANNOUNCE_CARD) { uint32_t r = 0; ocg_duel_respond(d, &r, 4); }
            off += ml;
        }
    }
    printf("seed=%lu messages=%ld turns=%ld activations=%ld summons=%ld attacks=%ld retries=%ld script_misses=%d\n",
           seed, msgs, turns, acts, summons, attacks, retries, ocg_duel_script_misses(d));
    if (ended) printf("  WIN player=%u reason=%u\n", winner, reason);
    else printf("  no winner\n");
    if (ocg_duel_last_error(d)[0]) printf("  last_error=%s\n", ocg_duel_last_error(d));
    printf("  audience: own_draws_with_codes=%ld opponent_draws=%ld opponent_draws_with_codes=%ld\n",
           own_draws_with_codes, opponent_draws, opponent_draws_with_codes);
    ocg_duel_free(d);
    if (opponent_draws_with_codes != 0) {
        fprintf(stderr, "audience filter leaked %ld opponent draw identities\n", opponent_draws_with_codes);
        return 3;
    }
    if (opponent_draws > 0 && own_draws_with_codes == 0) {
        fprintf(stderr, "audience filter redacted the owner's own draws as well; the test proves nothing\n");
        return 4;
    }
    printf("  types: 96=%ld 93=%ld 75=%ld 76=%ld | strict_refusals=%ld\n",
           type_count[96], type_count[93], type_count[75], type_count[76], strict_refusals);
    { int shown = 0; for (int t = 0; t < 256 && shown < 14; ++t) if (type_count[t]) { printf("  type %d x%ld\n", t, type_count[t]); shown++; } }
    printf("TRAP PLAY: ended=%d winner=%u trap_prompts=%ld equip_frames=%ld strict_refusals=%ld\n",
           ended, winner, trap_prompts, type_count[93], strict_refusals);
    if (!ended) { fprintf(stderr, "the duel did not reach a result\n"); return 2; }
    if (trap_prompts == 0) { fprintf(stderr, "Trap Hole was never offered for activation\n"); return 4; }
    if (type_count[93] == 0) { fprintf(stderr, "no MSG_EQUIP in the stream; the duel proves nothing about 93\n"); return 5; }
    if (strict_refusals != 0) { fprintf(stderr, "the strict view refused %ld real frame(s)\n", strict_refusals); return 6; }
    printf("TRAP PLAY TESTS PASSED\n");
    return 0;
}
