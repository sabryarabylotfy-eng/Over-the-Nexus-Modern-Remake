#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include "ocgapi.h"
#include "ocgapi_constants.h"
#include "ocgapi_types.h"

typedef struct { uint32_t code, alias, type, level, attribute; uint64_t race;
    int32_t atk, def; uint32_t lscale, rscale, link; uint16_t setcode; } __attribute__((packed)) REC;

static REC* g_cards = NULL; static uint32_t g_n = 0;
static const char* SCRIPT_DIRS[] = {
    "/tmp/scripts/CardScripts-master/official/%s",
    "/tmp/scripts/CardScripts-master/%s",
    NULL };
static long script_hits = 0, script_miss = 0;
static char script_miss_name[256];

static int load_cards(void) {
    FILE* f = fopen("/tmp/cards/cards.bin", "rb");
    if (!f) return -1;
    char magic[4]; if (fread(magic,1,4,f)!=4) return -1;
    if (memcmp(magic,"OCGD",4)) return -1;
    if (fread(&g_n,4,1,f)!=1) return -1;
    g_cards = malloc((size_t)g_n * sizeof(REC));
    if (fread(g_cards, sizeof(REC), g_n, f) != g_n) return -1;
    fclose(f); return 0;
}
static REC* find_card(uint32_t code) {
    uint32_t lo = 0, hi = g_n;
    while (lo < hi) { uint32_t mid = (lo+hi)/2;
        if (g_cards[mid].code < code) lo = mid+1;
        else if (g_cards[mid].code > code) hi = mid;
        else return &g_cards[mid]; }
    return NULL;
}
static void card_reader(void* p, uint32_t code, OCG_CardData* d) {
    (void)p; memset(d, 0, sizeof(*d));
    REC* r = find_card(code);
    static uint16_t sc[2];
    if (!r) { d->code = code; d->type = 0; sc[0]=0; d->setcodes = sc; return; }
    d->code = r->code; d->alias = r->alias; d->type = r->type; d->level = r->level;
    d->attribute = r->attribute; d->race = r->race; d->attack = r->atk; d->defense = r->def;
    d->lscale = r->lscale; d->rscale = r->rscale; d->link_marker = r->link;
    sc[0] = r->setcode; sc[1] = 0; d->setcodes = sc;
}
static void card_reader_done(void* p, OCG_CardData* d) { (void)p; (void)d; }
static char* g_utility = NULL; static long g_utility_len = 0;
static void load_utility(void) {
    FILE* f = fopen("/tmp/scripts/CardScripts-master/utility.lua", "rb");
    if (!f) return;
    fseek(f,0,SEEK_END); g_utility_len = ftell(f); fseek(f,0,SEEK_SET);
    g_utility = malloc((size_t)g_utility_len);
    if (fread(g_utility,1,(size_t)g_utility_len,f) != (size_t)g_utility_len) { free(g_utility); g_utility=NULL; }
    fclose(f);
}
static int script_reader(void* p, OCG_Duel duel, const char* name) {
    (void)p;
    char path[1024]; FILE* f = NULL;
    for (int i = 0; SCRIPT_DIRS[i] && !f; i++) {
        snprintf(path, sizeof path, SCRIPT_DIRS[i], name);
        f = fopen(path, "rb");
    }
    if (getenv("DUEL_SCRIPT_LOG") && script_hits + script_miss < 25) fprintf(stderr, "script: %s %s\n", name, f ? "HIT" : "MISS");
    if (!f) { script_miss++; snprintf(script_miss_name, sizeof script_miss_name, "%s", name); fprintf(stderr, "MISS %s\n", name); return 0; }
    fseek(f,0,SEEK_END); long n = ftell(f); fseek(f,0,SEEK_SET);
    if (n <= 0) { fclose(f); return 0; }
    char* buf = malloc((size_t)n);
    if (fread(buf,1,(size_t)n,f) != (size_t)n) { free(buf); fclose(f); return 0; }
    fclose(f);
    int rc = OCG_LoadScript(duel, buf, (uint32_t)n, name);
    free(buf);
    if (rc) script_hits++; else { script_miss++; snprintf(script_miss_name, sizeof script_miss_name, "%s", name); }
    return rc;
}
static void on_log(void* p, const char* s, int t) { (void)p; (void)t; printf("LOG %s\n", s); }

/* ---- message helpers ---- */
static uint32_t rd32(const unsigned char* b, uint32_t o) { uint32_t v; memcpy(&v,b+o,4); return v; }
static uint64_t rd64(const unsigned char* b, uint32_t o) { uint64_t v; memcpy(&v,b+o,8); return v; }
static uint8_t  rd8 (const unsigned char* b, uint32_t o) { return b[o]; }

/* returns count of activate chains and their first card code; advances *off */
static uint32_t parse_chains(const unsigned char* m, uint32_t* off, uint32_t* first_code) {
    uint32_t n = rd32(m, *off); *off += 4;
    for (uint32_t i = 0; i < n; i++) {
        if (i == 0 && first_code) *first_code = rd32(m, *off);
        *off += 4 + 1 + 1 + 4 + 8 + 1;
    }
    return n;
}

int main(int argc, char** argv) {
    setvbuf(stdout, NULL, _IONBF, 0);
    if (load_cards() != 0) { printf("card db load failed\n"); return 1; }
    printf("cards loaded: %u\n", g_n);
    load_utility();
    printf("utility.lua: %ld bytes\n", g_utility_len);

    OCG_DuelOptions o; memset(&o, 0, sizeof(o));
    {
        unsigned long sd = (argc > 1) ? strtoul(argv[1], NULL, 10) : 11;
        o.seed[0]=sd; o.seed[1]=sd*7+1; o.seed[2]=sd*13+3; o.seed[3]=sd*29+5;
    }
    o.team1.startingLP=8000; o.team1.startingDrawCount=5; o.team1.drawCountPerTurn=1;
    o.team2.startingLP=8000; o.team2.startingDrawCount=5; o.team2.drawCountPerTurn=1;
    o.cardReader = card_reader; o.scriptReader = script_reader;
    o.logHandler = on_log; o.cardReaderDone = card_reader_done;

    OCG_Duel duel = NULL;
    if (OCG_CreateDuel(&duel, &o) != 0) { printf("create failed\n"); return 1; }
    {
        const char* pre[] = {"/tmp/scripts/CardScripts-master/constant.lua",
                             "/tmp/scripts/CardScripts-master/utility.lua"};
        const char* pnames[] = {"constant.lua", "utility.lua"};
        for (int i = 0; i < 2; i++) {
            FILE* f = fopen(pre[i], "rb");
            if (!f) { printf("cannot open %s\n", pre[i]); continue; }
            fseek(f,0,SEEK_END); long n = ftell(f); fseek(f,0,SEEK_SET);
            char* buf = malloc((size_t)n);
            if (fread(buf,1,(size_t)n,f) == (size_t)n) {
                int rc = OCG_LoadScript(duel, buf, (uint32_t)n, pnames[i]);
                printf("LoadScript %s: %ld bytes rc=%d\n", pnames[i], n, rc);
            }
            free(buf); fclose(f);
        }
    }

    uint32_t deck[] = {
        46986414,46986414,46986414,46986414,46986414,   /* Dark Magician */
        55144522,55144522,55144522,                      /* Pot of Greed */
        83764718,83764718,                               /* Monster Reborn */
        26202165,26202165,26202165,                      /* Sangan */
        54652250,54652250,                               /* Man-Eater Bug */
        89631139,89631139,89631139,89631139,89631139,    /* Blue-Eyes */
        46986414,46986414,46986414,46986414,46986414,
        55144522,55144522,
        26202165,26202165,26202165,
        54652250,54652250,54652250,
        89631139,89631139,89631139,
        46986414,46986414,46986414,
        55144522,55144522,55144522
    };
    uint32_t dn = sizeof(deck)/sizeof(deck[0]);
    printf("deck size: %u\n", dn);
    for (int team = 0; team < 2; team++)
        for (uint32_t seq = 0; seq < dn; seq++) {
            OCG_NewCardInfo i; memset(&i, 0, sizeof(i));
            i.team = (uint8_t)team; i.code = deck[seq]; i.con = (uint8_t)team;
            i.loc = LOCATION_DECK; i.seq = seq; i.pos = POS_FACEDOWN_DEFENSE;
            OCG_DuelNewCard(duel, &i);
        }
    OCG_StartDuel(duel);

    uint32_t last_type = 0, last_resp = 0;
    static long typecount[200];
    static uint32_t hist[8]; static int hist_i = 0; static int force_ep = 0; static int first_retry_done = 0; static uint32_t last_prompt = 0;
    long msgs=0, turns=0, phases=0, draws=0, idle=0, battle=0, retries=0, acts=0, summons=0, attacks=0;
    int ended = 0; uint8_t winner = 0, reason = 0;
    for (int step = 0; step < 200000 && !ended; step++) {
        OCG_DuelProcess(duel);
        uint32_t len = 0;
        unsigned char* b = (unsigned char*)OCG_DuelGetMessage(duel, &len);
        if (!b || !len) continue;
        uint32_t off = 0;
        while (off + 4 <= len) {
            uint32_t ml = rd32(b, off); off += 4;
            if (!ml || off + ml > len) break;
            const unsigned char* m = b + off; uint8_t t = m[0]; msgs++;
            last_type = t; if (t < 200) typecount[t]++;
            if (t == 1) {
                force_ep = 1;
                if (last_prompt == 11) { uint32_t v = 7u; OCG_DuelSetResponse(duel, &v, 4); }
                else if (last_prompt == 10) { uint32_t v = (0u<<16)|3u; OCG_DuelSetResponse(duel, &v, 4); }
                else if (last_prompt == 16) { int32_t r = -1; OCG_DuelSetResponse(duel, &r, 4); }
                else if (last_prompt == 15 || last_prompt == 20) { uint32_t r[3] = {0, 0, 0}; OCG_DuelSetResponse(duel, r, 12); }
                else if (last_prompt == 26) { int32_t r = -1; OCG_DuelSetResponse(duel, &r, 4); }
            }
            
            if (t==10||t==11||t==12||t==13||t==14||t==15||t==16||t==18||t==19||t==20||t==22||t==23||t==24||t==25||t==26) last_prompt = t;
            hist[hist_i++ & 7] = t;
            if (t == MSG_DRAW) draws++;
            else if (t == MSG_NEW_TURN) turns++;
            else if (t == MSG_NEW_PHASE) phases++;
            else if (t == MSG_WIN) { ended=1; winner=m[1]; reason=m[2]; }
            else if (t == MSG_SELECT_IDLECMD) {
                idle++;
                uint32_t o2 = 2; uint32_t cnt[5];
                for (int k = 0; k < 5; k++) { cnt[k] = rd32(m, o2); o2 += 4 + cnt[k] * ((k==2)?7u:10u); }
                uint32_t act = rd32(m, o2); o2 += 4 + act * 18u;
                uint8_t to_bp = (o2 < ml) ? m[o2] : 0;
                uint32_t v;
                if (force_ep)        { v = 7u; force_ep = 0; }
                else if (act > 0)         { v = 5u; acts++; }
                else if (cnt[0] > 0) { v = 0u; summons++; }
                else if (cnt[4] > 0) { v = (0u<<16)|4u; }
                else if (cnt[2] > 0) { v = (0u<<16)|3u; }
                else if (to_bp)      { v = (0u<<16)|6u; }
                else                 { v = (0u<<16)|7u; }
                OCG_DuelSetResponse(duel, &v, 4);
            }
            else if (t == MSG_SELECT_BATTLECMD) {
                battle++;
                uint32_t o2 = 2;
                uint32_t act = rd32(m, o2); o2 += 4 + act * 18u;
                uint32_t atk = rd32(m, o2); o2 += 4 + atk * 11u;
                uint8_t to_m2 = (o2 < ml) ? m[o2] : 0;
                uint32_t v;
                if (force_ep)     { v = (0u<<16)|3u; force_ep = 0; }
                else if (act > 0)      { v = 5u; }
                else if (atk > 0) { v = (0u<<16)|1u; attacks++; }
                else if (to_m2)   { v = (0u<<16)|2u; }
                else              { v = (0u<<16)|3u; }
                OCG_DuelSetResponse(duel, &v, 4);
            }
            else if (t == MSG_SELECT_CARD || t == MSG_SELECT_TRIBUTE) {
                uint32_t mn = rd32(m, 3), mx = rd32(m, 7), cntc = rd32(m, 11);
                
                uint32_t n = mn ? mn : (mx ? 1u : 0u);
                if (n > cntc) n = cntc;
                uint32_t resp[66]; resp[0] = 0; resp[1] = n;
                for (uint32_t i = 0; i < n; i++) resp[2+i] = i;
                OCG_DuelSetResponse(duel, resp, 4*(2+n));
            }
            else if (t == MSG_SELECT_UNSELECT_CARD) {
                uint32_t sc = rd32(m, 12);
                int32_t resp[2];
                if (sc > 0) { resp[0] = 0; resp[1] = 0; OCG_DuelSetResponse(duel, resp, 8); }
                else { resp[0] = -1; OCG_DuelSetResponse(duel, resp, 4); }
            }
            else if (t == MSG_SELECT_SUM) {
                uint32_t nmust = rd32(m, 15);
                uint32_t o2 = 19 + nmust * 14u;
                uint32_t nsel = rd32(m, o2);
                uint32_t n2 = (nsel > 0) ? 1u : 0u;
                uint32_t resp[66]; resp[0] = 0; resp[1] = n2; resp[2] = 0;
                OCG_DuelSetResponse(duel, resp, 4*(2+n2));
            }
            else if (t == MSG_SORT_CARD) {
                uint32_t n = rd32(m, 2);
                uint32_t resp[64];
                for (uint32_t i = 0; i < n && i < 64; i++) resp[i] = i;
                OCG_DuelSetResponse(duel, resp, 4*n);
            }
            else if (t == MSG_SELECT_CHAIN) {
                uint8_t forced = m[3];
                uint32_t n = rd32(m, 12);
                
                if (forced && n > 0) { int32_t r = 0; OCG_DuelSetResponse(duel, &r, 4); }
                else { int32_t r = -1; OCG_DuelSetResponse(duel, &r, 4); }
            }
            else if (t == MSG_SELECT_YESNO || t == MSG_SELECT_EFFECTYN) { uint32_t v = 0; OCG_DuelSetResponse(duel, &v, 4); }
            else if (t == MSG_SELECT_OPTION) { uint8_t v = 0; OCG_DuelSetResponse(duel, &v, 1); }
            else if (t == MSG_SELECT_POSITION) {
                uint8_t positions = m[6];
                uint32_t v = 0x1;
                if (positions & 0x1) v = 0x1; else if (positions & 0x4) v = 0x4;
                else if (positions & 0x8) v = 0x8; else v = 0x2;
                OCG_DuelSetResponse(duel, &v, 4);
            }
            else if (t == MSG_SELECT_PLACE) {
                uint8_t pl = m[1], cntp = m[2];
                uint32_t flag = rd32(m, 3);
                uint8_t resp[32]; int pt = 0;
                for (uint8_t k = 0; k < cntp && k < 10; k++) {
                    int found = 0;
                    for (int sq = 0; sq < 8 && !found; sq++) {
                        uint32_t bit = (1u << sq) << 8;
                        if (!(flag & bit)) { resp[pt]=pl; resp[pt+1]=0x08; resp[pt+2]=(uint8_t)sq; pt+=3; flag|=bit; found=1; }
                    }
                    for (int sq = 0; sq < 7 && !found; sq++) {
                        uint32_t bit = 1u << sq;
                        if (!(flag & bit)) { resp[pt]=pl; resp[pt+1]=0x04; resp[pt+2]=(uint8_t)sq; pt+=3; flag|=bit; found=1; }
                    }
                }
                
                OCG_DuelSetResponse(duel, resp, (uint32_t)pt);
            }
            else if (t == MSG_SELECT_COUNTER) { uint32_t resp[4] = {0, 1, 0, 0}; OCG_DuelSetResponse(duel, resp, 16); }
            else if (t == MSG_ANNOUNCE_RACE || t == MSG_ANNOUNCE_ATTRIB) { uint32_t v[2] = {1, 1}; OCG_DuelSetResponse(duel, v, 8); }
            else if (t == MSG_ANNOUNCE_NUMBER) { int32_t v = 0; OCG_DuelSetResponse(duel, &v, 4); }
            else if (t == MSG_ANNOUNCE_CARD) { uint32_t v = 0; OCG_DuelSetResponse(duel, &v, 4); }
            off += ml;
        }
    }
    for (int i = 0; i < 200; i++) if (typecount[i]) printf("  type %3d : %ld\n", i, typecount[i]);
    printf("\n=== RESULT ===\n");
    printf("messages=%ld turns=%ld phases=%ld draws=%ld idle=%ld battle=%ld activations=%ld summons=%ld attacks=%ld retries=%ld\n",
        msgs, turns, phases, draws, idle, battle, acts, summons, attacks, retries);
    printf("scripts loaded=%ld misses=%ld\n", script_hits, script_miss);
    if (ended) printf("WIN player=%u reason=%u\n", winner, reason);
    else printf("no winner (step cap)\n");
    OCG_DestroyDuel(duel);
    return 0;
}
