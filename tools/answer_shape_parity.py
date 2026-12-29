"""Compare the answer-shape rules in the C seat host with their GDScript mirror.

The rule "how many bytes does this prompt type accept" exists twice on purpose:
the host enforces it, and the controller predicts it so a wrong answer fails with
a readable reason before it reaches the core. Two implementations can drift, and a
drift is invisible until a prompt stalls a real duel - which is exactly how the
one-byte MSG_SELECT_OPTION answer survived a green test suite.

So the two are compared mechanically instead of by memory. This module reads both
sources and returns every difference; tests/test_answer_shape_parity.py fails on
any of them, and it runs in CI without Godot, so a build that never happened
cannot make it pass.
"""
from __future__ import annotations

import re
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
GD_ANSWER_SHAPE = REPO_ROOT / "scripts" / "ocg_answer_shape.gd"
C_HOST = REPO_ROOT / "native" / "ocg_bridge" / "ocg_host.c"
C_SEAT = REPO_ROOT / "native" / "ocg_bridge" / "ocg_seat.c"


def _block(text: str, start: str, end: str) -> str:
    begin = text.index(start) + len(start)
    return text[begin:text.index(end, begin)]


def gd_prompt_types(text: str) -> set[int]:
    body = _block(text, "const PROMPT_TYPES := [", "]")
    return {int(n) for n in re.findall(r"\d+", body)}


def gd_fixed_lengths(text: str) -> dict[int, int]:
    body = _block(text, "const FIXED_LENGTH := {", "}")
    table: dict[int, int] = {}
    for line in body.splitlines():
        match = re.match(r"\s*(\d+)\s*:\s*(\d+)\s*,", line)
        if match:
            table[int(match.group(1))] = int(match.group(2))
    return table


def gd_special_groups(text: str) -> dict[str, set[int]]:
    """The prompt types whose accepted length is not a single number."""
    groups: dict[str, set[int]] = {}
    for name, needles in {
        "select_card_or_tribute": ("message_type == 15", "message_type == 20"),
        "place_or_disfield": ("message_type == 18", "message_type == 24"),
        "sort": ("message_type == 21", "message_type == 25"),
        "select_sum": ("message_type == 23",),
    }.items():
        found = {int(n.split("==")[1]) for n in needles if n in text}
        if found:
            groups[name] = found
    return groups


def c_prompt_types(text: str) -> set[int]:
    body = _block(text, "static int is_prompt_type(uint8_t type) {", "default:")
    return {int(n) for n in re.findall(r"case\s+(\d+)\s*:", body)}


def c_fixed_lengths(text: str) -> tuple[dict[int, int], set[int]]:
    """Fixed byte counts, and the types whose length is a multiple of one."""
    body = _block(text, "static int answer_shape(", "default:")
    fixed: dict[int, int] = {}
    multiple: set[int] = set()
    pending: list[int] = []
    for line in body.splitlines():
        for number in re.findall(r"case\s+(\d+)\s*:", line):
            pending.append(int(number))
        match = re.search(r"\*bytes\s*=\s*(\d+)", line)
        if match and pending:
            for message_type in pending:
                fixed[message_type] = int(match.group(1))
                if "*multiple = 1" in line:
                    multiple.add(message_type)
            pending = []
    return fixed, multiple


def c_special_groups(text: str) -> dict[str, set[int]]:
    groups: dict[str, set[int]] = {}
    for name, needles in {
        "select_card_or_tribute": ("type == 15u", "type == 20u"),
        "place_or_disfield": ("type == 18u", "type == 24u"),
        "sort": ("type == 21u", "type == 25u"),
        "select_sum": ("type == 23u",),
    }.items():
        found = {int(n.split("==")[1].strip().rstrip("u")) for n in needles if n in text}
        if found:
            groups[name] = found
    return groups


def compare(gd_text: str, host_text: str, seat_text: str) -> list[str]:
    """Every way the two copies of the rule disagree, as readable lines."""
    problems: list[str] = []

    gd_types = gd_prompt_types(gd_text)
    c_types = c_prompt_types(host_text)
    if not gd_types:
        problems.append("could not read PROMPT_TYPES from ocg_answer_shape.gd")
    if not c_types:
        problems.append("could not read is_prompt_type() from ocg_host.c")
    for missing in sorted(c_types - gd_types):
        problems.append(f"prompt type {missing} is a prompt in ocg_host.c but not in PROMPT_TYPES")
    for extra in sorted(gd_types - c_types):
        problems.append(f"prompt type {extra} is in PROMPT_TYPES but not a prompt in ocg_host.c")

    gd_fixed = gd_fixed_lengths(gd_text)
    c_fixed, c_multiple = c_fixed_lengths(seat_text)
    if not gd_fixed:
        problems.append("could not read FIXED_LENGTH from ocg_answer_shape.gd")
    if not c_fixed:
        problems.append("could not read answer_shape() from ocg_seat.c")
    c_fixed_only = {t: n for t, n in c_fixed.items() if t not in c_multiple}
    for message_type in sorted(set(gd_fixed) | set(c_fixed_only)):
        gd_bytes = gd_fixed.get(message_type)
        c_bytes = c_fixed_only.get(message_type)
        if gd_bytes != c_bytes:
            problems.append(
                f"prompt type {message_type}: ocg_answer_shape.gd accepts {gd_bytes} bytes, "
                f"ocg_seat.c accepts {c_bytes}"
            )

    gd_groups = gd_special_groups(gd_text)
    c_groups = c_special_groups(seat_text)
    for name in sorted(set(gd_groups) | set(c_groups)):
        if gd_groups.get(name) != c_groups.get(name):
            problems.append(
                f"{name}: ocg_answer_shape.gd handles {sorted(gd_groups.get(name, set()))}, "
                f"ocg_seat.c handles {sorted(c_groups.get(name, set()))}"
            )

    # Every prompt type has to have a rule on both sides, or one of them refuses a
    # prompt the other accepts and the duel stops on a shape nobody predicted.
    gd_covered = set(gd_fixed) | {t for group in gd_groups.values() for t in group}
    for message_type in sorted(gd_types - gd_covered):
        problems.append(f"prompt type {message_type} is in PROMPT_TYPES with no length rule in ocg_answer_shape.gd")
    c_covered = set(c_fixed) | {t for group in c_groups.values() for t in group}
    for message_type in sorted(c_types - c_covered):
        problems.append(f"prompt type {message_type} is a prompt in ocg_host.c with no rule in ocg_seat.c")
    return problems


def compare_files(
    gd_path: Path = GD_ANSWER_SHAPE, host_path: Path = C_HOST, seat_path: Path = C_SEAT
) -> list[str]:
    return compare(
        gd_path.read_text(encoding="utf-8"),
        host_path.read_text(encoding="utf-8"),
        seat_path.read_text(encoding="utf-8"),
    )


def main() -> int:
    problems = compare_files()
    for problem in problems:
        print(problem)
    if problems:
        print(f"ANSWER SHAPE PARITY FAILED: {len(problems)} difference(s)")
        return 1
    print("ANSWER SHAPE PARITY OK: the C host and the GDScript mirror agree on every prompt type")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
