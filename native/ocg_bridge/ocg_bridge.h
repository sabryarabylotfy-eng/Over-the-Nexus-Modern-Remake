/* ocg_bridge - a small C surface over the YGOPRO/EDOPro duel core (ocgcore).
 *
 * The game layer never sees ocgcore's C++ API. It creates a duel, hands the
 * bridge a card lookup callback and a script directory, adds decks, starts,
 * then pumps: process -> parse messages -> answer prompts -> process.
 *
 * Threading: one duel object is single-threaded. Create and drive it from the
 * same thread. Different duels are independent.
 */
#ifndef OCG_BRIDGE_H
#define OCG_BRIDGE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct ocg_card {
    uint32_t code;
    uint32_t alias;
    uint32_t type;
    uint32_t level;      /* low 8 bits level/rank; pendulum scales are separate */
    uint32_t attribute;
    uint64_t race;
    int32_t  atk;
    int32_t  def;
    uint32_t lscale;
    uint32_t rscale;
    uint32_t link_marker;
    uint16_t setcodes[8]; /* zero terminated */
} ocg_card;

typedef struct ocg_duel ocg_duel;

/* Called for every card code the core needs. Must fill *out completely. */
typedef void (*ocg_card_lookup)(void *user, uint32_t code, ocg_card *out);

/* scripts_dir must contain constant.lua, utility.lua and the card scripts
 * (either flat as c<code>.lua or in an official/ subdirectory). */
ocg_duel *ocg_duel_new(uint64_t seed, const char *scripts_dir,
                       ocg_card_lookup lookup, void *user);
void ocg_duel_free(ocg_duel *d);

/* team is 0 or 1. Call once per team before start.
 * Returns count on success, 0 for invalid/missing card data, or -1 if the
 * core did not expose the expected deck count after insertion (abandon duel). */
int ocg_duel_add_deck(ocg_duel *d, int team, const uint32_t *cards, int count);
void ocg_duel_start(ocg_duel *d);

/* Runs one step. Returns a pointer to the message buffer (valid until the next
 * call) and writes its length. Each message is a uint32 length followed by
 * that many bytes whose first byte is the message type. */
const uint8_t *ocg_duel_process(ocg_duel *d, uint32_t *len);

/* Answer the prompt that was just delivered. */
void ocg_duel_respond(ocg_duel *d, const void *data, uint32_t len);

/* Query one player's location as seen by viewer. Hidden cards in the other
 * player's zones retain only position/public-state fields; their identity and
 * private card data are stripped. Supported locations: DECK, HAND, MZONE,
 * SZONE, GRAVE, REMOVED, EXTRA. Returned pointer belongs to the core query
 * buffer and remains valid only until the next OCG query API call. */
const uint8_t *ocg_duel_query_location(ocg_duel *d, int viewer, int target,
                                        uint32_t location, uint32_t flags,
                                        uint32_t *len);

/* ---- per-seat audience filtering (#83, slice 2) ---------------------------
 *
 * The core emits one shared message stream that carries private card
 * identities (MSG_DRAW writes the drawn code, MSG_MOVE writes the moved code).
 * This produces a per-seat copy of a raw batch for a caller that is bound to a
 * seat, instead of handing the shared buffer to a UI or an AI.
 *
 * Message layouts come from the pinned core (edo9300/ygopro-core @ e09e644d):
 *   MSG_DRAW (90):  u8 player, u32 count, count * (u32 code, u32 position)
 *   MSG_MOVE (50):  u32 code, loc_info from, loc_info to, u32 reason
 *                   loc_info is u8 controller, u8 location, u32 sequence,
 *                   u32 position - ten bytes on the wire. The core writes the
 *                   four fields one by one (field.h get_info_location), so there
 *                   is no struct padding; an earlier comment here said twelve,
 *                   which the MSG_MOVE frame length (1 + 4 + 10 + 10 + 4 = 29)
 *                   contradicts.
 *
 * Rules in this slice:
 *   - MSG_DRAW: the drawn codes are kept for the drawing seat and zeroed for
 *     every other seat. Count and positions are kept: a draw is public
 *     knowledge, the identities are not.
 *   - MSG_MOVE: the moved code is kept when the card is face-up at either end
 *     of the move, or when it lands in the graveyard; otherwise it is zeroed.
 *   - Malformed framing is refused: nothing is written and the call fails.
 *   - Other message types are copied unchanged, and counted in *unknown_types
 *     so the caller can decide. Full fail-closed coverage of every type is the
 *     next slice, not this one.
 *
 * Return: OCG_AUDIENCE_OK on success; OCG_AUDIENCE_MALFORMED for bad framing or
 * a seat outside 0..1; OCG_AUDIENCE_BUFFER_TOO_SMALL when out is too small.
 */
#define OCG_AUDIENCE_OK 0
#define OCG_AUDIENCE_MALFORMED 1
#define OCG_AUDIENCE_BUFFER_TOO_SMALL 2

int ocg_duel_filter_batch(const uint8_t *in, uint32_t in_len, int seat,
                          uint8_t *out, uint32_t out_capacity, uint32_t *out_len,
                          uint32_t *unknown_types);

/* Number of script files the bridge failed to find, for diagnostics. */
int ocg_duel_script_misses(const ocg_duel *d);
/* The scripts that were missing, by file name, so a count can be named. */
const char *ocg_duel_script_miss_name(const ocg_duel *d, int index);
int ocg_duel_script_miss_name_count(const ocg_duel *d);
const char *ocg_duel_last_error(const ocg_duel *d);

#ifdef __cplusplus
}
#endif

#endif
