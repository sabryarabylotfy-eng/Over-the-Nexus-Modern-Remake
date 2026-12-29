/* Per-seat audience filtering for the raw OCG message stream (#83, slice 2).
 * Kept in its own translation unit so it can be tested without linking the
 * core. See ocg_bridge.h for the rules and the message layouts. */
#include "ocg_bridge.h"
#include "ocg_audience.h"

#include <string.h>

#define OCG_MSG_HINT 2
#define OCG_MSG_MOVE 50
#define OCG_MSG_DRAW 90
#define OCG_HINT_EVENT 1
#define OCG_HINT_SELECTMSG 3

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
int ocg_audience_classify(uint8_t type) {
    switch (type) {
    /* --- redacted per seat ------------------------------------------------ */
    case OCG_MSG_HINT: /* only HINT_EVENT is seat-addressed */
        return OCG_AUD_HINT;
    case 90: /* MSG_DRAW: operations.cpp:482 writes each drawn code */
        return OCG_AUD_DRAW;
    case 50: /* MSG_MOVE: field.cpp/processor.cpp write the moved code */
        return OCG_AUD_MOVE;

    /* --- public: no card identity in the payload ------------------------- */
    case 1:   /* MSG_RETRY */
    case 5:   /* MSG_WIN */
    case 32:  /* MSG_SHUFFLE_DECK */
    case 33:  /* MSG_SHUFFLE_HAND: counts, no codes */
    case 40:  /* MSG_NEW_TURN */
    case 41:  /* MSG_NEW_PHASE */
    case 60:  /* MSG_SUMMONING: a normal summon is face-up */
    case 61:  /* MSG_SUMMONED */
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
    case 110: /* MSG_ATTACK: locations only */
    case 111: /* MSG_BATTLE: locations only */
    case 113: /* MSG_DAMAGE_STEP_START */
    case 114: /* MSG_DAMAGE_STEP_END */
        return OCG_AUD_PUBLIC;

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

int ocg_duel_view_batch(const uint8_t *in, uint32_t in_len, int seat,
                        uint8_t *out, uint32_t out_capacity, uint32_t *out_len,
                        uint8_t *refused_type) {
    if (out_len) *out_len = 0;
    if (refused_type) *refused_type = 0;
    if (!in || !out || seat < 0 || seat > 1) return OCG_AUDIENCE_MALFORMED;

    uint32_t read = 0;
    uint32_t write = 0;
    while (read < in_len) {
        if (read + 4u > in_len) return OCG_AUDIENCE_MALFORMED;
        const uint32_t frame_len = rd_u32(in + read);
        if (frame_len < 1u || frame_len > in_len - read - 4u) return OCG_AUDIENCE_MALFORMED;
        if (write + 4u + frame_len > out_capacity) return OCG_AUDIENCE_BUFFER_TOO_SMALL;

        const uint8_t type = in[read + 4u];
        const int cls = ocg_audience_classify(type);
        if (cls == OCG_AUD_REFUSE) {
            if (refused_type) *refused_type = type;
            return OCG_AUDIENCE_REFUSED;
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
             * (playerop.cpp: pcard->data.code, pcard1/pcard2->data.code,
             * target->data.code), so the opponent must not receive it at all.
             *
             * Both appear in real duels: seeds 11, 22 and 33 emit only these
             * two subtypes, 11 bytes each. Refusing HINT_SELECTMSG stopped
             * every real duel on its first one. */
            if (frame_len != 11u) return OCG_AUDIENCE_MALFORMED;
            if (in[read + 5u] != OCG_HINT_EVENT && in[read + 5u] != OCG_HINT_SELECTMSG) {
                if (refused_type) *refused_type = type;
                return OCG_AUDIENCE_REFUSED;
            }
            const uint8_t addressed = in[read + 6u];
            if (addressed > 1u) return OCG_AUDIENCE_MALFORMED;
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
            if (frame_len < 2u) return OCG_AUDIENCE_MALFORMED;
            const uint8_t addressed = in[read + player_at];
            if (addressed > 1u) return OCG_AUDIENCE_MALFORMED;
            const uint32_t keep_from = read;
            read += 4u + frame_len;
            if (addressed != (uint8_t)seat) continue; /* not this seat's frame */
            memcpy(out + write, in + keep_from, 4u + frame_len);
            write += 4u + frame_len;
            continue;
        }

        memcpy(out + write, in + read, 4u + frame_len);
        uint8_t *payload = out + write + 4u;

        if (cls == OCG_AUD_DRAW) {
            if (frame_len < 5u) return OCG_AUDIENCE_MALFORMED;
            const uint8_t owner = payload[1];
            const uint32_t count = rd_u32(payload + 2);
            if ((uint64_t)6u + (uint64_t)count * 8u != frame_len) return OCG_AUDIENCE_MALFORMED;
            if (owner != (uint8_t)seat) {
                for (uint32_t i = 0; i < count; ++i) wr_u32(payload + 6u + i * 8u, 0u);
            }
        } else if (cls == OCG_AUD_LOCATION) {
            /* POS_FACEUP_ATTACK 0x1, POS_FACEDOWN_ATTACK 0x2,
             * POS_FACEUP_DEFENSE 0x4, POS_FACEDOWN_DEFENSE 0x8. */
            if (type == 53u) {
                /* u32 code, u8 controler, u8 location, u8 sequence,
                 * u8 previous_position, u8 current_position */
                if (frame_len != 10u) return OCG_AUDIENCE_MALFORMED;
                /* payload points at the type byte: code at +1, controler at +5,
                 * location +6, sequence +7, previous +8, current +9. */
                const uint8_t controler = payload[5];
                if (controler > 1u) return OCG_AUDIENCE_MALFORMED;
                const uint8_t prev = payload[8], cur = payload[9];
                if (controler != (uint8_t)seat && (prev & 0x0Au) && (cur & 0x0Au))
                    wr_u32(payload + 1, 0u);
            } else if (type == 54u) {
                /* u32 code, then loc_info(10) */
                if (frame_len != 15u) return OCG_AUDIENCE_MALFORMED;
                /* code at +1, then loc_info: controler +5, location +6. */
                const uint8_t controler = payload[5];
                if (controler > 1u) return OCG_AUDIENCE_MALFORMED;
                if (controler != (uint8_t)seat) wr_u32(payload + 1, 0u);
            } else { /* 160 MSG_CARD_HINT: loc_info(10), u8 type, u64 value */
                if (frame_len != 20u) return OCG_AUDIENCE_MALFORMED;
                /* loc_info starts at +1: controler +1, location +2. */
                const uint8_t controler = payload[1];
                if (controler > 1u) return OCG_AUDIENCE_MALFORMED;
                if (controler != (uint8_t)seat) {
                    read += 4u + frame_len;
                    continue; /* fail closed: no opponent CARD_HINT crosses the seat boundary */
                }
            }
        } else if (cls == OCG_AUD_MOVE) {
            if (frame_len != 29u) return OCG_AUDIENCE_MALFORMED;
            if (!move_is_public(payload + 1, frame_len - 1u)) {
                /* A non-public move hides the identity from anyone who does not
                 * own the card. The seat that controls it does own it, so his own
                 * set card and his own card returning to his hand keep their code
                 * and the board can draw them; the other seat still gets a zero.
                 * payload[5] and payload[15] are the two controllers: payload
                 * points at the type byte, and the body starts one byte later. */
                const uint8_t from_controller = payload[5];
                const uint8_t to_controller = payload[15];
                if (from_controller > 1u || to_controller > 1u) return OCG_AUDIENCE_MALFORMED;
                /* Only a move that starts and ends under this seat is his to
                 * read. A card crossing between seats stays zeroed for both,
                 * which is the same over-redaction as before for a transfer and
                 * never reveals one seat's card to the other. */
                if (from_controller != (uint8_t)seat || to_controller != (uint8_t)seat) {
                    wr_u32(payload + 1, 0u);
                }
            }
        }

        write += 4u + frame_len;
        read += 4u + frame_len;
    }
    if (out_len) *out_len = write;
    return OCG_AUDIENCE_OK;
}
