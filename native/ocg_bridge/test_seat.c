/* Tests for host-bound seat authority (#83, slice 3). Needs no engine and no
 * card data: this is the token and prompt-binding layer on its own. */
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include "ocg_seat.h"

static uint32_t install_test_prompt(ocg_seat_host *host, int seat,
                                      uint8_t type, const uint8_t *body,
                                      uint32_t body_len) {
    uint8_t *frame = host->prompt_copy[seat];
    uint8_t *raw = host->prompt_raw_copy[seat];
    const uint32_t frame_len = body_len + 1u;
    memset(frame, 0, sizeof host->prompt_copy[seat]);
    memset(raw, 0, sizeof host->prompt_raw_copy[seat]);
    memcpy(frame, &frame_len, sizeof frame_len);
    memcpy(raw, &frame_len, sizeof frame_len);
    frame[4] = type;
    raw[4] = type;
    if (body_len) {
        memcpy(frame + 5, body, body_len);
        memcpy(raw + 5, body, body_len);
    }
    host->prompt_copy_len[seat] = frame_len + 4u;
    host->prompt_raw_copy_len[seat] = frame_len + 4u;
    return ocg_seat_arm_prompt(host, seat);
}

static void test_tokens(void) {
    ocg_seat_host host;
    assert(ocg_seat_open(&host, 0) == OCG_SEAT_BAD_ARGUMENT);
    assert(ocg_seat_open(&host, 0xC0FFEEull) == OCG_SEAT_OK);
    assert(host.token[0] != 0 && host.token[1] != 0);
    assert(host.token[0] != host.token[1]);

    int seat = -1;
    assert(ocg_seat_resolve(&host, host.token[0], &seat) == OCG_SEAT_OK && seat == 0);
    assert(ocg_seat_resolve(&host, host.token[1], &seat) == OCG_SEAT_OK && seat == 1);
    assert(ocg_seat_resolve(&host, 0, &seat) == OCG_SEAT_BAD_TOKEN && seat == -1);
    assert(ocg_seat_resolve(&host, host.token[0] ^ 1ull, &seat) == OCG_SEAT_BAD_TOKEN);
    assert(ocg_seat_resolve(&host, 0xDEADBEEFull, &seat) == OCG_SEAT_BAD_TOKEN);

    /* Same entropy, same tokens: derivation is deterministic, and two duels
     * with different entropy share nothing. */
    ocg_seat_host again, other;
    assert(ocg_seat_open(&again, 0xC0FFEEull) == OCG_SEAT_OK);
    assert(again.token[0] == host.token[0] && again.token[1] == host.token[1]);
    assert(ocg_seat_open(&other, 0xC0FFEFull) == OCG_SEAT_OK);
    assert(other.token[0] != host.token[0] && other.token[1] != host.token[1]);

    /* A token from one host is not a token for another. */
    assert(ocg_seat_resolve(&other, host.token[0], &seat) == OCG_SEAT_BAD_TOKEN);
}

static void test_prompt_binding(void) {
    ocg_seat_host host;
    assert(ocg_seat_open(&host, 42) == OCG_SEAT_OK);
    int err = -1;
    assert(ocg_seat_pending(&host, host.token[0], &err) == 0 && err == OCG_SEAT_NO_PROMPT);

    const uint32_t first = ocg_seat_arm_prompt(&host, 0);
    assert(first != 0);
    assert(ocg_seat_pending(&host, host.token[0], &err) == first && err == OCG_SEAT_OK);
    /* The other seat has nothing waiting, even with a valid token. */
    assert(ocg_seat_pending(&host, host.token[1], &err) == 0 && err == OCG_SEAT_NO_PROMPT);

    /* The right seat with the right id answers once. */
    assert(ocg_seat_consume_answer(&host, host.token[0], first) == OCG_SEAT_OK);
    /* A second answer for the same prompt is refused, and says so. */
    assert(ocg_seat_consume_answer(&host, host.token[0], first) == OCG_SEAT_ALREADY_ANSWERED);
    assert(ocg_seat_refusals(&host, OCG_SEAT_ALREADY_ANSWERED) == 1);

    /* A guessed id is refused. */
    const uint32_t second = ocg_seat_arm_prompt(&host, 0);
    assert(second == first + 1);
    assert(ocg_seat_consume_answer(&host, host.token[0], 999) == OCG_SEAT_STALE_PROMPT);
    assert(ocg_seat_consume_answer(&host, host.token[0], first) == OCG_SEAT_STALE_PROMPT);
    assert(ocg_seat_refusals(&host, OCG_SEAT_STALE_PROMPT) == 2);
    /* The prompt is still open after the refusals, so the seat can still play. */
    assert(ocg_seat_pending(&host, host.token[0], &err) == second && err == OCG_SEAT_OK);
    assert(ocg_seat_consume_answer(&host, host.token[0], second) == OCG_SEAT_OK);

    /* A forged token cannot answer anything, and the refusal is counted. */
    assert(ocg_seat_consume_answer(&host, 0xABCDEFull, second) == OCG_SEAT_BAD_TOKEN);
    assert(ocg_seat_refusals(&host, OCG_SEAT_BAD_TOKEN) == 1);

    /* Seat 1's token cannot answer seat 0's prompt. */
    const uint32_t third = ocg_seat_arm_prompt(&host, 0);
    assert(ocg_seat_consume_answer(&host, host.token[1], third) == OCG_SEAT_NO_PROMPT);
    assert(ocg_seat_consume_answer(&host, host.token[0], third) == OCG_SEAT_OK);
}

static void test_prompt_ids_are_per_seat(void) {
    ocg_seat_host host;
    assert(ocg_seat_open(&host, 7) == OCG_SEAT_OK);
    const uint32_t s0 = ocg_seat_arm_prompt(&host, 0);
    const uint32_t s1 = ocg_seat_arm_prompt(&host, 1);
    assert(s0 == 1 && s1 == 1); /* each seat counts its own prompts */
    assert(ocg_seat_consume_answer(&host, host.token[1], s1) == OCG_SEAT_OK);
    /* Seat 0's prompt survived seat 1 answering. */
    int err = -1;
    assert(ocg_seat_pending(&host, host.token[0], &err) == s0 && err == OCG_SEAT_OK);
    assert(ocg_seat_consume_answer(&host, host.token[0], s0) == OCG_SEAT_OK);
}

/* A malformed answer must be refused, and refusing it must not spend the
 * prompt: the core reads a short buffer as zero, so a one-byte answer to a
 * four-byte question used to become choice 0 in silence. */
static void test_answer_shape_is_checked_before_consuming(void) {
    ocg_seat_host host;
    assert(ocg_seat_open(&host, 11) == OCG_SEAT_OK);
    uint8_t yesno_body[9] = {0};
    uint32_t pid = install_test_prompt(&host, 0, 13, yesno_body, sizeof yesno_body);

    const uint8_t one_byte = 0;
    const uint8_t four_bytes[4] = {0, 0, 0, 0};
    assert(ocg_seat_check_answer_shape(&host, 0, pid, &one_byte, 1) == OCG_SEAT_BAD_ARGUMENT);
    assert(ocg_seat_waiting(&host, 0) == 1);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, four_bytes, sizeof four_bytes) == OCG_SEAT_OK);

    /* A prompt type with no proved response reader is refused. */
    host.prompt_copy[0][4] = 17;
    host.prompt_raw_copy[0][4] = 17;
    assert(ocg_seat_check_answer_shape(&host, 0, pid, four_bytes, sizeof four_bytes) == OCG_SEAT_BAD_ARGUMENT);
    assert(ocg_seat_waiting(&host, 0) == 1);

    /* SELECT_PLACE: one location triple is three bytes. */
    uint8_t place_body[6] = {0, 1, 0, 0, 0, 0};
    pid = install_test_prompt(&host, 0, 18, place_body, sizeof place_body);
    const uint8_t one_place[3] = {0, 4, 0};
    assert(ocg_seat_check_answer_shape(&host, 0, pid, four_bytes, sizeof four_bytes) == OCG_SEAT_BAD_ARGUMENT);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, &one_byte, 1) == OCG_SEAT_BAD_ARGUMENT);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, one_place, sizeof one_place) == OCG_SEAT_OK);

    /* Rock-paper-scissors (132): the core retries anything outside 1..3
     * (playerop.cpp:1114-1121), so the shape check refuses it here rather than
     * letting the seat spend a retry in silence. */
    uint8_t rps_body[1] = {0};
    pid = install_test_prompt(&host, 0, 132, rps_body, sizeof rps_body);
    const int32_t rps_ok[1] = {2};
    const int32_t rps_low[1] = {0};
    const int32_t rps_high[1] = {4};
    assert(ocg_seat_check_answer_shape(&host, 0, pid, rps_low, 4) == OCG_SEAT_BAD_ARGUMENT);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, rps_high, 4) == OCG_SEAT_BAD_ARGUMENT);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, &one_byte, 1) == OCG_SEAT_BAD_ARGUMENT);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, rps_ok, 4) == OCG_SEAT_OK);

    ocg_seat_host empty;
    assert(ocg_seat_open(&empty, 12) == OCG_SEAT_OK);
    assert(ocg_seat_check_answer_shape(&empty, 0, 1, &one_byte, 1) == OCG_SEAT_NO_PROMPT);
    assert(ocg_seat_consume_answer(&host, host.token[0], pid) == OCG_SEAT_OK);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, one_place, sizeof one_place) == OCG_SEAT_ALREADY_ANSWERED);
}

static void test_response_layouts_match_pinned_core_readers(void) {
    ocg_seat_host host;
    assert(ocg_seat_open(&host, 0x515EA7u) == OCG_SEAT_OK);
    const uint8_t one_byte[1] = {0};

    /* SELECT_OPTION (14) is an int32 index, not a one-byte response. */
    uint8_t body[128] = {0};
    body[0] = 0; body[1] = 1;
    const uint64_t option_desc = 123u;
    memcpy(body + 2, &option_desc, 8);
    uint32_t pid = install_test_prompt(&host, 0, 14, body, 10u);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, one_byte, 1u) == OCG_SEAT_BAD_ARGUMENT);
    const int32_t option_zero = 0, option_one = 1;
    assert(ocg_seat_check_answer_shape(&host, 0, pid, &option_zero, 4u) == OCG_SEAT_OK);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, &option_one, 4u) == OCG_SEAT_BAD_ARGUMENT);

    /* ANNOUNCE_ATTRIB (141) uses exactly one uint32 mask. */
    memset(body, 0, sizeof body);
    body[0] = 0; body[1] = 2;
    const uint32_t available_attributes = 0x03u;
    memcpy(body + 2, &available_attributes, 4);
    pid = install_test_prompt(&host, 0, 141, body, 6u);
    const uint32_t attributes = 0x03u, not_enough_attributes = 0x01u;
    assert(ocg_seat_check_answer_shape(&host, 0, pid, &attributes, 4u) == OCG_SEAT_OK);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, one_byte, 1u) == OCG_SEAT_BAD_ARGUMENT);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, &not_enough_attributes, 4u) == OCG_SEAT_BAD_ARGUMENT);

    /* SELECT_COUNTER (22) is one signed int16 per candidate. */
    memset(body, 0, sizeof body);
    const uint16_t required = 3u; const uint32_t counter_candidates = 2u;
    memcpy(body + 3, &required, 2); memcpy(body + 5, &counter_candidates, 4);
    body[16] = 2u; body[25] = 1u;
    pid = install_test_prompt(&host, 0, 22, body, 27u);
    const int16_t counter_answer[2] = {2, 1};
    const int16_t bad_counter_total[2] = {2, 0};
    assert(ocg_seat_check_answer_shape(&host, 0, pid, counter_answer, 4u) == OCG_SEAT_OK);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, counter_answer, 16u) == OCG_SEAT_BAD_ARGUMENT);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, bad_counter_total, 4u) == OCG_SEAT_BAD_ARGUMENT);

    /* SELECT_CARD (15): 32-, 16-, 8-bit index lists and selection bitmap. */
    memset(body, 0, sizeof body);
    const uint32_t min_cards = 1u, max_cards = 3u, card_candidates = 3u;
    memcpy(body + 2, &min_cards, 4); memcpy(body + 6, &max_cards, 4);
    memcpy(body + 10, &card_candidates, 4);
    pid = install_test_prompt(&host, 0, 15, body, 56u);
    uint8_t response32[16] = {0};
    const int32_t mode32 = 0; const uint32_t two_cards = 2u, indexes32[2] = {0, 1};
    memcpy(response32, &mode32, 4); memcpy(response32 + 4, &two_cards, 4);
    memcpy(response32 + 8, indexes32, 8);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, response32, sizeof response32) == OCG_SEAT_OK);
    uint8_t response16[12] = {0};
    const int32_t mode16 = 1; const uint16_t indexes16[2] = {0, 2};
    memcpy(response16, &mode16, 4); memcpy(response16 + 4, &two_cards, 4);
    memcpy(response16 + 8, indexes16, 4);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, response16, sizeof response16) == OCG_SEAT_OK);
    uint8_t response8[10] = {0};
    const int32_t mode8 = 2; const uint8_t indexes8[2] = {1, 2};
    memcpy(response8, &mode8, 4); memcpy(response8 + 4, &two_cards, 4);
    memcpy(response8 + 8, indexes8, 2);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, response8, sizeof response8) == OCG_SEAT_OK);
    uint8_t response_bits[5] = {0};
    const int32_t mode_bits = 3;
    memcpy(response_bits, &mode_bits, 4); response_bits[4] = 0x05u;
    assert(ocg_seat_check_answer_shape(&host, 0, pid, response_bits, sizeof response_bits) == OCG_SEAT_OK);
    /* Core selection loops only across the three candidates; unused high bits
     * in the final byte are ignored by ProgressiveBuffer::bitGet. */
    response_bits[4] = 0x85u;
    assert(ocg_seat_check_answer_shape(&host, 0, pid, response_bits, sizeof response_bits) == OCG_SEAT_OK);
    const int32_t cancel = -1;
    assert(ocg_seat_check_answer_shape(&host, 0, pid, &cancel, 4u) == OCG_SEAT_BAD_ARGUMENT);
    const uint32_t duplicate_indexes[2] = {1, 1};
    memcpy(response32 + 8, duplicate_indexes, 8);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, response32, sizeof response32) == OCG_SEAT_BAD_ARGUMENT);
    body[1] = 1;
    pid = install_test_prompt(&host, 0, 15, body, 56u);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, &cancel, 4u) == OCG_SEAT_OK);

    /* SELECT_TRIBUTE (20): count is bounded by max; release total meets min. */
    memset(body, 0, sizeof body);
    const uint32_t min_release = 2u, max_tributes = 2u, tribute_candidates = 2u;
    memcpy(body + 2, &min_release, 4); memcpy(body + 6, &max_tributes, 4);
    memcpy(body + 10, &tribute_candidates, 4);
    body[24] = 1u; body[35] = 2u;
    pid = install_test_prompt(&host, 0, 20, body, 36u);
    uint8_t tribute_answer[12] = {0};
    memcpy(tribute_answer, &mode32, 4);
    const uint32_t one_tribute = 1u, tribute_index = 1u;
    memcpy(tribute_answer + 4, &one_tribute, 4); memcpy(tribute_answer + 8, &tribute_index, 4);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, tribute_answer, sizeof tribute_answer) == OCG_SEAT_OK);
    const uint32_t low_release_index = 0u;
    memcpy(tribute_answer + 8, &low_release_index, 4);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, tribute_answer, sizeof tribute_answer) == OCG_SEAT_BAD_ARGUMENT);

    /* SELECT_SUM (23): optional count follows every 18-byte mandatory entry. */
    memset(body, 0, sizeof body);
    memcpy(body + 6, &min_cards, 4); memcpy(body + 10, &max_cards, 4);
    memcpy(body + 18, &card_candidates, 4);
    pid = install_test_prompt(&host, 0, 23, body, 76u);
    memcpy(response32 + 8, indexes32, 8);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, response32, sizeof response32) == OCG_SEAT_OK);

    /* SELECT_UNSELECT_CARD (26): finishable -1 and {1,index}. */
    memset(body, 0, sizeof body);
    body[1] = 1;
    const uint32_t one_candidate = 1u, one_max = 1u;
    memcpy(body + 7, &one_max, 4); memcpy(body + 11, &one_candidate, 4);
    memcpy(body + 15, &one_candidate, 4);
    body[15 + 14] = 1u;
    body[37] = 1u; /* unselectable entry controller */
    body[38] = 0x04u; /* MZONE */
    pid = install_test_prompt(&host, 0, 26, body, 47u);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, &cancel, 4u) == OCG_SEAT_OK);
    const int32_t select_mode = 1; const uint32_t second_index = 1u, bad_index = 2u;
    uint8_t unselect_answer[8];
    memcpy(unselect_answer, &select_mode, 4); memcpy(unselect_answer + 4, &second_index, 4);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, unselect_answer, 8u) == OCG_SEAT_OK);
    memcpy(unselect_answer + 4, &bad_index, 4);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, unselect_answer, 8u) == OCG_SEAT_BAD_ARGUMENT);

    /* SORT_CARD (25): one-byte -1 skip or a full permutation. */
    memset(body, 0, sizeof body);
    const uint32_t sort_count = 3u; memcpy(body + 1, &sort_count, 4);
    pid = install_test_prompt(&host, 0, 25, body, 44u);
    const uint8_t skip_sort[1] = {0xFFu}, sort_permutation[3] = {1, 0, 2}, duplicate_sort[3] = {1, 1, 2};
    assert(ocg_seat_check_answer_shape(&host, 0, pid, skip_sort, 1u) == OCG_SEAT_OK);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, sort_permutation, 3u) == OCG_SEAT_OK);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, duplicate_sort, 3u) == OCG_SEAT_BAD_ARGUMENT);

    /* Core permutation entries are int8_t; a list with index 128 cannot be
     * represented as a non-negative response index and must be refused. */
    uint8_t large_sort_body[1u + 4u + 129u * 13u];
    memset(large_sort_body, 0, sizeof large_sort_body);
    const uint32_t large_sort_count = 129u;
    memcpy(large_sort_body + 1u, &large_sort_count, 4u);
    pid = install_test_prompt(&host, 0, 25, large_sort_body, sizeof large_sort_body);
    uint8_t large_sort_answer[129];
    for (uint32_t i = 0; i < 129u; ++i)
        large_sort_answer[i] = (uint8_t)i;
    /* This is a complete unique permutation in the byte representation, but
     * candidate 128 becomes signed int8 -128 in the pinned core and is invalid.
     * The validator must reject specifically because the core cannot represent
     * the final candidate index, not because of duplicates or an incomplete list. */
    assert(ocg_seat_check_answer_shape(&host, 0, pid, large_sort_answer,
                                       sizeof large_sort_answer) == OCG_SEAT_BAD_ARGUMENT);

    /* SELECT_PLACE/DISFIELD and SELECT_POSITION enforce exact bytes/fields. */
    memset(body, 0, sizeof body); body[1] = 2;
    pid = install_test_prompt(&host, 0, 18, body, 6u);
    const uint8_t two_places[6] = {0, 4, 0, 0, 8, 0}, duplicate_places[6] = {0, 4, 0, 0, 4, 0};
    assert(ocg_seat_check_answer_shape(&host, 0, pid, two_places, 6u) == OCG_SEAT_OK);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, duplicate_places, 6u) == OCG_SEAT_BAD_ARGUMENT);

    memset(body, 0, sizeof body); body[5] = 0x05u;
    pid = install_test_prompt(&host, 0, 19, body, 6u);
    const int32_t faceup_defense = 0x04, facedown_defense = 0x08;
    assert(ocg_seat_check_answer_shape(&host, 0, pid, &faceup_defense, 4u) == OCG_SEAT_OK);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, &facedown_defense, 4u) == OCG_SEAT_BAD_ARGUMENT);

    /* ANNOUNCE_RACE (140) is a u64 bitmask, not a 32-bit index. */
    memset(body, 0, sizeof body); body[1] = 2;
    const uint64_t races_available = 0x05u; memcpy(body + 2, &races_available, 8);
    pid = install_test_prompt(&host, 0, 140, body, 10u);
    const uint64_t selected_races = 0x05u, invalid_races = 0x01u;
    assert(ocg_seat_check_answer_shape(&host, 0, pid, &selected_races, 8u) == OCG_SEAT_OK);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, &invalid_races, 8u) == OCG_SEAT_BAD_ARGUMENT);
}

int main(void) {
    test_tokens();
    test_prompt_binding();
    test_prompt_ids_are_per_seat();
    test_answer_shape_is_checked_before_consuming();
    test_response_layouts_match_pinned_core_readers();
    printf("SEAT TESTS PASSED\n");
    return 0;
}
