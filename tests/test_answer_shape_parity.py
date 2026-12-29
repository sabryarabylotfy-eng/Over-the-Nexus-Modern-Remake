"""The C host and the GDScript mirror must agree about every answer shape.

The checks that matter here are the mutations: a comparison that reads nothing
from either side would pass forever, so each of these breaks one side on purpose
and requires the difference to be reported.
"""
import unittest

from tools import answer_shape_parity as parity


def _texts():
    return (
        parity.GD_ANSWER_SHAPE.read_text(encoding="utf-8"),
        parity.C_HOST.read_text(encoding="utf-8"),
        parity.C_SEAT.read_text(encoding="utf-8"),
    )


class AnswerShapeParityTests(unittest.TestCase):
    def test_the_two_tables_agree(self):
        self.assertEqual(parity.compare_files(), [])

    def test_both_sides_are_actually_read(self):
        gd_text, host_text, seat_text = _texts()
        self.assertEqual(len(parity.gd_prompt_types(gd_text)), 20)
        self.assertEqual(len(parity.c_prompt_types(host_text)), 20)
        self.assertIn(14, parity.gd_fixed_lengths(gd_text))
        fixed, _ = parity.c_fixed_lengths(seat_text)
        self.assertEqual(fixed[10], 4)
        self.assertIn("select_card_or_tribute", parity.c_special_groups(seat_text))

    def test_a_changed_gdscript_length_is_caught(self):
        gd_text, host_text, seat_text = _texts()
        mutated = gd_text.replace("\t14: 4,", "\t14: 1,")
        self.assertNotEqual(mutated, gd_text)
        problems = parity.compare(mutated, host_text, seat_text)
        self.assertTrue(any("prompt type 14" in problem for problem in problems), problems)

    def test_a_changed_c_length_is_caught(self):
        gd_text, host_text, seat_text = _texts()
        mutated = seat_text.replace("*bytes = 16;", "*bytes = 12;")
        self.assertNotEqual(mutated, seat_text)
        problems = parity.compare(gd_text, host_text, mutated)
        self.assertTrue(any("prompt type 22" in problem for problem in problems), problems)

    def test_a_missing_prompt_type_is_caught(self):
        gd_text, host_text, seat_text = _texts()
        mutated = gd_text.replace("\t140, 141, 142, 143,", "\t140, 141, 142,")
        self.assertNotEqual(mutated, gd_text)
        problems = parity.compare(mutated, host_text, seat_text)
        self.assertTrue(any("143" in problem for problem in problems), problems)

    def test_a_changed_special_group_is_caught(self):
        gd_text, host_text, seat_text = _texts()
        mutated = seat_text.replace("if (type == 15u || type == 20u) {", "if (type == 15u || type == 26u) {")
        self.assertNotEqual(mutated, seat_text)
        problems = parity.compare(gd_text, host_text, mutated)
        self.assertTrue(any("select_card_or_tribute" in problem for problem in problems), problems)

    def test_an_addressed_type_missing_from_both_tables_is_caught(self):
        # This is how the next prompt type arrives: someone classifies it as
        # addressed in ocg_audience.c and forgets the host and the controller.
        gd_text, host_text, seat_text = _texts()
        audience_text = parity.C_AUDIENCE.read_text(encoding="utf-8")
        mutated = audience_text.replace(
            "    case 143: /* MSG_ANNOUNCE_NUMBER */",
            "    case 144: /* a new prompt nobody wired up */\n    case 143: /* MSG_ANNOUNCE_NUMBER */",
        )
        self.assertNotEqual(mutated, audience_text)
        problems = parity.compare(gd_text, host_text, seat_text, mutated)
        self.assertTrue(any("144" in problem for problem in problems), problems)
        self.assertEqual(len([p for p in problems if "144" in p]), 2, problems)

    def test_a_stale_exception_is_caught(self):
        gd_text, host_text, seat_text = _texts()
        audience_text = parity.C_AUDIENCE.read_text(encoding="utf-8")
        mutated_gd = gd_text.replace("const PROMPT_TYPES := [\n", "const PROMPT_TYPES := [\n\t31,\n")
        self.assertNotEqual(mutated_gd, gd_text)
        problems = parity.compare(mutated_gd, host_text, seat_text, audience_text)
        self.assertTrue(any("ADDRESSED_WITHOUT_ANSWER" in problem for problem in problems), problems)

    def test_an_empty_parse_is_caught(self):
        # A reformat that breaks a parser must fail, not compare nothing to nothing.
        gd_text, host_text, seat_text = _texts()
        problems = parity.compare("", host_text, seat_text)
        self.assertTrue(any("could not read" in problem for problem in problems), problems)

    def test_a_prompt_type_with_no_rule_is_caught(self):
        gd_text, host_text, seat_text = _texts()
        mutated = gd_text.replace("\t143: 4,  # MSG_ANNOUNCE_NUMBER\n", "")
        self.assertNotEqual(mutated, gd_text)
        problems = parity.compare(mutated, host_text, seat_text)
        self.assertTrue(any("143" in problem for problem in problems), problems)


if __name__ == "__main__":
    unittest.main()
