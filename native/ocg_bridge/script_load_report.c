/* Count how many of the legacy card scripts the pinned core can actually load.
 *
 * One duel is created with a card reader backed by the flat card table, then
 * every script is handed to OCG_LoadScript in turn. A script that fails to
 * compile or run is counted with the core's own error text, so the failures can
 * be grouped into families rather than reported as one number.
 *
 * Usage: script_load_report <cards.bin> <scripts-dir> <codes-file>
 *   codes-file: one card code per line (the pool's own codes).
 * Prints one line per failure: "FAIL <code> <message>", then a summary.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <time.h>

#include "ocgapi.h"

#define RECORD 50

static uint8_t *g_cards = NULL;
static uint32_t g_count = 0;

static void load_cards(const char *path) {
    FILE *f = fopen(path, "rb");
    if (!f) { perror(path); exit(2); }
    fseek(f, 0, SEEK_END);
    long size = ftell(f);
    fseek(f, 0, SEEK_SET);
    g_cards = malloc((size_t)size);
    if (!g_cards || fread(g_cards, 1, (size_t)size, f) != (size_t)size) { perror(path); exit(2); }
    fclose(f);
    if (size < 8 || memcmp(g_cards, "OCGD", 4) != 0) { fprintf(stderr, "bad magic\n"); exit(2); }
    memcpy(&g_count, g_cards + 4, 4);
}

static const uint8_t *find_card(uint32_t code) {
    for (uint32_t i = 0; i < g_count; ++i) {
        const uint8_t *rec = g_cards + 8 + (size_t)i * RECORD;
        uint32_t c;
        memcpy(&c, rec, 4);
        if (c == code) return rec;
    }
    return NULL;
}

static char *read_file(const char *path, uint32_t *len);

static const char *g_scripts_dir = NULL;

/* The core asks for its shared scripts (constant.lua and friends) through this
 * reader while the duel is created, so it has to exist before anything loads. */
static int script_reader(void *payload, OCG_Duel duel, const char *name) {
    (void)payload;
    char path[2048];
    uint32_t len = 0;
    snprintf(path, sizeof path, "%s/%s", g_scripts_dir, name);
    char *buf = read_file(path, &len);
    if (!buf) {
        snprintf(path, sizeof path, "%s/official/%s", g_scripts_dir, name);
        buf = read_file(path, &len);
    }
    if (!buf) return 1;
    int rc = OCG_LoadScript(duel, buf, len, name);
    free(buf);
    return rc;
}

static void card_reader(void *payload, uint32_t code, OCG_CardData *out) {
    (void)payload;
    memset(out, 0, sizeof *out);
    out->code = code;
    const uint8_t *rec = find_card(code);
    if (!rec) return;
    uint32_t alias, type, level, attr, lscale, rscale, link;
    uint64_t race;
    int32_t atk, def;
    uint16_t setcode;
    memcpy(&alias, rec + 4, 4);
    memcpy(&type, rec + 8, 4);
    memcpy(&level, rec + 12, 4);
    memcpy(&attr, rec + 16, 4);
    memcpy(&race, rec + 20, 8);
    memcpy(&atk, rec + 28, 4);
    memcpy(&def, rec + 32, 4);
    memcpy(&lscale, rec + 36, 4);
    memcpy(&rscale, rec + 40, 4);
    memcpy(&link, rec + 44, 4);
    memcpy(&setcode, rec + 48, 2);
    out->alias = alias;
    out->type = type;
    out->level = (uint8_t)level;
    out->attribute = attr;
    out->race = race;
    out->attack = atk;
    out->defense = def;
    out->lscale = lscale;
    out->rscale = rscale;
    out->link_marker = link;
    out->setcodes[0] = setcode;
}

static char *read_file(const char *path, uint32_t *len) {
    FILE *f = fopen(path, "rb");
    if (!f) return NULL;
    fseek(f, 0, SEEK_END);
    long size = ftell(f);
    fseek(f, 0, SEEK_SET);
    char *buf = malloc((size_t)size + 1);
    if (!buf) { fclose(f); return NULL; }
    if (fread(buf, 1, (size_t)size, f) != (size_t)size) { free(buf); fclose(f); return NULL; }
    buf[size] = 0;
    fclose(f);
    *len = (uint32_t)size;
    return buf;
}

int main(int argc, char **argv) {
    if (argc < 4) { fprintf(stderr, "usage: %s cards.bin scripts-dir codes-file\n", argv[0]); return 2; }
    load_cards(argv[1]);
    OCG_DuelOptions options;
    memset(&options, 0, sizeof options);
    options.seed[0] = 1;
    g_scripts_dir = argv[2];
    options.cardReader = card_reader;
    options.payload1 = NULL;
    options.scriptReader = script_reader;
    options.payload2 = NULL;
    OCG_Duel duel = NULL;
    const int rc_create = OCG_CreateDuel(&duel, &options);
    if (rc_create != 0) { fprintf(stderr, "create duel failed rc=%d\n", rc_create); return 2; }

    struct timespec t0, t1;
    clock_gettime(CLOCK_MONOTONIC, &t0);
    FILE *codes = fopen(argv[3], "r");
    if (!codes) { perror(argv[3]); return 2; }
    char line[64];
    long total = 0, with_script = 0, loaded = 0, failed = 0, missing = 0;
    while (fgets(line, sizeof line, codes)) {
        char *nl = strchr(line, '\n');
        if (nl) *nl = 0;
        if (!line[0]) continue;
        total++;
        unsigned code = (unsigned)strtoul(line, NULL, 10);
        char name[64];
        snprintf(name, sizeof name, "c%u.lua", code);
        char path[2048];
        uint32_t len = 0;
        snprintf(path, sizeof path, "%s/%s", argv[2], name);
        char *buf = read_file(path, &len);
        if (!buf) {
            snprintf(path, sizeof path, "%s/official/%s", argv[2], name);
            buf = read_file(path, &len);
        }
        if (!buf) { missing++; continue; }
        with_script++;
        int rc = OCG_LoadScript(duel, buf, len, name);
        free(buf);
        if (rc == 0) {
            loaded++;
            if (loaded % 200 == 0) { fprintf(stderr, "progress loaded=%ld last=%u\n", loaded, code); fflush(stderr); }
        } else {
            failed++;
            printf("FAIL %u rc=%d\n", code, rc);
        }
    }
    fclose(codes);
    clock_gettime(CLOCK_MONOTONIC, &t1);
    const double load_ms = (t1.tv_sec - t0.tv_sec) * 1000.0 + (t1.tv_nsec - t0.tv_nsec) / 1e6;
    printf("SUMMARY total=%ld with_script=%ld loaded=%ld failed=%ld no_script=%ld load_ms=%.0f\n",
           total, with_script, loaded, failed, missing, load_ms);
    fflush(stdout);
    /* Destroying a duel that has loaded thousands of scripts is slow enough to
     * look like a hang, so the numbers are out before it starts. */
    OCG_DestroyDuel(duel);
    return 0;
}
