#include "ocg_bridge.h"
#include "ocg_shuffle.h"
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
    int card_lookup_failed;
    char fatal_error[1200];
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
    if (code != 0 && (c.code != code || c.type == 0)) {
        d->card_lookup_failed = 1;
        if (!d->fatal_error[0])
            snprintf(d->fatal_error, sizeof d->fatal_error,
                     "fatal card lookup failure during duel processing: code=%u", code);
    }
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
    if (!d || !d->duel || d->fatal_error[0] || !cards || team < 0 || team > 1 || count <= 0) {
        if (d) snprintf(d->last_error, sizeof d->last_error, "invalid deck arguments");
        return 0;
    }

    /* Validate the complete deck before mutating the duel. The core's card
       reader callback cannot return an error, so catch missing/invalid deck
       entries at this boundary instead of silently passing zeroed card data. */
    for (int i = 0; i < count; i++) {
        ocg_card card;
        memset(&card, 0, sizeof card);
        d->lookup(d->user, cards[i], &card);
        if (cards[i] == 0 || card.code != cards[i] || card.type == 0) {
            snprintf(d->last_error, sizeof d->last_error,
                     "deck card lookup failed: team=%d index=%d code=%u",
                     team, i, cards[i]);
            return 0;
        }
    }

    /* The pinned core draws in insertion order: OCG_DuelNewCard appends and
       Startup() draws straight off the deck, so a deck inserted in list order
       opens with the same hand for every seed. Shuffle a copy first, with a
       generator that is stable across machines for a given (seed, team). */
    uint32_t *order = (uint32_t *)malloc(sizeof(uint32_t) * (size_t)count);
    if (!order) {
        snprintf(d->last_error, sizeof d->last_error, "deck shuffle allocation failed");
        return 0;
    }
    memcpy(order, cards, sizeof(uint32_t) * (size_t)count);
    ocg_shuffle_deck(order, count, d->seed, team);

    /* DeckModel sends Main and Extra entries together across the GDExtension
       boundary. The OCG core requires Extra Deck monsters to be inserted into
       LOCATION_EXTRA, not LOCATION_DECK. Keep a shared shuffle, but maintain the
       sequence independently for each physical pile. */
    const uint32_t extra_deck_mask = 0x00000040u | 0x00002000u |
                                    0x00800000u | 0x04000000u;
    for (int i = 0; i < count; i++) {
        ocg_card card;
        memset(&card, 0, sizeof card);
        d->lookup(d->user, order[i], &card);
        const uint8_t location = (card.type & extra_deck_mask)
            ? LOCATION_EXTRA : LOCATION_DECK;
        const uint32_t before = OCG_DuelQueryCount(d->duel, (uint8_t)team, location);

        OCG_NewCardInfo info;
        memset(&info, 0, sizeof info);
        info.team = (uint8_t)team;
        info.duelist = 0; /* original owner within the team */
        info.code = order[i];
        info.con = (uint8_t)team;
        info.loc = location;
        info.seq = before;
        info.pos = POS_FACEDOWN_DEFENSE;
        OCG_DuelNewCard(d->duel, &info);

        /* OCG_DuelNewCard is void in the pinned OCG API. Verify the observable
           result in the correct pile; Extra Deck insertion must not be counted
           as a Main Deck card. */
        uint32_t actual = OCG_DuelQueryCount(d->duel, (uint8_t)team, location);
        if (actual != before + 1u) {
            snprintf(d->last_error, sizeof d->last_error,
                     "deck insertion verification failed: team=%d index=%d location=0x%02x expected=%u actual=%u",
                     team, i, location, before + 1u, actual);
            free(order);
            return -1;
        }
    }
    free(order);
    return count;
}

void ocg_duel_start(ocg_duel *d) {
    if (d && d->duel && !d->fatal_error[0]) OCG_StartDuel(d->duel);
}

const uint8_t *ocg_duel_process(ocg_duel *d, uint32_t *len) {
    if (len) *len = 0;
    if (!d || !d->duel || d->fatal_error[0]) return NULL;
    d->last_error[0] = '\0';
    OCG_DuelProcess(d->duel);
    if (d->fatal_error[0] || d->card_lookup_failed) return NULL;
    uint32_t n = 0;
    const uint8_t *buf = (const uint8_t *)OCG_DuelGetMessage(d->duel, &n);
    if (len) *len = n;
    return buf;
}

void ocg_duel_respond(ocg_duel *d, const void *data, uint32_t len) {
    if (!d || !d->duel || d->fatal_error[0]) return;
    d->last_error[0] = '\0';
    OCG_DuelSetResponse(d->duel, data, len);
}

static int sanitize_location_view(uint8_t *buffer, uint32_t *length, int viewer, int target) {
    if (!buffer || !length || *length < sizeof(uint32_t)) return 0;
    uint32_t declared_payload = 0;
    memcpy(&declared_payload, buffer, sizeof declared_payload);
    if (declared_payload != *length - sizeof(uint32_t)) return 0;

    uint32_t read_offset = sizeof(uint32_t);
    uint32_t write_offset = sizeof(uint32_t);
    while (read_offset < *length) {
        if (read_offset + sizeof(uint16_t) > *length) return 0;
        uint16_t first_length = 0;
        memcpy(&first_length, buffer + read_offset, sizeof first_length);
        if (first_length == 0) {
            memmove(buffer + write_offset, buffer + read_offset, sizeof(uint16_t));
            read_offset += sizeof(uint16_t);
            write_offset += sizeof(uint16_t);
            continue;
        }

        const uint32_t card_start = read_offset;
        int is_public = 0;
        int found_end = 0;
        while (read_offset < *length) {
            if (read_offset + sizeof(uint16_t) > *length) return 0;
            uint16_t field_length = 0;
            memcpy(&field_length, buffer + read_offset, sizeof field_length);
            if (field_length < sizeof(uint32_t) ||
                (uint64_t)read_offset + sizeof(uint16_t) + field_length > *length) return 0;
            uint32_t field = 0;
            memcpy(&field, buffer + read_offset + sizeof(uint16_t), sizeof field);
            if (field == QUERY_IS_PUBLIC && field_length >= sizeof(uint32_t) + sizeof(uint8_t))
                is_public = buffer[read_offset + sizeof(uint16_t) + sizeof(uint32_t)] != 0;
            read_offset += sizeof(uint16_t) + field_length;
            if (field == QUERY_END) { found_end = 1; break; }
        }
        if (!found_end) return 0;
        const uint32_t card_end = read_offset;

        if (viewer == target || is_public) {
            const uint32_t bytes = card_end - card_start;
            memmove(buffer + write_offset, buffer + card_start, bytes);
            write_offset += bytes;
        } else {
            /* Preserve only non-identifying placement/public-state metadata for
             * an opponent's hidden card. Strip code, stats, counters, targets,
             * overlays, owner and all other private fields. */
            uint32_t field_offset = card_start;
            while (field_offset < card_end) {
                uint16_t field_length = 0;
                memcpy(&field_length, buffer + field_offset, sizeof field_length);
                uint32_t field = 0;
                memcpy(&field, buffer + field_offset + sizeof(uint16_t), sizeof field);
                const uint32_t bytes = sizeof(uint16_t) + field_length;
                if (field == QUERY_POSITION || field == QUERY_IS_PUBLIC || field == QUERY_END) {
                    memmove(buffer + write_offset, buffer + field_offset, bytes);
                    write_offset += bytes;
                }
                field_offset += bytes;
            }
        }
    }

    const uint32_t new_payload = write_offset - sizeof(uint32_t);
    memcpy(buffer, &new_payload, sizeof new_payload);
    *length = write_offset;
    return 1;
}

static int is_supported_query_location(uint32_t location) {
    switch (location) {
        case LOCATION_DECK:
        case LOCATION_HAND:
        case LOCATION_MZONE:
        case LOCATION_SZONE:
        case LOCATION_GRAVE:
        case LOCATION_REMOVED:
        case LOCATION_EXTRA:
            return 1;
        default:
            return 0;
    }
}

const uint8_t *ocg_duel_query_location(ocg_duel *d, int viewer, int target,
                                        uint32_t location, uint32_t flags, uint32_t *len) {
    if (len) *len = 0;
    if (!d || !d->duel || d->fatal_error[0]) return NULL;
    if (viewer < 0 || viewer > 1 || target < 0 || target > 1 ||
        !is_supported_query_location(location) || flags == 0) {
        snprintf(d->last_error, sizeof d->last_error,
                 "invalid query arguments: viewer=%d target=%d location=%u flags=%u",
                 viewer, target, location, flags);
        return NULL;
    }
    d->last_error[0] = '\0';
    OCG_QueryInfo info;
    memset(&info, 0, sizeof info);
    info.flags = flags | QUERY_POSITION | QUERY_IS_PUBLIC;
    info.con = (uint8_t)target;
    info.loc = location;
    uint32_t size = 0;
    uint8_t *result = (uint8_t *)OCG_DuelQueryLocation(d->duel, &size, &info);
    if (!result || size == 0) return NULL;
    if (!sanitize_location_view(result, &size, viewer, target)) {
        snprintf(d->last_error, sizeof d->last_error,
                 "malformed OCG location query buffer: viewer=%d target=%d location=%u",
                 viewer, target, location);
        return NULL;
    }
    if (len) *len = size;
    return result;
}

int ocg_duel_script_misses(const ocg_duel *d) { return d ? d->script_misses : 0; }
const char *ocg_duel_last_error(const ocg_duel *d) {
    if (!d) return "";
    return d->fatal_error[0] ? d->fatal_error : d->last_error;
}

#ifdef OCG_BRIDGE_TESTING
/* Test-only injection: exercise the exact native card-reader callback without
 * relying on the core to request a cache miss at a deterministic duel step. */
int ocg_duel_test_force_lookup_failure(ocg_duel *d, uint32_t code) {
    if (!d) return 0;
    OCG_CardData out;
    memset(&out, 0, sizeof out);
    card_reader(d, code, &out);
    return d->fatal_error[0] != 0;
}
#endif
