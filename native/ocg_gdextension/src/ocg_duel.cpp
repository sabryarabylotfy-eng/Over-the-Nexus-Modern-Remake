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
    /* Code 0 is the core's own temp card, not a card from the database. */
    if (code == 0) return;
    if (!self->cards || self->card_count <= 0) { self->missing_lookups++; return; }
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
    self->missing_lookups++;
}

bool OCGDuel::open(int64_t seed, const String &scripts_dir, const String &cards_bin) {
    if (duel) {
        err = "duel already open";
        return false;
    }
    FILE *f = fopen(cards_bin.utf8().get_data(), "rb");
    if (!f) {
        err = "cannot open card file: " + cards_bin;
        return false;
    }
    if (fseek(f, 0, SEEK_END) != 0) {
        err = "cannot seek card file";
        fclose(f);
        return false;
    }
    long size = ftell(f);
    if (size < 8 || fseek(f, 0, SEEK_SET) != 0) {
        err = "card file too small to be a card table";
        fclose(f);
        return false;
    }
    char magic[4];
    uint32_t count = 0;
    if (fread(magic, 1, 4, f) != 4 || memcmp(magic, "OCGD", 4) != 0 ||
        fread(&count, 4, 1, f) != 1) {
        err = "card file has a bad header";
        fclose(f);
        return false;
    }
    const long expected = 8 + (long)count * (long)sizeof(rec);
    if (count == 0 || count > 200000 || expected != size) {
        err = String("card file does not match its declared count: count=") + String::num_int64((int64_t)count) +
              " size=" + String::num_int64((int64_t)size) + " expected=" + String::num_int64((int64_t)expected);
        fclose(f);
        return false;
    }
    cards = ::malloc((size_t)count * sizeof(rec));
    if (!cards) {
        err = "out of memory for the card table";
        fclose(f);
        return false;
    }
    if (fread(cards, sizeof(rec), count, f) != count) {
        err = "card file truncated";
        ::free(cards);
        cards = nullptr;
        fclose(f);
        return false;
    }
    fclose(f);
    card_count = (int)count;
    duel = ocg_duel_new((uint64_t)seed, scripts_dir.utf8().get_data(), card_lookup_static, this);
    if (!duel) {
        err = "the core refused to create a duel; check that constant.lua and utility.lua exist in " + scripts_dir;
        return false;
    }
    return true;
}

bool OCGDuel::add_deck(int64_t team, const PackedInt32Array &deck) {
    if (!duel) {
        err = "no duel open";
        return false;
    }
    if (team != 0 && team != 1) {
        err = String("team must be 0 or 1, got ") + String::num_int64(team);
        return false;
    }
    const int n = deck.size();
    if (n <= 0) {
        err = "deck is empty";
        return false;
    }
    if (n > 200) {
        err = String("deck is too large: ") + String::num_int64((int64_t)n);
        return false;
    }
    uint32_t *codes = (uint32_t *)::malloc(sizeof(uint32_t) * (size_t)n);
    if (!codes) {
        err = "out of memory for the deck";
        return false;
    }
    for (int i = 0; i < n; i++) {
        const int64_t code = deck[i];
        if (code <= 0 || code > 0xFFFFFFFFLL) {
            err = String("deck entry ") + String::num_int64((int64_t)i) + " is not a card id: " + String::num_int64(code);
            ::free(codes);
            return false;
        }
        codes[i] = (uint32_t)code;
    }
    const int added = ocg_duel_add_deck(duel, (int)team, codes, n);
    ::free(codes);
    if (added != n) {
        err = String("the core accepted only ") + String::num_int64((int64_t)added) + " of " + String::num_int64((int64_t)n) + " cards";
        return false;
    }
    return true;
}

void OCGDuel::start() { if (duel) ocg_duel_start(duel); }

bool OCGDuel::seat_open(int64_t entropy) {
    if (!duel) {
        err = "no duel open";
        return false;
    }
    if (host_open) {
        err = "the seat host is already open";
        return false;
    }
    if (ocg_seat_open(&host, (uint64_t)(entropy > 0 ? entropy : 1)) != OCG_SEAT_OK) {
        err = "the seat host refused to open";
        return false;
    }
    if (ocg_seat_host_bind(&host, duel) != OCG_SEAT_OK) {
        err = "the seat host refused to bind to this duel";
        return false;
    }
    host_open = true;
    return true;
}

int64_t OCGDuel::seat_token(int64_t seat) const {
    if (!host_open || seat < 0 || seat > 1) return 0;
    return (int64_t)host.token[seat];
}

/* The only way to see a seat's messages. The host hands out the token; a caller
   that was never given one cannot ask for that seat's view. */
Dictionary OCGDuel::seat_view(int64_t seat) {
    Dictionary out;
    out["ok"] = false;
    out["code"] = (int64_t)OCG_SEAT_BAD_ARGUMENT;
    out["bytes"] = PackedByteArray();
    out["prompt_id"] = (int64_t)0;
    out["is_retry"] = false;
    out["refused_type"] = (int64_t)0;
    out["error"] = "";
    if (!duel || !host_open) {
        out["error"] = "the seat host is not open";
        return out;
    }
    if (seat < 0 || seat > 1) {
        out["error"] = "seat must be 0 or 1";
        return out;
    }
    PackedByteArray bytes;
    bytes.resize(1 << 16);
    uint32_t vlen = 0, pid = 0;
    uint8_t rtype = 0;
    int is_retry = 0;
    const int rc = ocg_duel_view(&host, host.token[seat], (uint8_t *)bytes.ptrw(),
                                 (uint32_t)bytes.size(), &vlen, &rtype, &pid, &is_retry);
    out["code"] = (int64_t)rc;
    out["refused_type"] = (int64_t)rtype;
    if (rc != OCG_SEAT_OK) {
        out["error"] = String("the seat view was refused with code ") + String::num_int64(rc);
        return out;
    }
    if (vlen > (uint32_t)bytes.size()) vlen = (uint32_t)bytes.size();
    bytes.resize((int64_t)vlen);
    out["ok"] = true;
    out["bytes"] = bytes;
    out["prompt_id"] = (int64_t)pid;
    out["is_retry"] = is_retry != 0;
    return out;
}

int64_t OCGDuel::seat_answer(int64_t seat, int64_t prompt_id, const PackedByteArray &data) {
    if (!duel || !host_open) {
        err = "the seat host is not open";
        return (int64_t)OCG_SEAT_BAD_ARGUMENT;
    }
    if (seat < 0 || seat > 1) {
        err = "seat must be 0 or 1";
        return (int64_t)OCG_SEAT_BAD_ARGUMENT;
    }
    if (prompt_id <= 0 || prompt_id > 0xFFFFFFFFLL) {
        err = "prompt id must be a positive 32-bit value";
        return (int64_t)OCG_SEAT_BAD_ARGUMENT;
    }
    if (data.size() <= 0) {
        err = "an answer needs at least one byte";
        return (int64_t)OCG_SEAT_BAD_ARGUMENT;
    }
    const int rc = ocg_duel_answer(&host, host.token[seat], (uint32_t)prompt_id,
                                   data.ptr(), (uint32_t)data.size());
    if (rc != OCG_SEAT_OK) {
        err = String("the seat host refused the answer with code ") + String::num_int64(rc);
    } else {
        err = String();
    }
    return (int64_t)rc;
}

/* A card query is relative to a seat, so it takes the seat's token, not a
   viewer number a caller could point at the other side. */
PackedByteArray OCGDuel::seat_query_location(int64_t seat, int64_t target, int64_t location, int64_t flags) {
    PackedByteArray out;
    if (!duel || !host_open) {
        err = "the seat host is not open";
        return out;
    }
    if (seat < 0 || seat > 1) {
        err = "seat must be 0 or 1";
        return out;
    }
    int resolved = -1;
    if (ocg_seat_resolve(&host, host.token[seat], &resolved) != OCG_SEAT_OK || resolved != (int)seat) {
        err = "the seat token did not resolve to its seat";
        return out;
    }
    if (target < 0 || target > 1 ||
        location <= 0 || location > 0xffffffffLL || flags <= 0 || flags > 0xffffffffLL) {
        err = "seat_query_location requires target 0 or 1 and positive uint32 location/flags";
        return out;
    }
    err = String();
    uint32_t len = 0;
    const uint8_t *data = ocg_duel_query_location(duel, (int)seat, (int)target,
                                                   (uint32_t)location, (uint32_t)flags, &len);
    if (!data || len == 0) {
        const char *native_error = ocg_duel_last_error(duel);
        if (native_error && native_error[0] != '\0') err = String(native_error);
        return out;
    }
    out.resize((int64_t)len);
    memcpy(out.ptrw(), data, len);
    return out;
}

int64_t OCGDuel::seat_refusals(int64_t code) const {
    if (!host_open || code < 0 || code > OCG_SEAT_UNBOUND_PROMPT) return -1;
    return (int64_t)ocg_seat_refusals(&host, (int)code);
}

/* How many views were refused because they carried a prompt with no prompt id,
   and the seat and message type of the last one. A normal duel refuses none, so
   a test can assert zero and a non-zero count names its own cause. */
Dictionary OCGDuel::seat_unbound() const {
    Dictionary out;
    out["count"] = (int64_t)0;
    out["seat"] = (int64_t)-1;
    out["type"] = (int64_t)0;
    out["view"] = (int64_t)0;
    if (!host_open) return out;
    int seat = -1, type = 0;
    const uint32_t count = ocg_seat_unbound_prompt(&host, &seat, &type);
    out["count"] = (int64_t)count;
    out["seat"] = (int64_t)seat;
    out["type"] = (int64_t)type;
    out["view"] = (int64_t)host.unbound_last_view;
    return out;
}

int64_t OCGDuel::seat_waiting(int64_t seat) const {
    if (!host_open || seat < 0 || seat > 1) return -1;
    return (int64_t)ocg_seat_waiting(&host, (int)seat);
}

int64_t OCGDuel::script_misses() const { return duel ? ocg_duel_script_misses(duel) : -1; }

Array OCGDuel::script_miss_names() const {
    Array out;
    if (!duel) return out;
    const int count = ocg_duel_script_miss_name_count(duel);
    for (int i = 0; i < count; ++i) {
        const char *name = ocg_duel_script_miss_name(duel, i);
        if (name) out.append(String(name));
    }
    return out;
}
int64_t OCGDuel::missing_cards() const { return missing_lookups; }
String OCGDuel::last_error() const {
    if (!err.is_empty()) return err;
    return duel ? String(ocg_duel_last_error(duel)) : String("no duel");
}

void OCGDuel::_bind_methods() {
    ClassDB::bind_method(D_METHOD("open", "seed", "scripts_dir", "cards_bin"), &OCGDuel::open);
    ClassDB::bind_method(D_METHOD("add_deck", "team", "deck"), &OCGDuel::add_deck);
    ClassDB::bind_method(D_METHOD("start"), &OCGDuel::start);
    ClassDB::bind_method(D_METHOD("seat_open", "entropy"), &OCGDuel::seat_open);
    ClassDB::bind_method(D_METHOD("seat_token", "seat"), &OCGDuel::seat_token);
    ClassDB::bind_method(D_METHOD("seat_view", "seat"), &OCGDuel::seat_view);
    ClassDB::bind_method(D_METHOD("seat_answer", "seat", "prompt_id", "data"), &OCGDuel::seat_answer);
    ClassDB::bind_method(D_METHOD("seat_query_location", "seat", "target", "location", "flags"), &OCGDuel::seat_query_location);
    ClassDB::bind_method(D_METHOD("seat_refusals", "code"), &OCGDuel::seat_refusals);
    ClassDB::bind_method(D_METHOD("seat_unbound"), &OCGDuel::seat_unbound);
    ClassDB::bind_method(D_METHOD("seat_waiting", "seat"), &OCGDuel::seat_waiting);
    ClassDB::bind_method(D_METHOD("script_misses"), &OCGDuel::script_misses);
    ClassDB::bind_method(D_METHOD("script_miss_names"), &OCGDuel::script_miss_names);
    ClassDB::bind_method(D_METHOD("missing_cards"), &OCGDuel::missing_cards);
    ClassDB::bind_method(D_METHOD("last_error"), &OCGDuel::last_error);
}
