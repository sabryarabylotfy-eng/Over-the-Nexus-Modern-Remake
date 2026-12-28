#include "ocg_bridge.h"
#include "ocgapi_constants.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct { uint32_t code, alias, type, level, attribute; uint64_t race;
    int32_t atk, def; uint32_t lscale, rscale, link; uint16_t setcode; } __attribute__((packed)) REC;
static REC *g_cards; static uint32_t g_n;
static REC *find_card(uint32_t code) {
    uint32_t lo = 0, hi = g_n;
    while (lo < hi) { uint32_t mid = (lo + hi) / 2;
        if (g_cards[mid].code < code) lo = mid + 1;
        else if (g_cards[mid].code > code) hi = mid; else return &g_cards[mid]; }
    return NULL;
}
static void lookup(void *user, uint32_t code, ocg_card *out) {
    (void)user; memset(out, 0, sizeof *out);
    REC *r = find_card(code);
    if (!r) { out->code = code; return; }
    out->code = r->code; out->alias = r->alias; out->type = r->type; out->level = r->level;
    out->attribute = r->attribute; out->race = r->race; out->atk = r->atk; out->def = r->def;
    out->lscale = r->lscale; out->rscale = r->rscale; out->link_marker = r->link;
    out->setcodes[0] = r->setcode;
}
static uint32_t rd32(const uint8_t *b, uint32_t o) { uint32_t v; memcpy(&v, b + o, 4); return v; }
static uint32_t deck[] = {
    46986414,46986414,46986414,46986414,46986414, 55144522,55144522,55144522,
    83764718,83764718, 26202165,26202165,26202165, 54652250,54652250,
    89631139,89631139,89631139,89631139,89631139, 46986414,46986414,46986414,46986414,46986414,
    55144522,55144522, 26202165,26202165,26202165, 54652250,54652250,54652250,
    89631139,89631139,89631139, 46986414,46986414,46986414, 55144522,55144522,55144522 };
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
    ocg_duel *d = ocg_duel_new(seed, getenv("OCG_SCRIPTS_DIR") ? getenv("OCG_SCRIPTS_DIR") : "/tmp/scripts/CardScripts-master", lookup, NULL);
    if (!d) { printf("duel create failed\n"); return 1; }
    int n = (int)(sizeof deck / sizeof deck[0]);
    int added0 = ocg_duel_add_deck(d, 0, deck, n);
    int added1 = ocg_duel_add_deck(d, 1, deck, n);
    if (added0 != n || added1 != n) {
        fprintf(stderr, "deck setup failed: %s (team0=%d team1=%d)\\n",
                ocg_duel_last_error(d), added0, added1);
        ocg_duel_free(d);
        free(g_cards);
        return 1;
    }
    ocg_duel_start(d);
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
            const uint8_t *m = buf + off; uint8_t t = m[0]; msgs++;
            if (t == MSG_NEW_TURN) turns++;
            else if (t == MSG_WIN) { ended = 1; winner = m[1]; reason = m[2]; }
            else if (t == MSG_RETRY) {
                retries++; force_ep = 1;
                if (last_prompt == MSG_SELECT_IDLECMD) { uint32_t v = 7u; ocg_duel_respond(d, &v, 4); }
                else if (last_prompt == MSG_SELECT_BATTLECMD) { uint32_t v = 3u; ocg_duel_respond(d, &v, 4); }
                else if (last_prompt == MSG_SELECT_CHAIN) { int32_t r = -1; ocg_duel_respond(d, &r, 4); }
                else if (last_prompt == MSG_SELECT_CARD || last_prompt == MSG_SELECT_TRIBUTE) { uint32_t r[2] = {0, 0}; ocg_duel_respond(d, r, 8); }
            }
            else if (t == MSG_SELECT_IDLECMD) {
                last_prompt = t; uint32_t o = 2, cnt[5];
                for (int k = 0; k < 5; k++) { cnt[k] = rd32(m, o); o += 4 + cnt[k] * ((k == 2) ? 7u : 10u); }
                uint32_t act = rd32(m, o); o += 4 + act * 19u;
                uint8_t to_bp = (o < ml) ? m[o] : 0; uint32_t v;
                if (force_ep) { v = 7u; force_ep = 0; }
                else if (act > 0) { v = 5u; acts++; }
                else if (cnt[0] > 0) { v = 0u; summons++; }
                else if (cnt[4] > 0) { v = (0u << 16) | 4u; }
                else if (cnt[2] > 0) { v = (0u << 16) | 3u; }
                else if (to_bp) { v = (0u << 16) | 6u; }
                else { v = (0u << 16) | 7u; }
                ocg_duel_respond(d, &v, 4);
            }
            else if (t == MSG_SELECT_BATTLECMD) {
                last_prompt = t; uint32_t o = 2;
                uint32_t act = rd32(m, o); o += 4 + act * 19u;
                uint32_t atk = rd32(m, o); o += 4 + atk * 8u;
                uint8_t to_m2 = (o < ml) ? m[o] : 0; uint32_t v;
                if (force_ep) { v = 3u; force_ep = 0; }
                else if (act > 0) { v = 5u; }
                else if (atk > 0) { v = 1u; attacks++; }
                else if (to_m2) { v = 2u; }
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
                if (forced && c > 0) { int32_t r = 0; ocg_duel_respond(d, &r, 4); }
                else { int32_t r = -1; ocg_duel_respond(d, &r, 4); }
            }
            else if (t == MSG_SELECT_PLACE) {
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
            else if (t == MSG_SELECT_SUM) {
                uint32_t nmust = rd32(m, 15); uint32_t o = 19 + nmust * 14u; uint32_t nsel = rd32(m, o);
                uint32_t k = (nsel > 0) ? 1u : 0u; uint32_t r[3] = {0, k, 0};
                ocg_duel_respond(d, r, 4 * (2 + k));
            }
            else if (t == MSG_SORT_CARD) {
                uint32_t c = rd32(m, 2); uint32_t r[64];
                for (uint32_t i = 0; i < c && i < 64; i++) r[i] = i;
                ocg_duel_respond(d, r, 4 * c);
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
    return ended ? 0 : 2;
}
