#include "ocg_bridge.h"
#include "ocgapi.h"
#include "ocgapi_types.h"
#include "ocgapi_constants.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

struct ocg_duel {
    OCG_Duel duel;
    uint64_t seed;
    char scripts_dir[1024];
    ocg_card_lookup lookup;
    void *user;
    uint16_t setcodes[8];
    int script_misses;
    char last_error[1200];
};

static int read_file(const char *path, char **out, long *out_len) {
    FILE *f = fopen(path, "rb");
    if (!f) return 0;
    if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return 0; }
    long n = ftell(f);
    if (n <= 0) { fclose(f); return 0; }
    if (fseek(f, 0, SEEK_SET) != 0) { fclose(f); return 0; }
    char *buf = (char *)malloc((size_t)n);
    if (!buf) { fclose(f); return 0; }
    size_t got = fread(buf, 1, (size_t)n, f);
    fclose(f);
    if ((long)got != n) { free(buf); return 0; }
    *out = buf;
    *out_len = n;
    return 1;
}

static int join_path(char *dst, size_t cap, const char *dir, const char *name) {
    int n = snprintf(dst, cap, "%s/%s", dir, name);
    return (n > 0 && (size_t)n < cap) ? 1 : 0;
}

static int load_into_core(ocg_duel *d, const char *path, const char *name) {
    char *buf = NULL;
    long len = 0;
    if (!read_file(path, &buf, &len)) return 0;
    int rc = OCG_LoadScript(d->duel, buf, (uint32_t)len, name);
    free(buf);
    return rc;
}

static int script_reader(void *payload, OCG_Duel duel, const char *name) {
    ocg_duel *d = (ocg_duel *)payload;
    char path[1400];
    char *buf = NULL;
    long len = 0;

    if (join_path(path, sizeof path, d->scripts_dir, name) && read_file(path, &buf, &len)) {
        int rc = OCG_LoadScript(duel, buf, (uint32_t)len, name);
        free(buf);
        if (rc) return rc;
        snprintf(d->last_error, sizeof d->last_error, "script failed to load: %s", name);
        return 0;
    }
    if (join_path(path, sizeof path, d->scripts_dir, "official") && join_path(path, sizeof path, d->scripts_dir, "")) { /* no-op guard */ }
    {
        char sub[1400];
        if (snprintf(sub, sizeof sub, "%s/official/%s", d->scripts_dir, name) > 0 &&
            read_file(sub, &buf, &len)) {
            int rc = OCG_LoadScript(duel, buf, (uint32_t)len, name);
            free(buf);
            if (rc) return rc;
            snprintf(d->last_error, sizeof d->last_error, "script failed to load: %s", name);
            return 0;
        }
    }
    /* A missing script is normal for vanilla cards and for the temp card. */
    d->script_misses++;
    return 0;
}

static void card_reader(void *payload, uint32_t code, OCG_CardData *out) {
    ocg_duel *d = (ocg_duel *)payload;
    memset(out, 0, sizeof *out);
    ocg_card c;
    memset(&c, 0, sizeof c);
    d->lookup(d->user, code, &c);
    out->code = code;
    out->alias = c.alias;
    out->type = c.type;
    out->level = c.level;
    out->attribute = c.attribute;
    out->race = c.race;
    out->attack = c.atk;
    out->defense = c.def;
    out->lscale = c.lscale;
    out->rscale = c.rscale;
    out->link_marker = c.link_marker;
    memcpy(d->setcodes, c.setcodes, sizeof d->setcodes);
    d->setcodes[7] = 0;
    out->setcodes = d->setcodes;
}

static void card_reader_done(void *payload, OCG_CardData *data) {
    (void)payload; (void)data;
}

static void log_handler(void *payload, const char *message, int type) {
    ocg_duel *d = (ocg_duel *)payload;
    if (type != 0 && message) {
        snprintf(d->last_error, sizeof d->last_error, "%s", message);
    }
}

ocg_duel *ocg_duel_new(uint64_t seed, const char *scripts_dir,
                       ocg_card_lookup lookup, void *user) {
    if (!lookup || !scripts_dir) return NULL;
    ocg_duel *d = (ocg_duel *)calloc(1, sizeof *d);
    if (!d) return NULL;
    d->seed = seed;
    d->lookup = lookup;
    d->user = user;
    snprintf(d->scripts_dir, sizeof d->scripts_dir, "%s", scripts_dir);

    OCG_DuelOptions o;
    memset(&o, 0, sizeof o);
    o.seed[0] = seed;
    o.seed[1] = seed * 6364136223846793005ull + 1442695040888963407ull;
    o.seed[2] = seed * 2862933555777941757ull + 3037000493ull;
    o.seed[3] = seed * 3202034522624059733ull + 1ull;
    o.team1.startingLP = 8000; o.team1.startingDrawCount = 5; o.team1.drawCountPerTurn = 1;
    o.team2.startingLP = 8000; o.team2.startingDrawCount = 5; o.team2.drawCountPerTurn = 1;
    o.cardReader = card_reader;
    o.payload1 = d;
    o.scriptReader = script_reader;
    o.payload2 = d;
    o.logHandler = log_handler;
    o.payload3 = d;
    o.cardReaderDone = card_reader_done;
    o.payload4 = d;

    if (OCG_CreateDuel(&d->duel, &o) != 0) {
        snprintf(d->last_error, sizeof d->last_error, "OCG_CreateDuel failed");
        free(d);
        return NULL;
    }

    char path[1400];
    const char *pre[] = { "constant.lua", "utility.lua" };
    for (int i = 0; i < 2; i++) {
        if (!join_path(path, sizeof path, d->scripts_dir, pre[i]) ||
            !load_into_core(d, path, pre[i])) {
            snprintf(d->last_error, sizeof d->last_error, "missing %s in %s", pre[i], d->scripts_dir);
            OCG_DestroyDuel(d->duel);
            free(d);
            return NULL;
        }
    }
    return d;
}

void ocg_duel_free(ocg_duel *d) {
    if (!d) return;
    if (d->duel) OCG_DestroyDuel(d->duel);
    free(d);
}

int ocg_duel_add_deck(ocg_duel *d, int team, const uint32_t *cards, int count) {
    if (!d || !cards || team < 0 || team > 1) return 0;
    for (int i = 0; i < count; i++) {
        OCG_NewCardInfo info;
        memset(&info, 0, sizeof info);
        info.team = (uint8_t)team;
        info.duelist = 0; /* original owner within the team */
        info.code = cards[i];
        info.con = (uint8_t)team;
        info.loc = LOCATION_DECK;
        info.seq = (uint32_t)i;
        info.pos = POS_FACEDOWN_DEFENSE;
        OCG_DuelNewCard(d->duel, &info);
    }
    return count;
}

void ocg_duel_start(ocg_duel *d) {
    if (d && d->duel) OCG_StartDuel(d->duel);
}

const uint8_t *ocg_duel_process(ocg_duel *d, uint32_t *len) {
    if (len) *len = 0;
    if (!d || !d->duel) return NULL;
    OCG_DuelProcess(d->duel);
    uint32_t n = 0;
    const uint8_t *buf = (const uint8_t *)OCG_DuelGetMessage(d->duel, &n);
    if (len) *len = n;
    return buf;
}

void ocg_duel_respond(ocg_duel *d, const void *data, uint32_t len) {
    if (d && d->duel) OCG_DuelSetResponse(d->duel, data, len);
}

int ocg_duel_script_misses(const ocg_duel *d) { return d ? d->script_misses : 0; }
const char *ocg_duel_last_error(const ocg_duel *d) { return d ? d->last_error : ""; }
