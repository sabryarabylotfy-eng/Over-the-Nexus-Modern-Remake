/* ocg_audience - per-seat audience rules for the core's shared message stream
 * (#83, slice 3).
 *
 * The pinned core (edo9300/ygopro-core @ e09e644d) writes ONE message stream for
 * both seats. Several of its writers put a card identity into that stream even
 * when the card is private to one seat, so anything that shows the stream to a
 * player or an AI must first reduce it to what that seat is allowed to know.
 *
 * Two surfaces exist on purpose:
 *
 *   ocg_duel_filter_batch  - lenient. Redacts draw and move identities, copies
 *                            every other type unchanged and counts what it did
 *                            not classify. Used by the real-duel test to
 *                            measure the stream, never by the game.
 *
 *   ocg_duel_view_batch    - strict, for the game. Every message type is
 *                            classified; a type that is not classified yet is
 *                            refused, and a refused batch writes nothing.
 *
 * Classification is per message TYPE and is grounded in the core's own writers;
 * see docs/duel/AUDIENCE_MATRIX.md for the writer locations and the reasoning.
 */
#ifndef OCG_AUDIENCE_H
#define OCG_AUDIENCE_H

#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Classification of one message type. */
#define OCG_AUD_PUBLIC 0  /* same payload for both seats; no card identity */
#define OCG_AUD_DRAW   1  /* MSG_DRAW: drawn codes belong to the drawing seat */
#define OCG_AUD_MOVE   2  /* MSG_MOVE: code only when public at either end */
#define OCG_AUD_ADDRESSED 3 /* addressed prompts only; ambiguous hint/confirm messages are refused */
#define OCG_AUD_LOCATION 4 /* MSG_SET / MSG_POS_CHANGE redact hidden codes; opponent CARD_HINT
                             messages are dropped entirely */
#define OCG_AUD_HINT  5  /* MSG_HINT: HINT_EVENT, HINT_SELECTMSG and the three announce
                             answers (HINT_RACE, HINT_ATTRIB, HINT_NUMBER) are addressed;
                             HINT_CODE and every other subtype refuse */
#define OCG_AUD_HAND_SHUFFLE 7 /* MSG_SHUFFLE_HAND: codes belong to the hand owner */
#define OCG_AUD_SWAP 8 /* MSG_SWAP: each hidden card identity is owner-only */
#define OCG_AUD_REFUSE 6  /* not classified yet, or known to carry private
                             identities this slice does not redact: fail closed */

/* Result codes shared with ocg_bridge.h. */
#define OCG_AUDIENCE_OK 0
#define OCG_AUDIENCE_MALFORMED 1
#define OCG_AUDIENCE_BUFFER_TOO_SMALL 2
#define OCG_AUDIENCE_REFUSED 3

/* Classify one message type. Unknown types are OCG_AUD_REFUSE. */
int ocg_audience_classify(uint8_t type);

/* Strict per-seat view. Same framing and redaction rules as
 * ocg_duel_filter_batch, but every frame must classify:
 *   - OCG_AUD_PUBLIC  copied only after exact writer-derived frame validation
 *   - OCG_AUD_SWAP each swapped card code is visible to its original controller or both seats if face-up\n *   - OCG_AUD_HAND_SHUFFLE hand codes kept for their owner and zeroed for the opponent
 *   - OCG_AUD_DRAW    codes kept for the drawing seat, zeroed for the other
 *   - OCG_AUD_MOVE    code kept when the card is face-up at either end or lands
 *                     in the graveyard, zeroed otherwise
 *   - OCG_AUD_ADDRESSED delivered only to the seat named by a supported
 *                     prompt's player byte; the other seat's view omits it.
 *   - OCG_AUD_LOCATION MSG_SET / MSG_POS_CHANGE codes are redacted for the
 *                     other seat; opponent-controlled MSG_CARD_HINT frames are
 *                     dropped for every location.
 *   - OCG_AUD_HINT   HINT_EVENT, HINT_SELECTMSG and the three announce answers
 *                     (HINT_RACE 6, HINT_ATTRIB 7, HINT_NUMBER 9) are routed to
 *                     the seat they name and to no other. Each announce answer
 *                     carries only the value that seat chose from its own prompt
 *                     - a race mask, an attribute mask, or select_options[index]
 *                     (playerop.cpp AnnounceRace, AnnounceAttribute,
 *                     AnnounceNumber step 1). HINT_CODE (8) carries a card code
 *                     and stays refused, as does every other subtype until
 *                     writer-level proof. HINT_SELECTMSG is never public: the
 *                     core writes card codes into its value.
 *   - OCG_AUD_REFUSE  the whole batch is refused: nothing is written, *out_len
 *                     stays 0, and *refused_type names the first type that
 *                     stopped it.
 * Malformed framing and a seat outside 0..1 are refused the same way. */
int ocg_duel_view_batch(const uint8_t *in, uint32_t in_len, int seat,
                        uint8_t *out, uint32_t out_capacity, uint32_t *out_len,
                        uint8_t *refused_type);

#ifdef __cplusplus
}
#endif

#endif
