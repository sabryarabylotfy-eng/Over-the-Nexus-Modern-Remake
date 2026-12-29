#ifndef OCG_DUEL_H
#define OCG_DUEL_H

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>

extern "C" {
#include "ocg_bridge.h"
#include "ocg_seat.h"
}

namespace godot {

class OCGDuel : public RefCounted {
    GDCLASS(OCGDuel, RefCounted)

    ocg_duel *duel = nullptr;
    ocg_seat_host host;
    bool host_open = false;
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
    bool seat_open(int64_t entropy);
    int64_t seat_token(int64_t seat) const;
    Dictionary seat_view(int64_t seat);
    int64_t seat_answer(int64_t seat, int64_t prompt_id, const PackedByteArray &data);
    PackedByteArray seat_query_location(int64_t seat, int64_t target, int64_t location, int64_t flags);
    int64_t seat_refusals(int64_t code) const;
    Dictionary seat_unbound() const;
    int64_t seat_waiting(int64_t seat) const;
    int64_t script_misses() const;
    godot::Array script_miss_names() const;
    int64_t missing_cards() const;
    String last_error() const;

protected:
    static void _bind_methods();
};

}

#endif
