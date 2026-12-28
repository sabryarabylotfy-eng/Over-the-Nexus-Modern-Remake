#ifndef OCG_DUEL_H
#define OCG_DUEL_H

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>

extern "C" {
#include "ocg_bridge.h"
}

namespace godot {

class OCGDuel : public RefCounted {
    GDCLASS(OCGDuel, RefCounted)

    ocg_duel *duel = nullptr;
    void *cards = nullptr;
    int card_count = 0;
    int64_t missing_lookups = 0;
    String err;
    static void card_lookup_static(void *user, uint32_t code, ocg_card *out);

public:
    OCGDuel();
    ~OCGDuel();

    bool open(int64_t seed, const String &scripts_dir, const String &cards_bin);
    bool add_deck(int64_t team, const PackedInt32Array &deck);
    void start();
    PackedByteArray process();
    void respond(const PackedByteArray &data);
    PackedByteArray query_location(int64_t viewer, int64_t target, int64_t location, int64_t flags);
    int64_t script_misses() const;
    int64_t missing_cards() const;
    String last_error() const;

protected:
    static void _bind_methods();
};

}

#endif
