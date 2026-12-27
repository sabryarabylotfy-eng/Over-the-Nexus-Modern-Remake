#include "ocg_duel.h"

#include <godot_cpp/core/class_db.hpp>

#include <cstdio>
#include <cstdlib>
#include <cstring>

using namespace godot;

namespace {
struct rec {
    uint32_t code, alias, type, level, attribute;
    uint64_t race;
    int32_t atk, def;
    uint32_t lscale, rscale, link;
    uint16_t setcode;
} __attribute__((packed));
}

OCGDuel::OCGDuel() {}
OCGDuel::~OCGDuel() {
    if (duel) ocg_duel_free(duel);
    if (cards) ::free(cards);
}

void OCGDuel::card_lookup_static(void *user, uint32_t code, ocg_card *out) {
    OCGDuel *self = static_cast<OCGDuel *>(user);
    memset(out, 0, sizeof *out);
    out->code = code;
    if (!self->cards || self->card_count <= 0) return;
    const rec *table = static_cast<const rec *>(self->cards);
    int lo = 0, hi = self->card_count;
    while (lo < hi) {
        int mid = (lo + hi) / 2;
        if (table[mid].code < code) lo = mid + 1;
        else if (table[mid].code > code) hi = mid;
        else {
            const rec &r = table[mid];
            out->alias = r.alias; out->type = r.type; out->level = r.level;
            out->attribute = r.attribute; out->race = r.race;
            out->atk = r.atk; out->def = r.def;
            out->lscale = r.lscale; out->rscale = r.rscale; out->link_marker = r.link;
            out->setcodes[0] = r.setcode;
            return;
        }
    }
}

bool OCGDuel::open(int64_t seed, const String &scripts_dir, const String &cards_bin) {
    if (duel) return false;
    FILE *f = fopen(cards_bin.utf8().get_data(), "rb");
    if (!f) return false;
    char magic[4];
    uint32_t count = 0;
    if (fread(magic, 1, 4, f) != 4 || memcmp(magic, "OCGD", 4) != 0 ||
        fread(&count, 4, 1, f) != 1) {
        fclose(f);
        return false;
    }
    cards = ::malloc((size_t)count * sizeof(rec));
    if (!cards || fread(cards, sizeof(rec), count, f) != count) {
        fclose(f);
        return false;
    }
    fclose(f);
    card_count = (int)count;
    duel = ocg_duel_new((uint64_t)seed, scripts_dir.utf8().get_data(), card_lookup_static, this);
    return duel != nullptr;
}

void OCGDuel::add_deck(int64_t team, const PackedInt32Array &deck) {
    if (!duel) return;
    int n = deck.size();
    uint32_t *codes = (uint32_t *)::malloc(sizeof(uint32_t) * (size_t)n);
    for (int i = 0; i < n; i++) codes[i] = (uint32_t)deck[i];
    ocg_duel_add_deck(duel, (int)team, codes, n);
    ::free(codes);
}

void OCGDuel::start() { if (duel) ocg_duel_start(duel); }

PackedByteArray OCGDuel::process() {
    PackedByteArray out;
    if (!duel) return out;
    uint32_t len = 0;
    const uint8_t *buf = ocg_duel_process(duel, &len);
    if (buf && len) {
        out.resize((int64_t)len);
        memcpy(out.ptrw(), buf, len);
    }
    return out;
}

void OCGDuel::respond(const PackedByteArray &data) {
    if (duel) ocg_duel_respond(duel, data.ptr(), (uint32_t)data.size());
}

int64_t OCGDuel::script_misses() const { return duel ? ocg_duel_script_misses(duel) : -1; }
String OCGDuel::last_error() const { return duel ? String(ocg_duel_last_error(duel)) : String("no duel"); }

void OCGDuel::_bind_methods() {
    ClassDB::bind_method(D_METHOD("open", "seed", "scripts_dir", "cards_bin"), &OCGDuel::open);
    ClassDB::bind_method(D_METHOD("add_deck", "team", "deck"), &OCGDuel::add_deck);
    ClassDB::bind_method(D_METHOD("start"), &OCGDuel::start);
    ClassDB::bind_method(D_METHOD("process"), &OCGDuel::process);
    ClassDB::bind_method(D_METHOD("respond", "data"), &OCGDuel::respond);
    ClassDB::bind_method(D_METHOD("script_misses"), &OCGDuel::script_misses);
    ClassDB::bind_method(D_METHOD("last_error"), &OCGDuel::last_error);
}
