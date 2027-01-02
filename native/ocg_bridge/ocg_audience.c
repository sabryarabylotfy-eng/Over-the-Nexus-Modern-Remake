/* Per-seat audience filtering for the raw OCG message stream (#83, slice 2).
 * Kept in its own translation unit so it can be tested without linking the
 * core. See ocg_bridge.h for the rules and the message layouts. */
#include "ocg_bridge.h"
#include "ocg_audience.h"

#include <stdio.h>
#include <string.h>

#define OCG_MSG_HINT 2
#define OCG_MSG_MOVE 50
#define OCG_MSG_DRAW 90
#define OCG_HINT_EVENT 1
#define OCG_HINT_SELECTMSG 3
/* The three announce answers. Each is written by playerop.cpp at the end of its
 * own processor, addressed to the player who answered, and each carries only
 * the value that player had already been offered in its own prompt:
 *   HINT_RACE (6): playerop.cpp AnnounceRace step 1 writes the chosen race mask.
 *   HINT_ATTRIB (7): AnnounceAttribute step 1 writes the chosen attribute mask.
 *   HINT_NUMBER (9): AnnounceNumber step 1 writes select_options[index], the
 *     number the player picked out of the list the prompt showed them.
 * None of the three can carry a card code, so routing one to the seat it names
 * reveals nothing that seat did not just choose for itself. HINT_CODE (8) is the
 * one that does carry a card code and stays refused. */
#define OCG_HINT_RACE 6
#define OCG_HINT_ATTRIB 7
#define OCG_HINT_CODE 8
#define OCG_HINT_NUMBER 9

#define OCG_LOC_GRAVE 0x10u
#define OCG_POS_FACEUP 0x1u
#define OCG_POS_FACEUP_ATTACK 0x1u
#define OCG_POS_FACEUP_DEFENSE 0x4u

static uint32_t rd_u32(const uint8_t *p) {
    uint32_t v = 0;
    memcpy(&v, p, sizeof v);
    return v;
}

static void wr_u32(uint8_t *p, uint32_t v) { memcpy(p, &v, sizeof v); }

static int move_is_public(const uint8_t *payload, uint32_t payload_len) {
    /* payload: code(4) from(10) to(10) reason(4) = 28. The core writes loc_info
       field by field (u8 controler, u8 location, u32 sequence, u32 position),
       so a block is 10 bytes with no padding. */
    if (payload_len != 28u) return 0;
    const uint8_t from_location = payload[5];
    const uint32_t from_position = rd_u32(payload + 10);
    const uint8_t to_location = payload[15];
    const uint32_t to_position = rd_u32(payload + 20);
    if (from_position & (OCG_POS_FACEUP_ATTACK | OCG_POS_FACEUP_DEFENSE)) return 1;
    if (to_position & (OCG_POS_FACEUP_ATTACK | OCG_POS_FACEUP_DEFENSE)) return 1;
    if (from_location == OCG_LOC_GRAVE || to_location == OCG_LOC_GRAVE) return 1;
    return 0;
}

static int is_field_location(uint8_t location) {
    return location == 0x04u || location == 0x08u; /* MZONE or SZONE */
}
/* A position byte is a combination of the four bits the core defines:
 * POS_FACEUP_ATTACK (0x01), POS_FACEDOWN_ATTACK (0x02), POS_FACEUP_DEFENSE
 * (0x04), POS_FACEDOWN_DEFENSE (0x08).
 *
 * This is a bitfield, not an enumeration, and the core proves it: MSG_POS_CHANGE
 * writes `position_param & 0xff`, where position_param comes either from a
 * C++ caller's POS_* constant or from a card script's au/ad/du/dd arguments
 * (field::change_position, operations.cpp:368-390), and those arguments are
 * plain bytes. Any non-zero combination of the four bits can therefore reach
 * this validator. 0x00 and anything with a bit above 0x08 are not positions. */
static int is_position_bits(uint8_t position) {
    return position != 0u && (position & 0xF0u) == 0u;
}

/* A set card is face-down by definition, so the position in MSG_SET is one of
 * the face-down values: FACEDOWN_ATTACK (0x02), FACEDOWN_DEFENSE (0x08), or
 * FACEDOWN (0x0A) for a set spell or trap whose battle position is undecided.
 * This is the value that stopped seed 11; the check was missing it, not the
 * seat rule. */
static int is_facedown_position(uint8_t position) {
    return position == 0x02u || position == 0x08u || position == 0x0Au;
}
static int is_valid_card_location(uint8_t location) {
    return location == 0x01u || location == 0x02u || location == 0x04u ||
           location == 0x08u || location == 0x10u || location == 0x20u ||
           location == 0x40u || location == 0x80u;
}

int ocg_duel_filter_batch(const uint8_t *in, uint32_t in_len, int seat,
                          uint8_t *out, uint32_t out_capacity, uint32_t *out_len,
                          uint32_t *unknown_types) {
    if (out_len) *out_len = 0;
    if (unknown_types) *unknown_types = 0;
    if (!in || !out || seat < 0 || seat > 1) return OCG_AUDIENCE_MALFORMED;

    uint32_t read = 0;
    uint32_t write = 0;
    uint32_t unknown = 0;

    while (read < in_len) {
        if (read + 4u > in_len) return OCG_AUDIENCE_MALFORMED;
        const uint32_t frame_len = rd_u32(in + read);
        if (frame_len < 1u || frame_len > in_len - read - 4u) return OCG_AUDIENCE_MALFORMED;
        if (write + 4u + frame_len > out_capacity) return OCG_AUDIENCE_BUFFER_TOO_SMALL;

        memcpy(out + write, in + read, 4u + frame_len);
        uint8_t *payload = out + write + 4u;
        const uint8_t type = payload[0];

        if (type == OCG_MSG_DRAW) {
            if (frame_len < 5u) return OCG_AUDIENCE_MALFORMED;
            const uint8_t owner = payload[1];
            const uint32_t count = rd_u32(payload + 2);
            /* frame_len counts the type byte: 1 + 1 player + 4 count + 8n */
            if ((uint64_t)6u + (uint64_t)count * 8u != frame_len) return OCG_AUDIENCE_MALFORMED;
            if (owner != (uint8_t)seat) {
                for (uint32_t i = 0; i < count; ++i) wr_u32(payload + 6u + i * 8u, 0u);
            }
        } else if (type == OCG_MSG_MOVE) {
            if (frame_len != 29u) return OCG_AUDIENCE_MALFORMED;
            if (!move_is_public(payload + 1, frame_len - 1u)) wr_u32(payload + 1, 0u);
        } else {
            unknown++;
        }

        write += 4u + frame_len;
        read += 4u + frame_len;
    }

    if (out_len) *out_len = write;
    if (unknown_types) *unknown_types = unknown;
    return OCG_AUDIENCE_OK;
}


/* ---- classification (#83, slice 3) ---------------------------------------
 *
 * Every case below was read from the pinned core's own writer, not guessed.
 * Line references are to edo9300/ygopro-core @ e09e644d and are repeated in
 * docs/duel/AUDIENCE_MATRIX.md.
 *
 * PUBLIC means the writer puts no card code in the payload, or the card is
 * revealed to both seats by the rules at the moment the message is emitted.
 * REFUSE means the type either carries an identity this slice does not redact
 * yet, or its payload has not been verified: both fail closed. */
/* Exact payload shape for the addressed prompts whose writers I have read. A
 * frame that claims to be one of these and carries a different payload is
 * refused rather than handed to a seat. `frame_len` counts the type byte, so
 * every constant below is 1 + the payload the core writes; `payload` points at
 * the addressed player byte. loc_info is 10 bytes on the wire because the core
 * writes its four fields separately (duel.cpp:167).
 *
 * Every classified addressed type has an exact writer-derived frame check.
 * The default arm rejects any type not explicitly handled here. */
static int addressed_payload_ok(uint8_t type, const uint8_t *payload, uint32_t frame_len) {
    switch (type) {
    case 10: { /* MSG_SELECT_BATTLECMD (playerop.cpp:21):
                  player, u32 chains, chains x 19, u32 attacks, attacks x 8,
                  u8 to_m2, u8 to_ep */
        if (frame_len < 12u) return 0;
        const uint32_t chains = rd_u32(payload + 1);
        const uint64_t after_chains = 5u + (uint64_t)chains * 19u;
        /* +1 for the type byte: everything above is measured in payload bytes. */
        if (after_chains + 4u + 2u + 1u > (uint64_t)frame_len) return 0;
        const uint32_t attacks = rd_u32(payload + after_chains);
        if ((uint64_t)frame_len != after_chains + 4u + (uint64_t)attacks * 8u + 2u + 1u) return 0;
        uint64_t off = 5u;
        for (uint32_t i = 0; i < chains; ++i, off += 19u)
            if (payload[off + 4u] > 1u || !is_valid_card_location(payload[off + 5u])) return 0;
        off = after_chains + 4u;
        for (uint32_t i = 0; i < attacks; ++i, off += 8u)
            if (payload[off + 4u] > 1u || !is_valid_card_location(payload[off + 5u])) return 0;
        return payload[off] <= 1u && payload[off + 1u] <= 1u;
    }
    case 12: /* MSG_SELECT_EFFECTYN (playerop.cpp:169): player, u32 code,
                loc_info, u64 desc */
        return frame_len == 24u;
    case 13: /* MSG_SELECT_YESNO (playerop.cpp:192): player, u64 desc */
        return frame_len == 10u;
    case 14: { /* MSG_SELECT_OPTION (playerop.cpp:220): player, u8 count,
                  count x u64 desc */
        if (frame_len < 3u) return 0;
        return (uint64_t)frame_len == 3u + (uint64_t)payload[1] * 8u;
    }
    case 15: { /* MSG_SELECT_CARD (playerop.cpp:306): player, cancelable,
                  u32 min, u32 max, u32 count, count x (u32 code, loc_info) */
        if (frame_len < 15u) return 0;
        const uint32_t count = rd_u32(payload + 10);
        if ((uint64_t)frame_len != 15u + (uint64_t)count * 14u) return 0;
        for (uint32_t i = 0; i < count; ++i)
            if (payload[14u + i * 14u + 4u] > 1u) return 0;
        return 1;
    }
    case 16: { /* MSG_SELECT_CHAIN (playerop.cpp:477): player, u8 spe_count,
                  u8 forced, u32 hint x2, u32 count,
                  count x (u32 code, loc_info, u64 desc, u8 client_mode) */
        if (frame_len < 16u) return 0;
        const uint32_t count = rd_u32(payload + 11);
        if ((uint64_t)frame_len != 16u + (uint64_t)count * 23u) return 0;
        for (uint32_t i = 0; i < count; ++i) {
            const uint8_t *entry = payload + 15u + i * 23u;
            if (entry[4] > 1u || !is_valid_card_location(entry[5])) return 0;
            const uint32_t position = rd_u32(entry + 10u);
            if (position != 0u && !is_position_bits((uint8_t)position)) return 0;
        }
        return 1;
    }
    case 19: /* MSG_SELECT_POSITION (playerop.cpp:624): player, u32 code,
                u8 positions */
        return frame_len == 7u;
    case 20: { /* MSG_SELECT_TRIBUTE (playerop.cpp:665): player, cancelable,
                  u32 min, u32 max, u32 count,
                  count x (u32 code, u8 ctrl, u8 loc, u32 seq, u8 release) */
        if (frame_len < 15u) return 0;
        const uint32_t count = rd_u32(payload + 10);
        if ((uint64_t)frame_len != 15u + (uint64_t)count * 11u) return 0;
        for (uint32_t i = 0; i < count; ++i)
            if (payload[14u + i * 11u + 4u] > 1u) return 0;
        return 1;
    }
    case 11: { /* MSG_SELECT_IDLECMD (playerop.cpp:72): six u32-counted
                  groups, then to-BP, to-EP and shuffle flags. */
        static const uint8_t entry_sizes[6] = {10u, 10u, 7u, 10u, 10u, 19u};
        const uint32_t payload_len = frame_len - 1u;
        uint32_t off = 1u; /* player byte */
        for (uint32_t group = 0; group < 6u; ++group) {
            if (off > payload_len || payload_len - off < 4u) return 0;
            const uint32_t count = rd_u32(payload + off);
            off += 4u;
            if ((uint64_t)count > ((uint64_t)payload_len - off) / entry_sizes[group]) return 0;
            for (uint32_t i = 0; i < count; ++i) {
                const uint8_t *entry = payload + off + (uint64_t)i * entry_sizes[group];
                if (entry[4] > 1u || !is_valid_card_location(entry[5])) return 0;
            }
            off += count * entry_sizes[group];
        }
        if (payload_len - off != 3u) return 0;
        return payload[off] <= 1u && payload[off + 1u] <= 1u && payload[off + 2u] <= 1u;
    }
    case 18: /* MSG_SELECT_PLACE (playerop.cpp:16436) */
    case 24: /* MSG_SELECT_DISFIELD: same writer/layout */
        return frame_len == 7u; /* type, player, count, u32 flag */
    case 21: /* MSG_SORT_CHAIN */
    case 25: { /* MSG_SORT_CARD (playerop.cpp: process SortCard): 13-byte entries */
        if (frame_len < 6u) return 0;
        const uint32_t count = rd_u32(payload + 1);
        if ((uint64_t)frame_len != 6u + (uint64_t)count * 13u) return 0;
        for (uint32_t i = 0; i < count; ++i)
            if (payload[9u + i * 13u] > 1u) return 0;
        return 1;
    }
    case 22: { /* MSG_SELECT_COUNTER: player, u16 type, u16 required,
                  u32 count, count x (code4, ctrl1, loc1, seq1, counters2) */
        if (frame_len < 10u) return 0;
        const uint32_t count = rd_u32(payload + 5);
        if ((uint64_t)frame_len != 10u + (uint64_t)count * 9u) return 0;
        for (uint32_t i = 0; i < count; ++i)
            if (payload[9u + i * 9u + 4u] > 1u) return 0;
        return 1;
    }
    case 23: { /* MSG_SELECT_SUM: player, mode, acc/min/max, mandatory count,
                  mandatory 18-byte entries, optional count, optional 18-byte entries */
        if (frame_len < 23u) return 0; /* type + 22-byte fixed payload */
        const uint32_t payload_len = frame_len - 1u;
        const uint32_t mandatory = rd_u32(payload + 14);
        const uint64_t optional_count_at = 18u + (uint64_t)mandatory * 18u;
        if (optional_count_at + 4u > payload_len) return 0;
        const uint32_t optional = rd_u32(payload + optional_count_at);
        if (optional_count_at + 4u + (uint64_t)optional * 18u != payload_len) return 0;
        for (uint32_t i = 0; i < mandatory; ++i)
            if (payload[18u + i * 18u + 4u] > 1u) return 0;
        const uint64_t optional_entries_at = optional_count_at + 4u;
        for (uint32_t i = 0; i < optional; ++i)
            if (payload[optional_entries_at + (uint64_t)i * 18u + 4u] > 1u) return 0;
        return 1;
    }
    case 26: { /* MSG_SELECT_UNSELECT_CARD: two count-prefixed lists of
                  (u32 code, loc_info[10]) entries */
        if (frame_len < 20u) return 0;
        const uint32_t payload_len = frame_len - 1u;
        const uint32_t selectable = rd_u32(payload + 11);
        const uint64_t unselect_count_at = 15u + (uint64_t)selectable * 14u;
        if (unselect_count_at + 4u > payload_len) return 0;
        const uint32_t unselectable = rd_u32(payload + unselect_count_at);
        if (unselect_count_at + 4u + (uint64_t)unselectable * 14u != payload_len) return 0;
        for (uint32_t i = 0; i < selectable; ++i)
            if (payload[15u + i * 14u + 4u] > 1u) return 0;
        const uint64_t unselect_entries_at = unselect_count_at + 4u;
        for (uint32_t i = 0; i < unselectable; ++i)
            if (payload[unselect_entries_at + (uint64_t)i * 14u + 4u] > 1u) return 0;
        return 1;
    }
    case 31: { /* MSG_CONFIRM_CARDS (operations.cpp:490 and :2936):
                  player, u32 count, count x (u32 code, u8 ctrl, u8 loc,
                  u32 seq) */
        if (frame_len < 6u) return 0;
        const uint32_t count = rd_u32(payload + 1);
        return (uint64_t)frame_len == 6u + (uint64_t)count * 10u;
    }
    case 140: /* MSG_ANNOUNCE_RACE: player, u8 count, u64 available */
        return frame_len == 11u;
    case 141: /* MSG_ANNOUNCE_ATTRIB: player, u8 count, u32 available */
        return frame_len == 7u;
    case 142: /* MSG_ANNOUNCE_CARD */
    case 143: { /* MSG_ANNOUNCE_NUMBER: player, u8 count, count x u64 option */
        if (frame_len < 3u) return 0;
        return (uint64_t)frame_len == 3u + (uint64_t)payload[1] * 8u;
    }
    default:
        /* Every classified addressed type above has a complete writer-derived
           shape check. Unknown types never reach this function. */
        return 0;
    }
}

/* Redact hidden candidate identities inside addressed card-selection prompts.
 * The prompt itself is private to its addressed seat, but its candidate list can
 * include cards controlled by the opponent. loc_info is serialized as:
 * controller:u8, location:u8, sequence:u32, position:u32 (10 bytes).
 *
 * SELECT_CARD (15) and SELECT_UNSELECT_CARD (26) carry position, so preserve
 * public face-up opponent identities and zero hidden/facedown opponent codes.
 * SELECT_TRIBUTE (20) has no position field; conservatively zero every
 * opponent-controlled candidate identity. Candidate order/indexes are not
 * changed: DuelController owns presentation shuffling and the private index map.
 */
static int candidate_is_hidden_from_seat(uint8_t controller, uint32_t position,
                                         int seat) {
    return controller != (uint8_t)seat &&
           (position & (OCG_POS_FACEUP_ATTACK | OCG_POS_FACEUP_DEFENSE)) == 0u;
}

static int candidate_identity_hidden(uint8_t controller, uint8_t location,
                                     uint32_t position, int seat) {
    /* Project rule: deck identity/order is private even from its owner.
     * Other opponent cards are hidden unless their position is face-up. */
    return location == 0x01u ||
           candidate_is_hidden_from_seat(controller, position, seat);
}

/* Owner decision, 2026-12-30: the addressed player sees the identities of cards
 * in its own Deck in SELECT_SUM (23) and SELECT_UNSELECT_CARD (26), the same way
 * an effect-search SELECT_CARD shows its candidates. The test is on the seat that
 * is reading, not on the card: a prompt addressed to the opponent that lists
 * those same Deck cards still has them zeroed. SORT_CARD (25) keeps Deck
 * identity private for its owner too, and nothing else inherits this. */
static int prompt_shows_own_deck_identity(uint8_t type) {
    return type == 23u || type == 26u;
}

static int candidate_identity_hidden_in_prompt(uint8_t controller,
                                               uint8_t location,
                                               uint32_t position, int seat,
                                               uint8_t type) {
    if (prompt_shows_own_deck_identity(type) && location == 0x01u &&
        controller == (uint8_t)seat) {
        return 0;
    }
    return candidate_identity_hidden(controller, location, position, seat);
}

static void redact_addressed_candidates(uint8_t *frame, uint32_t framed_len,
                                        uint8_t type, int seat) {
    if (!frame || framed_len < 5u) return;
    const uint32_t frame_len = rd_u32(frame); /* includes the type byte */
    if (frame_len + 4u != framed_len) return;

    if (type == 10u) { /* SELECT_BATTLECMD: chains + attacks */
        const uint32_t chains = rd_u32(frame + 6u);
        uint64_t off = 10u;
        for (uint32_t i = 0; i < chains; ++i, off += 19u) {
            uint8_t *entry = frame + off;
            memset(entry + 6u, 0, 4u); /* exact sequence */
            if (candidate_identity_hidden(entry[4], entry[5], 0u, seat)) {
                wr_u32(entry, 0u);
                memset(entry + 10u, 0, 9u); /* description + client mode */
            }
        }
        const uint32_t attacks = rd_u32(frame + off);
        off += 4u;
        for (uint32_t i = 0; i < attacks; ++i, off += 8u) {
            uint8_t *entry = frame + off;
            entry[6] = 0u; /* exact sequence */
            if (candidate_identity_hidden(entry[4], entry[5], 0u, seat))
                wr_u32(entry, 0u);
        }
    } else if (type == 11u) { /* SELECT_IDLECMD: six count-prefixed groups */
        static const uint8_t entry_sizes[6] = {10u, 10u, 7u, 10u, 10u, 19u};
        uint8_t *payload = frame + 5u;
        uint32_t off = 1u;
        for (uint32_t group = 0; group < 6u; ++group) {
            const uint32_t count = rd_u32(payload + off);
            off += 4u;
            for (uint32_t i = 0; i < count; ++i) {
                uint8_t *entry = payload + off + i * entry_sizes[group];
                if (group == 2u) entry[6] = 0u;
                else memset(entry + 6u, 0, 4u);
                if (candidate_identity_hidden(entry[4], entry[5], 0u, seat)) {
                    wr_u32(entry, 0u);
                    if (group == 5u) memset(entry + 10u, 0, 9u);
                }
            }
            off += count * entry_sizes[group];
        }
    } else if (type == 16u) { /* SELECT_CHAIN: candidate code + loc_info + desc */
        const uint32_t count = rd_u32(frame + 16u);
        for (uint32_t i = 0; i < count; ++i) {
            uint8_t *entry = frame + 20u + i * 23u;
            const uint32_t position = rd_u32(entry + 10u);
            memset(entry + 6u, 0, 4u); /* exact sequence */
            if (candidate_identity_hidden(entry[4], entry[5], position, seat)) {
                wr_u32(entry, 0u);
                memset(entry + 10u, 0, 4u); /* hidden position */
                memset(entry + 14u, 0, 9u); /* description + client mode */
            }
        }
    } else if (type == 12u) { /* SELECT_EFFECTYN: player, code, loc_info, description */
        if (frame_len != 24u) return;
        const uint8_t controller = frame[10u];
        const uint8_t location = frame[11u];
        const uint32_t position = rd_u32(frame + 16u);
        const int hidden = candidate_identity_hidden(controller, location, position, seat);
        memset(frame + 12u, 0, 4u); /* exact sequence */
        if (hidden) {
            wr_u32(frame + 6u, 0u);
            memset(frame + 16u, 0, 4u);
            /* SELECT_EFFECTYN ends at the u64 description: 8 bytes at offset
             * 20 of a 28-byte record, and no client-mode byte follows it the
             * way SELECT_CHAIN's does. Nine bytes wrote one past the frame. */
            memset(frame + 20u, 0, 8u); /* hidden effect description */
        }
    } else if (type == 19u) { /* SELECT_POSITION has no loc_info: hide its code */
        if (frame_len == 7u) wr_u32(frame + 6u, 0u);
    } else if (type == 15u) { /* SELECT_CARD: fixed header then 14-byte candidates */
        if (frame_len < 15u) return;
        const uint32_t count = rd_u32(frame + 15u);
        for (uint32_t i = 0; i < count; ++i) {
            uint8_t *entry = frame + 19u + i * 14u;
            const uint8_t controller = entry[4];
            const uint32_t position = rd_u32(entry + 10u);
            const int hidden = candidate_is_hidden_from_seat(controller, position, seat);
            memset(entry + 6u, 0, 4u); /* exact sequence */
            if (hidden) {
                wr_u32(entry, 0u);
                memset(entry + 10u, 0, 4u);
            }
        }
    } else if (type == 20u) { /* SELECT_TRIBUTE: 11-byte entries, no position */
        if (frame_len < 15u) return;
        const uint32_t count = rd_u32(frame + 15u);
        for (uint32_t i = 0; i < count; ++i) {
            uint8_t *entry = frame + 19u + i * 11u;
            memset(entry + 6u, 0, 4u); /* exact sequence */
            if (entry[4] != (uint8_t)seat || entry[5] == 0x01u) {
                wr_u32(entry, 0u);
                entry[10] = 0u; /* hidden/deck candidate's release value */
            }
        }
    } else if (type == 25u) { /* SORT_CARD: entries have no position field */
        if (frame_len < 6u) return;
        const uint32_t count = rd_u32(frame + 6u);
        for (uint32_t i = 0; i < count; ++i) {
            uint8_t *entry = frame + 10u + i * 13u;
            const uint32_t location = rd_u32(entry + 5u);
            memset(entry + 9u, 0, 4u); /* exact sequence */
            /* The core also uses SORT_CARD for top-of-deck ordering. Deck
             * identity/order is hidden even from its owner under the project
             * contract, so never expose deck codes in a sort prompt. For
             * other locations, hide opponent-controlled cards conservatively
             * because this writer does not include position/visibility bits. */
            if (location == 0x01u || entry[4] != (uint8_t)seat)
                wr_u32(entry, 0u);
        }
    } else if (type == 22u) { /* SELECT_COUNTER: entries have no position field */
        if (frame_len < 10u) return;
        const uint32_t count = rd_u32(frame + 10u);
        for (uint32_t i = 0; i < count; ++i) {
            uint8_t *entry = frame + 14u + i * 9u;
            entry[6] = 0u; /* exact sequence */
            if (entry[4] != (uint8_t)seat || entry[5] == 0x01u) {
                wr_u32(entry, 0u);
                entry[7] = 0u; entry[8] = 0u; /* hidden/deck counter amount */
            }
        }
    } else if (type == 23u) { /* SELECT_SUM: 18-byte mandatory and optional entries */
        if (frame_len < 23u) return;
        const uint32_t mandatory = rd_u32(frame + 19u);
        const uint64_t optional_count_at = 23u + (uint64_t)mandatory * 18u;
        if (optional_count_at + 4u > framed_len) return;
        const uint32_t optional = rd_u32(frame + optional_count_at);
        uint8_t *entry = frame + 23u;
        for (uint32_t i = 0; i < mandatory; ++i, entry += 18u) {
            const uint32_t position = rd_u32(entry + 10u);
            const int hidden = candidate_identity_hidden_in_prompt(entry[4], entry[5], position, seat, type);
            memset(entry + 6u, 0, 4u); /* exact sequence */
            if (hidden) {
                wr_u32(entry, 0u);
                memset(entry + 10u, 0, 4u);
                wr_u32(entry + 14u, 0u);
            }
        }
        entry = frame + (uint32_t)optional_count_at + 4u;
        for (uint32_t i = 0; i < optional; ++i, entry += 18u) {
            const uint32_t position = rd_u32(entry + 10u);
            const int hidden = candidate_identity_hidden_in_prompt(entry[4], entry[5], position, seat, type);
            memset(entry + 6u, 0, 4u); /* exact sequence */
            if (hidden) {
                wr_u32(entry, 0u);
                memset(entry + 10u, 0, 4u);
                wr_u32(entry + 14u, 0u);
            }
        }
    } else if (type == 26u) { /* SELECT_UNSELECT_CARD: two 14-byte loc_info lists */
        if (frame_len < 20u) return;
        const uint32_t selectable = rd_u32(frame + 16u);
        uint64_t unselect_count_at = 20u + (uint64_t)selectable * 14u;
        if (unselect_count_at + 4u > framed_len) return;
        const uint32_t unselectable = rd_u32(frame + unselect_count_at);
        uint8_t *entry = frame + 20u;
        for (uint32_t i = 0; i < selectable; ++i, entry += 14u) {
            const uint32_t position = rd_u32(entry + 10u);
            const int hidden = candidate_identity_hidden_in_prompt(entry[4], entry[5], position, seat, type);
            memset(entry + 6u, 0, 4u); /* exact sequence */
            if (hidden) {
                wr_u32(entry, 0u);
                memset(entry + 10u, 0, 4u);
            }
        }
        entry = frame + (uint32_t)unselect_count_at + 4u;
        for (uint32_t i = 0; i < unselectable; ++i, entry += 14u) {
            const uint32_t position = rd_u32(entry + 10u);
            const int hidden = candidate_identity_hidden_in_prompt(entry[4], entry[5], position, seat, type);
            memset(entry + 6u, 0, 4u); /* exact sequence */
            if (hidden) {
                wr_u32(entry, 0u);
                memset(entry + 10u, 0, 4u);
            }
        }
    }
}

/* Exact writer-derived shapes for the currently allowlisted public frames.
 * frame_len includes the type byte. Variable-length messages use 64-bit
 * arithmetic before comparing lengths so hostile counts cannot wrap. */
static int public_payload_ok(uint8_t type, const uint8_t *p, uint32_t frame_len) {
    switch (type) {
    case 1: case 61: case 63: case 74: case 113: case 114:
        return frame_len == 1u;
    case 5:
        return frame_len == 3u && p[1] <= 2u;
    case 32: case 40:
        return frame_len == 2u && p[1] <= 1u;
    case 33: {
        if (frame_len < 6u || p[1] > 1u) return 0;
        const uint32_t count = rd_u32(p + 2);
        return 6u + (uint64_t)count * 4u == frame_len;
    }
    case 41: {
        if (frame_len != 3u) return 0;
        uint16_t phase = 0;
        memcpy(&phase, p + 1, sizeof phase);
        return phase == 0x01u || phase == 0x02u || phase == 0x04u ||
               phase == 0x08u || phase == 0x10u || phase == 0x20u ||
               phase == 0x40u || phase == 0x80u || phase == 0x100u ||
               phase == 0x200u;
    }
    case 60: case 62:
        return frame_len == 15u && p[5] <= 1u && is_field_location(p[6]);
    case 70:
        return frame_len == 33u && p[5] <= 1u && is_valid_card_location(p[6]) &&
               p[15] <= 1u && is_valid_card_location(p[16]) && rd_u32(p + 29) != 0u;
    case 71: case 72: case 73:
        return frame_len == 2u && p[1] != 0u;
    case 83: {
        if (frame_len < 5u) return 0;
        const uint32_t count = rd_u32(p + 1);
        if (5u + (uint64_t)count * 10u != frame_len) return 0;
        for (uint32_t i = 0; i < count; ++i)
            if (p[5u + i * 10u] > 1u || !is_valid_card_location(p[6u + i * 10u])) return 0;
        return 1;
    }
    case 91:
        return frame_len == 6u && p[1] <= 1u;
    case 92: /* player, u32 amount; Recover emits only non-zero amounts */
        return frame_len == 6u && p[1] <= 1u && rd_u32(p + 2) != 0u;
    case 94: /* player, u32 resulting LP; zero is a valid state */
        return frame_len == 6u && p[1] <= 1u;
    case 100: /* player, u32 cost; PayLPCost emits only positive costs */
        return frame_len == 6u && p[1] <= 1u && rd_u32(p + 2) != 0u;
    case 112:
        return frame_len == 1u;
    case 101: { /* u16 counter type, u8 controler, u8 location, u8 sequence,
                   u16 count. A counter can only be placed on a face-up field
                   card (card.cpp:2282), so a frame naming any other location is
                   refused rather than shown: the same field would otherwise
                   name a position inside a zone this seat must not see. */
        if (frame_len != 8u) return 0;
        if (p[3] > 1u) return 0;
        if (p[4] != 0x04u && p[4] != 0x08u) return 0; /* MZONE, SZONE */
        return p[5] <= 4u;
    }
    case 102: { /* same layout as 101, and the same field-zone rule */
        if (frame_len != 8u) return 0;
        if (p[3] > 1u) return 0;
        if (p[4] != 0x04u && p[4] != 0x08u) return 0; /* MZONE, SZONE */
        return p[5] <= 4u;
    }
    case 130: { /* player, count, count coin results, each 0 or 1 */
        if (frame_len < 3u) return 0;
        if (p[1] > 1u) return 0;
        const uint32_t count = p[2];
        if ((uint64_t)frame_len != 3u + (uint64_t)count) return 0;
        for (uint32_t i = 0; i < count; ++i)
            if (p[3u + i] > 1u) return 0;
        return 1;
    }
    case 131: { /* player, count, count die results, each 1-6 */
        if (frame_len < 3u) return 0;
        if (p[1] > 1u) return 0;
        const uint32_t count = p[2];
        if ((uint64_t)frame_len != 3u + (uint64_t)count) return 0;
        for (uint32_t i = 0; i < count; ++i)
            if (p[3u + i] < 1u || p[3u + i] > 6u) return 0;
        return 1;
    }
    case 64: /* code, loc_info; core sets the card face-up attack before writing */
        return frame_len == 15u && p[5] <= 1u && p[6] == 0x04u &&
               rd_u32(p + 7u) <= 6u && rd_u32(p + 11u) == 0x01u;
    case 65:
        return frame_len == 1u;
    case 110:
        return frame_len == 21u && p[1] <= 1u && p[11] <= 1u;
    case 111:
        return frame_len == 39u && p[1] <= 1u && p[20] <= 1u;
    case 132: /* MSG_ROCK_PAPER_SCISSORS: one u8 flag, 0 on the first ask and 1
                  when the core asks again after a draw - playerop.cpp:1118,
                  :1125 */
        return frame_len == 2u && p[1] <= 1u;
    case 133: /* MSG_HAND_RES: one u8 packed result, hand0 | hand1 << 2 -
                  playerop.cpp:1132. A result, not a prompt: no answer. */
        return frame_len == 2u;
    case 75: case 76: {
        /* MSG_CHAIN_NEGATED (operations.cpp:37) and MSG_CHAIN_DISABLED
           (operations.cpp:59, processor.cpp:4176) write one u8 chain count and
           nothing else. Both writers clamp the count into [1, chain size]
           before writing it, so 0 is not a frame this core can produce. */
        return frame_len == 2u && p[1] >= 1u;
    }
    case 93: case 96: {
        /* MSG_EQUIP (card.cpp:1557-1559) and MSG_CARD_TARGET
           (card.cpp:2351-2352) each write two loc_infos: controller, location,
           u32 sequence, u32 position, twice. The core writes these for cards
           that are on the field, so a frame naming hand, deck or grave would
           hand the other seat a position it must not see; refuse it instead of
           showing it. Same field-zone rule as MSG_ADD_COUNTER. */
        if (frame_len != 21u) return 0;
        if (p[1] > 1u || p[11] > 1u) return 0;
        if ((p[2] != 0x04u && p[2] != 0x08u) || (p[12] != 0x04u && p[12] != 0x08u)) return 0;
        if (rd_u32(p + 3) > 4u || rd_u32(p + 13) > 4u) return 0;
        return 1;
    }
    default:
        return 0;
    }
}

int ocg_audience_classify(uint8_t type) {
    switch (type) {
    /* --- redacted per seat ------------------------------------------------ */
    case OCG_MSG_HINT: /* routed by subtype: HINT_EVENT, HINT_SELECTMSG and the
                          three announce answers; HINT_CODE and the rest refuse */
        return OCG_AUD_HINT;
    case 90: /* MSG_DRAW: operations.cpp:482 writes each drawn code */
        return OCG_AUD_DRAW;
    case 50: /* MSG_MOVE: field.cpp/processor.cpp write the moved code */
        return OCG_AUD_MOVE;
    case 55: /* MSG_SWAP: two code + loc_info pairs; each identity is separately private */
        return OCG_AUD_SWAP;

    /* --- public: no card identity in the payload ------------------------- */
    case 1:   /* MSG_RETRY */
    case 5:   /* MSG_WIN */
    case 32:  /* MSG_SHUFFLE_DECK */
    case 40:  /* MSG_NEW_TURN */
    case 41:  /* MSG_NEW_PHASE */
    case 60:  /* MSG_SUMMONING: a normal summon is face-up */
    case 61:  /* MSG_SUMMONED */
    case 64:  /* MSG_FLIPSUMMONING: core changes position to face-up before writing */
    case 65:  /* MSG_FLIPSUMMONED */
    case 62:  /* MSG_SPSUMMONING: operations.cpp:3144 and :3361 already write a
                 zero code when the special summon is face-down */
    case 63:  /* MSG_SPSUMMONED */
    case 70:  /* MSG_CHAINING: a chain link is revealed by rule */
    case 71:  /* MSG_CHAINED */
    case 72:  /* MSG_CHAIN_SOLVING */
    case 73:  /* MSG_CHAIN_SOLVED */
    case 74:  /* MSG_CHAIN_END */
    case 83:  /* MSG_BECOME_TARGET: locations only */
    case 91:  /* MSG_DAMAGE */
    case 92:  /* MSG_RECOVER: player + amount, operations.cpp Recover step 1 */
    case 94:  /* MSG_LPUPDATE: player + resulting LP, field.cpp SetLP/tag-swap */
    case 100: /* MSG_PAY_LPCOST: player + amount, operations.cpp PayLPCost */
    case 101: /* MSG_ADD_COUNTER: counter type, loc_info, count - card.cpp:2247.
                 card::add_counter only proceeds when is_can_add_counter found
                 LOCATION_ONFIELD and POS_FACEUP (card.cpp:2282), so the named
                 card is one both seats can already see. The shape check still
                 refuses any other location rather than trusting that. */
    case 102: /* MSG_REMOVE_COUNTER: counter type, controler, location,
                 sequence, count - card.cpp:1877 and :2030. Same fields as 101
                 and the same rule: only a field zone is shown, because those
                 fields would otherwise name a position inside a hidden zone. */
    case 130: /* MSG_TOSS_COIN: player, count, count results - operations.cpp:6034 */
    case 131: /* MSG_TOSS_DICE: player, count, count results - operations.cpp:6112 */
    case 132: /* MSG_ROCK_PAPER_SCISSORS: u8 flag only - playerop.cpp:1118 */
    case 133: /* MSG_HAND_RES: u8 packed result - playerop.cpp:1132 */
    case 75:  /* MSG_CHAIN_NEGATED: one u8 chain count - operations.cpp:37 */
    case 76:  /* MSG_CHAIN_DISABLED: one u8 chain count - operations.cpp:59,
                 processor.cpp:4176 */
    case 93:  /* MSG_EQUIP: two loc_infos - card.cpp:1557-1559 */
    case 96:  /* MSG_CARD_TARGET: two loc_infos - card.cpp:2351-2352 */
    case 110: /* MSG_ATTACK: locations only */
    case 111: /* MSG_BATTLE: locations only */
    case 112: /* MSG_ATTACK_DISABLED: no payload */
    case 113: /* MSG_DAMAGE_STEP_START */
    case 114: /* MSG_DAMAGE_STEP_END */
        return OCG_AUD_PUBLIC;
    case 33: /* MSG_SHUFFLE_HAND: player, count, count card codes */
        return OCG_AUD_HAND_SHUFFLE;

    /* --- addressed: only the named seat receives it ----------------------- */
    /* Prompts. Each one starts with the player byte of the seat that must
     * answer it, and the candidate lists inside are that seat's own cards. */
    case 10:  /* MSG_SELECT_BATTLECMD */
    case 11:  /* MSG_SELECT_IDLECMD */
    case 12:  /* MSG_SELECT_EFFECTYN */
    case 13:  /* MSG_SELECT_YESNO */
    case 14:  /* MSG_SELECT_OPTION */
    case 15:  /* MSG_SELECT_CARD */
    case 16:  /* MSG_SELECT_CHAIN */
    case 18:  /* MSG_SELECT_PLACE */
    case 19:  /* MSG_SELECT_POSITION */
    case 20:  /* MSG_SELECT_TRIBUTE */
    case 21:  /* MSG_SORT_CHAIN */
    case 22:  /* MSG_SELECT_COUNTER */
    case 23:  /* MSG_SELECT_SUM */
    case 24:  /* MSG_SELECT_DISFIELD */
    case 25:  /* MSG_SORT_CARD */
    case 26:  /* MSG_SELECT_UNSELECT_CARD */
    case 31:  /* MSG_CONFIRM_CARDS: u8 player, u32 count, then count x (u32 code,
                 u8 controller, u8 location, u32 sequence) - libduel.cpp:891 and
                 operations.cpp:490 and :2936. The first byte is the seat that is
                 shown the cards (operations.cpp:491 writes 1 - playerid, i.e. the
                 opponent of the player who drew), so the frame is one seat's
                 information and the other seat must not receive it at all. */
    case 140: /* MSG_ANNOUNCE_RACE */
    case 141: /* MSG_ANNOUNCE_ATTRIB */
    case 142: /* MSG_ANNOUNCE_CARD */
    case 143: /* MSG_ANNOUNCE_NUMBER */
        return OCG_AUD_ADDRESSED;

    /* --- refused: identity-bearing, redaction not implemented yet --------- */
    case 53:  /* MSG_POS_CHANGE: a face-down change must not reveal the code */
    case 54:  /* MSG_SET: a set card's identity is not public */
    case 160: /* MSG_CARD_HINT: a hint about a private zone is not public */
        return OCG_AUD_LOCATION;

    /* --- everything else: not classified, so not passed ------------------ */
    default:
        return OCG_AUD_REFUSE;
    }
}

/* A rejected location-bearing frame, reported by field value for CI diagnosis.
 *
 * The card code is deliberately not printed. This log is public, and a code is
 * the identity of a face-down card; a diagnostic that leaks what the validator
 * refused would be a worse bug than the one it is chasing. Field values and the
 * frame length are enough to say which check fired. */
static void report_location_frame(const char *what, uint32_t frame_len,
                                  uint8_t controler, uint8_t location,
                                  uint32_t sequence, uint32_t position) {
    fprintf(stderr,
            "%s rejected: frame_len=%u controler=%u location=0x%02X sequence=%u position=0x%02X\n",
            what, frame_len, (unsigned)controler, (unsigned)location,
            sequence, position);
}

int ocg_duel_view_batch(const uint8_t *in, uint32_t in_len, int seat,
                        uint8_t *out, uint32_t out_capacity, uint32_t *out_len,
                        uint8_t *refused_type) {
    if (out_len) *out_len = 0;
    if (refused_type) *refused_type = 0;
    if (!in || !out || seat < 0 || seat > 1) return OCG_AUDIENCE_MALFORMED;

    uint32_t read = 0;
    uint32_t write = 0;
    while (read < in_len) {
        /* Distinguish truncated length-prefix from an invalid declared frame
         * length in exact-head CI without logging any message payload. */
        if (in_len - read < 4u) {
            if (refused_type) *refused_type = 0xFDu;
            return OCG_AUDIENCE_MALFORMED;
        }
        const uint32_t frame_len = rd_u32(in + read);
        if (frame_len < 1u || frame_len > in_len - read - 4u) {
            if (refused_type) *refused_type = 0xFCu;
            return OCG_AUDIENCE_MALFORMED;
        }
        if (write + 4u + frame_len > out_capacity) return OCG_AUDIENCE_BUFFER_TOO_SMALL;

        const uint8_t type = in[read + 4u];
        const int cls = ocg_audience_classify(type);
        if (cls == OCG_AUD_REFUSE) {
            if (refused_type) *refused_type = type;
            return OCG_AUDIENCE_REFUSED;
        }

        if (cls == OCG_AUD_SWAP) {
            /* MSG_SWAP (field.cpp swap_card): code1 + loc_info1 +
             * code2 + loc_info2. Each loc_info is controller, location,
             * u32 sequence, u32 position. The writer captures both locations
             * before exchanging control; original controller retains knowledge
             * of a facedown card, while face-up identities are public. */
            if (frame_len != 29u) {
                if (refused_type) *refused_type = type;
                return OCG_AUDIENCE_MALFORMED;
            }
            const uint8_t controller1 = in[read + 9u];
            const uint8_t location1 = in[read + 10u];
            const uint32_t sequence1 = rd_u32(in + read + 11u);
            const uint32_t position1 = rd_u32(in + read + 15u);
            const uint8_t controller2 = in[read + 23u];
            const uint8_t location2 = in[read + 24u];
            const uint32_t sequence2 = rd_u32(in + read + 25u);
            const uint32_t position2 = rd_u32(in + read + 29u);
            if (controller1 > 1u || controller2 > 1u ||
                !is_field_location(location1) || !is_field_location(location2) ||
                sequence1 > (location1 == 0x04u ? 6u : 7u) ||
                sequence2 > (location2 == 0x04u ? 6u : 7u) ||
                position1 > 0x0Fu || !is_position_bits((uint8_t)position1) ||
                position2 > 0x0Fu || !is_position_bits((uint8_t)position2)) {
                if (refused_type) *refused_type = type;
                return OCG_AUDIENCE_MALFORMED;
            }
            memcpy(out + write, in + read, 4u + frame_len);
            uint8_t *swap_payload = out + write + 4u;
            if (controller1 != (uint8_t)seat &&
                (position1 & (OCG_POS_FACEUP_ATTACK | OCG_POS_FACEUP_DEFENSE)) == 0u)
                wr_u32(swap_payload + 1u, 0u);
            if (controller2 != (uint8_t)seat &&
                (position2 & (OCG_POS_FACEUP_ATTACK | OCG_POS_FACEUP_DEFENSE)) == 0u)
                wr_u32(swap_payload + 15u, 0u);
            write += 4u + frame_len;
            read += 4u + frame_len;
            continue;
        }

        if (cls == OCG_AUD_HAND_SHUFFLE) {
            /* MSG_SHUFFLE_HAND: player, u32 count, count x u32 code.
             * The owner may retain known hand identities; the opponent may not. */
            if (frame_len < 6u || in[read + 5u] > 1u) { if (refused_type) *refused_type = type; return OCG_AUDIENCE_MALFORMED; }
            const uint32_t count = rd_u32(in + read + 6u);
            if (6u + (uint64_t)count * 4u != frame_len) { if (refused_type) *refused_type = type; return OCG_AUDIENCE_MALFORMED; }
            memcpy(out + write, in + read, 4u + frame_len);
            if (in[read + 5u] != (uint8_t)seat) {
                for (uint32_t i = 0; i < count; ++i)
                    wr_u32(out + write + 10u + i * 4u, 0u);
            }
            write += 4u + frame_len;
            read += 4u + frame_len;
            continue;
        }

        if (cls == OCG_AUD_PUBLIC && !public_payload_ok(type, in + read + 4u, frame_len)) {
            /* Preserve the offending type for exact-head diagnostics. The
             * batch still fails closed; this only makes malformed public
             * writer/layout mismatches actionable in CI logs. */
            if (refused_type) *refused_type = type;
            return OCG_AUDIENCE_MALFORMED;
        }

        if (cls == OCG_AUD_HINT) {
            /* MSG_HINT payload: type, subtype, player, u64 value.
             *
             * Only the subtypes a real duel actually emits are routed, and both
             * go to the named seat alone. Every other subtype stays refused.
             *
             * HINT_EVENT (1): an event/timing id, no card identity, but it is
             * still one seat's information.
             *
             * HINT_SELECTMSG (3): MUST stay seat-addressed, never public. The
             * core writes a card code into its value in several places
             * (operations.cpp writes card codes for several HINT_SELECTMSG prompts;
             * libduel.cpp writes the caller-supplied description), so the
             * opponent must not receive the addressed frame at all.
             *
             * Both appear in real duels: seeds 11, 22 and 33 emit only these
             * two subtypes, 11 bytes each. Refusing HINT_SELECTMSG stopped
             * every real duel on its first one.
             *
             * HINT_RACE, HINT_ATTRIB and HINT_NUMBER are the announce answers
             * and are routed for the same reason, to the seat they name and no
             * other. Refusing them cost every duel that reached an announce
             * prompt: the refusal aborts the whole batch, so the seat never saw
             * the prompt it had already been sent. */
            if (frame_len != 11u) { if (refused_type) *refused_type = type; return OCG_AUDIENCE_MALFORMED; }
            if (in[read + 5u] != OCG_HINT_EVENT && in[read + 5u] != OCG_HINT_SELECTMSG &&
                in[read + 5u] != OCG_HINT_RACE && in[read + 5u] != OCG_HINT_ATTRIB &&
                in[read + 5u] != OCG_HINT_NUMBER) {
                if (refused_type) *refused_type = type;
                return OCG_AUDIENCE_REFUSED;
            }
            const uint8_t addressed = in[read + 6u];
            if (addressed > 1u) { if (refused_type) *refused_type = type; return OCG_AUDIENCE_MALFORMED; }
            const uint32_t keep_from = read;
            read += 4u + frame_len;
            if (addressed != (uint8_t)seat) continue;
            memcpy(out + write, in + keep_from, 4u + frame_len);
            write += 4u + frame_len;
            continue;
        }

        if (cls == OCG_AUD_ADDRESSED) {
            /* Every supported prompt starts with its addressed player byte. */
            const uint32_t player_at = 5u;
            if (frame_len < 2u) { if (refused_type) *refused_type = type; return OCG_AUDIENCE_MALFORMED; }
            const uint8_t addressed = in[read + player_at];
            if (addressed > 1u) { if (refused_type) *refused_type = type; return OCG_AUDIENCE_MALFORMED; }
            if (!addressed_payload_ok(type, in + read + 5u, frame_len)) {
                if (refused_type) *refused_type = type;
                return OCG_AUDIENCE_MALFORMED;
            }
            const uint32_t keep_from = read;
            read += 4u + frame_len;
            if (addressed != (uint8_t)seat) continue; /* not this seat's frame */
            memcpy(out + write, in + keep_from, 4u + frame_len);
            redact_addressed_candidates(out + write, 4u + frame_len, type, seat);
            write += 4u + frame_len;
            continue;
        }

        memcpy(out + write, in + read, 4u + frame_len);
        uint8_t *payload = out + write + 4u;

        if (cls == OCG_AUD_DRAW) {
            if (frame_len < 5u) { if (refused_type) *refused_type = type; return OCG_AUDIENCE_MALFORMED; }
            const uint8_t owner = payload[1];
            const uint32_t count = rd_u32(payload + 2);
            if ((uint64_t)6u + (uint64_t)count * 8u != frame_len) { if (refused_type) *refused_type = type; return OCG_AUDIENCE_MALFORMED; }
            if (owner != (uint8_t)seat) {
                for (uint32_t i = 0; i < count; ++i) wr_u32(payload + 6u + i * 8u, 0u);
            }
        } else if (cls == OCG_AUD_LOCATION) {
            /* POS_FACEUP_ATTACK 0x1, POS_FACEDOWN_ATTACK 0x2,
             * POS_FACEUP_DEFENSE 0x4, POS_FACEDOWN_DEFENSE 0x8. */
            if (type == 53u) {
                /* u32 code, u8 controler, u8 location, u8 sequence,
                 * u8 previous_position, u8 current_position */
                if (frame_len != 10u)
                    {
                        report_location_frame("MSG_POS_CHANGE(len)", frame_len, 0u, 0u, 0u, 0u);
                        if (refused_type) *refused_type = type;
                        return OCG_AUDIENCE_MALFORMED;
                    }
                /* payload points at the type byte: code at +1, controler at +5,
                 * location +6, sequence +7, previous +8, current +9. */
                const uint8_t controler = payload[5];
                const uint8_t location = payload[6];
                const uint8_t sequence = payload[7];
                const uint8_t prev = payload[8], cur = payload[9];
                if (controler > 1u || !is_field_location(location) || sequence > 7u ||
                    !is_position_bits(prev) || !is_position_bits(cur))
                    {
                        report_location_frame("MSG_POS_CHANGE", frame_len, controler, location, sequence, cur);
                        if (refused_type) *refused_type = type;
                        return OCG_AUDIENCE_MALFORMED;
                    }
                if (controler != (uint8_t)seat && (prev & 0x0Au) && (cur & 0x0Au))
                    wr_u32(payload + 1, 0u);
            } else if (type == 54u) {
                /* u32 code, then loc_info(10) */
                if (frame_len != 15u)
                    {
                        report_location_frame("MSG_SET(len)", frame_len, 0u, 0u, 0u, 0u);
                        if (refused_type) *refused_type = type;
                        return OCG_AUDIENCE_MALFORMED;
                    }
                /* code at +1, then loc_info: controler +5, location +6. */
                const uint8_t controler = payload[5];
                const uint8_t location = payload[6];
                const uint32_t sequence = rd_u32(payload + 7);
                const uint32_t position = rd_u32(payload + 11);
                if (controler > 1u || !is_field_location(location) || sequence > 7u ||
                    !is_facedown_position((uint8_t)position))
                    {
                        report_location_frame("MSG_SET", frame_len, controler, location, sequence, position);
                        if (refused_type) *refused_type = type;
                        return OCG_AUDIENCE_MALFORMED;
                    }
                if (controler != (uint8_t)seat) wr_u32(payload + 1, 0u);
            } else { /* 160 MSG_CARD_HINT: loc_info(10), u8 type, u64 value */
                if (frame_len != 20u) { if (refused_type) *refused_type = type; return OCG_AUDIENCE_MALFORMED; }
                /* loc_info starts at +1: controler +1, location +2. */
                const uint8_t controler = payload[1];
                const uint8_t location = payload[2];
                const uint32_t position = rd_u32(payload + 7);
                if (controler > 1u || !is_valid_card_location(location) || position > 0x0Fu)
                    { if (refused_type) *refused_type = type; return OCG_AUDIENCE_MALFORMED; }
                if (controler != (uint8_t)seat) {
                    read += 4u + frame_len;
                    continue; /* fail closed: no opponent CARD_HINT crosses the seat boundary */
                }
            }
        } else if (cls == OCG_AUD_MOVE) {
            if (frame_len != 29u) { if (refused_type) *refused_type = type; return OCG_AUDIENCE_MALFORMED; }
            if (!move_is_public(payload + 1, frame_len - 1u)) wr_u32(payload + 1, 0u);
        }

        write += 4u + frame_len;
        read += 4u + frame_len;
    }
    if (out_len) *out_len = write;
    return OCG_AUDIENCE_OK;
}
