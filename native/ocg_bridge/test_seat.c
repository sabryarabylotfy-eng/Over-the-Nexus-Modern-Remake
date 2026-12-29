/* Tests for host-bound seat authority (#83, slice 3). Needs no engine and no
 * card data: this is the token and prompt-binding layer on its own. */
#include <assert.h>
#include <stdio.h>
#include <string.h>
#include "ocg_seat.h"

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
    const uint32_t pid = ocg_seat_arm_prompt(&host, 0);
    assert(pid != 0);
    /* The frame the seat was handed: SELECT_IDLECMD (11), 4-byte length prefix. */
    host.prompt_copy_len[0] = 6;
    memset(host.prompt_copy[0], 0, sizeof host.prompt_copy[0]);
    host.prompt_copy[0][3] = 2;
    host.prompt_copy[0][4] = 11;
    host.prompt_copy[0][5] = 0;

    const uint8_t one_byte = 0;
    const uint8_t four_bytes[4] = {0, 0, 0, 0};

    assert(ocg_seat_check_answer_shape(&host, 0, pid, &one_byte, 1) == OCG_SEAT_BAD_ARGUMENT);
    /* Nothing moved: the prompt is still open and still answerable. */
    assert(ocg_seat_waiting(&host, 0) == 1);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, &four_bytes, 4) == OCG_SEAT_OK);

    /* A prompt type we have no writer proof for is refused, not guessed. */
    host.prompt_copy[0][4] = 17;
    assert(ocg_seat_check_answer_shape(&host, 0, pid, &four_bytes, 4) == OCG_SEAT_BAD_ARGUMENT);
    assert(ocg_seat_waiting(&host, 0) == 1);

    /* A SELECT_PLACE prompt carries a count at frame offset 6 and expects
     * exactly count * 3 response bytes (player, location, sequence). */
    host.prompt_copy_len[0] = 11;
    host.prompt_copy[0][4] = 18;
    host.prompt_copy[0][6] = 1;
    const uint8_t one_place[3] = {0, 4, 0};
    assert(ocg_seat_check_answer_shape(&host, 0, pid, &four_bytes, 4) == OCG_SEAT_BAD_ARGUMENT);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, &one_byte, 1) == OCG_SEAT_BAD_ARGUMENT);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, one_place, sizeof one_place) == OCG_SEAT_OK);
    host.prompt_copy[0][6] = 2;
    assert(ocg_seat_check_answer_shape(&host, 0, pid, one_place, sizeof one_place) == OCG_SEAT_BAD_ARGUMENT);
    const uint8_t two_places[6] = {0, 4, 0, 0, 4, 1};
    assert(ocg_seat_check_answer_shape(&host, 0, pid, two_places, sizeof two_places) == OCG_SEAT_OK);

    /* SELECT_SUM/SELECT_TRIBUTE response lengths are count-dependent. */
    host.prompt_copy[0][4] = 20;
    host.prompt_copy_len[0] = 19;
    memset(host.prompt_copy[0] + 7, 0, 12);
    const uint32_t one = 1;
    const uint32_t zero = 0, three = 3;
    memcpy(host.prompt_copy[0] + 7, &one, 4);   /* minimum */
    memcpy(host.prompt_copy[0] + 11, &one, 4);  /* maximum */
    memcpy(host.prompt_copy[0] + 15, &one, 4);  /* candidate count */
    const uint8_t select_one[12] = {0};
    assert(ocg_seat_check_answer_shape(&host, 0, pid, select_one, 12) == OCG_SEAT_OK);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, select_one, 8) == OCG_SEAT_BAD_ARGUMENT);

    /* The count is the client's choice inside the engine's range, so a min 0 /
     * max 3 selection accepts declining (8 bytes) and any count up to three. */
    host.prompt_copy[0][4] = 15;
    host.prompt_copy_len[0] = 19;
    memcpy(host.prompt_copy[0] + 7, &zero, 4);   /* minimum */
    memcpy(host.prompt_copy[0] + 11, &three, 4); /* maximum */
    memcpy(host.prompt_copy[0] + 15, &three, 4); /* candidate count */
    {
        uint8_t decline[8] = {0};
        uint8_t two_cards[16] = {0};
        uint8_t three_cards[20] = {0};
        assert(ocg_seat_check_answer_shape(&host, 0, pid, decline, sizeof decline) == OCG_SEAT_OK);
        assert(ocg_seat_check_answer_shape(&host, 0, pid, two_cards, sizeof two_cards) == OCG_SEAT_OK);
        assert(ocg_seat_check_answer_shape(&host, 0, pid, three_cards, sizeof three_cards) == OCG_SEAT_OK);
        assert(ocg_seat_check_answer_shape(&host, 0, pid, decline, 9) == OCG_SEAT_BAD_ARGUMENT);
        assert(ocg_seat_check_answer_shape(&host, 0, pid, three_cards, 24) == OCG_SEAT_BAD_ARGUMENT);
    }
    /* A range the prompt cannot satisfy is refused rather than guessed. */
    memcpy(host.prompt_copy[0] + 7, &three, 4);
    memcpy(host.prompt_copy[0] + 11, &zero, 4);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, select_one, 12) == OCG_SEAT_BAD_ARGUMENT);

    /* SORT_CHAIN/SORT_CARD use one byte per candidate, not 32-bit words. */
    host.prompt_copy[0][4] = 21;
    host.prompt_copy_len[0] = 10;
    memcpy(host.prompt_copy[0] + 6, &one, 4);
    const uint8_t sort_one[1] = {0};
    assert(ocg_seat_check_answer_shape(&host, 0, pid, sort_one, 1) == OCG_SEAT_OK);

    /* SELECT_SUM has a mandatory-card prefix before its selectable count. */
    host.prompt_copy[0][4] = 23;
    host.prompt_copy_len[0] = 27;
    memset(host.prompt_copy[0] + 19, 0, 8);
    uint32_t two = 2;
    memcpy(host.prompt_copy[0] + 23, &two, 4);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, select_one, 12) == OCG_SEAT_OK);

    /* One mandatory SELECT_SUM entry is 18 bytes (code + loc_info + sum_param).
     * The optional count follows that full entry, not a 14-byte card record. */
    host.prompt_copy[0][4] = 23;
    host.prompt_copy_len[0] = 82; /* full frame: one mandatory and two optional 18-byte entries */
    memset(host.prompt_copy[0] + 19, 0, 63);
    uint32_t mandatory_one = 1, optional_two = 2;
    memcpy(host.prompt_copy[0] + 19, &mandatory_one, 4);
    memcpy(host.prompt_copy[0] + 41, &optional_two, 4);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, select_one, 12) == OCG_SEAT_OK);
    /* A truncated mandatory record must not be read as an optional count. */
    host.prompt_copy_len[0] = 44;
    assert(ocg_seat_check_answer_shape(&host, 0, pid, select_one, 12) == OCG_SEAT_BAD_ARGUMENT);

    /* With no prompt, return NO_PROMPT; after consuming it, a replay is
     * classified as ALREADY_ANSWERED rather than STALE_PROMPT. */
    ocg_seat_host empty;
    assert(ocg_seat_open(&empty, 12) == OCG_SEAT_OK);
    assert(ocg_seat_check_answer_shape(&empty, 0, 1, &one_byte, 1) == OCG_SEAT_NO_PROMPT);
    assert(ocg_seat_consume_answer(&host, host.token[0], pid) == OCG_SEAT_OK);
    assert(ocg_seat_check_answer_shape(&host, 0, pid, one_place, sizeof one_place) == OCG_SEAT_ALREADY_ANSWERED);
}

int main(void) {
    test_tokens();
    test_prompt_binding();
    test_prompt_ids_are_per_seat();
    test_answer_shape_is_checked_before_consuming();
    printf("SEAT TESTS PASSED\n");
    return 0;
}
