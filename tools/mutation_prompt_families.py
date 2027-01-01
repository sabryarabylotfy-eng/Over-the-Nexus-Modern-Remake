#!/usr/bin/env python3
"""Delete one guard at a time and record which test goes red.

Each entry: label, file, [(old, new), ...], test script. The file is restored
after every run, so the tree is unchanged when the script ends.
"""
import os, subprocess, sys, pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
GODOT = os.environ.get("GODOT", "godot")
CTRL = "scripts/duel_controller.gd"
OPP = "scripts/duel_opponent.gd"
UI = "scripts/duel_controller_ui.gd"
FAM = "tests/duel_controller_prompt_families_smoke.gd"
UIS = "tests/duel_controller_ui_smoke.gd"

MUTATIONS = [
    ("sort: encoder sends the order list instead of each candidate's position", CTRL,
     [("\t\tvar position := _sort_order.find(candidate_index)", "\t\tvar position := _sort_order[candidate_index]")], FAM),
    ("sort: both completeness guards (offer + submit)", CTRL,
     [("\tif not entries.is_empty() and _sort_order.size() == entries.size():", "\tif not entries.is_empty():"),
      ("\tif entries.is_empty() or _sort_order.size() != entries.size():", "\tif entries.is_empty():")], FAM),
    ("counter: both capacity guards (the offered-option filter and the placement check)", CTRL,
     [("\t\tif placed >= capacity:\n\t\t\tcontinue\n", ""),
      ("\tif _counter_allocation[candidate_index] >= capacity:\n\t\treturn _choice_failure(\"That card already holds all the counters it can take.\")\n", "")], FAM),
    ("counter: offer guard on the submit option", CTRL,
     [("\tif _counter_total() >= int(_prompt.get(\"count\", 0)):\n\t\t_add_submit_selection_option(\"select_counter\")", "\t_add_submit_selection_option(\"select_counter\")")], FAM),
    ("sum: offer guard on the submit option", CTRL,
     [("\tif _sum_selection_is_valid():\n\t\t_add_submit_selection_option(\"select_sum\")", "\t_add_submit_selection_option(\"select_sum\")")], FAM),
    ("sum: mandatory list left out of the equation", CTRL,
     [("\tfor entry in _prompt.get(\"must\", []):\n\t\tparams.append(_sum_param_of(entry))\n", "")], FAM),
    ("disfield: type 24 not routed to the placement decoder", CTRL,
     [("\t12, 13, 14, 15, 16, 18, 19, 20, 24, 26,", "\t12, 13, 14, 15, 16, 18, 19, 20, 26,"),
      ("\t\t24:\n\t\t\treturn _decode_select_disfield(body)\n", "")], FAM),
    ("disfield: the flag that says the player is disabling zones", CTRL,
     [("\tdecoded[\"disables\"] = true\n", "")], FAM),
    ("place: the one-placement guard", CTRL,
     [("\tif kind == \"place\" and int(prompt.get(\"count\", 0)) != 1:", "\tif false:")], FAM),
    ("scissors: hand numbering swapped", CTRL,
     [("const RPS_HANDS := {1: \"rock\", 2: \"scissors\", 3: \"paper\"}", "const RPS_HANDS := {1: \"rock\", 2: \"paper\", 3: \"scissors\"}")], FAM),
    ("race: the guard against asking for more than the mask offers", CTRL,
     [("\t\tif announced < 1 or offered < announced:", "\t\tif announced < 1:")], FAM),
    ("race: the answer written 32 bits wide", CTRL,
     [("\t\tresponse.resize(8)\n\t\tresponse.encode_u64(0, mask)", "\t\tresponse.resize(4)\n\t\tresponse.encode_u32(0, mask)")], FAM),
    ("number: the answer encodes the value instead of its index", CTRL,
     [("\t\tresponse.encode_s32(0, index)", "\t\tresponse.encode_s32(0, int(values[index]))")], FAM),
    ("announce_card: the specific refusal", CTRL,
     [("\tif kind == \"announce_card\":", "\tif false:")], FAM),
    ("deck request: type 8 dropped from the refusal list", CTRL,
     [("const UNVERIFIED_PROMPT_TYPES := [8]", "const UNVERIFIED_PROMPT_TYPES := []")], FAM),
    ("prompt ownership: the seat comparison", CTRL,
     [("\tif owner < 0 or owner > 1 or owner != _seat:", "\tif owner < 0 or owner > 1:")], FAM),
    ("counter: the frame length check", CTRL,
     [("\tif candidates == 0 or candidates > 4096 or 9 + candidates * COUNTER_ENTRY_WIDTH != body.size():", "\tif candidates == 0 or candidates > 4096:")], FAM),
    ("race: the frame length check", CTRL,
     [("\tif body.size() != 10 or int(body[0]) > 1:", "\tif int(body[0]) > 1:")], FAM),
    ("sort: the frame length check", CTRL,
     [("\tif count == 0 or count > 4096 or 5 + count * SORT_ENTRY_WIDTH != body.size():", "\tif count == 0 or count > 4096:")], FAM),
    ("sum: the trailing-length check after both lists", CTRL,
     [("\tif int(selectable[\"next\"]) != body.size():\n\t\treturn {}\n", "")], FAM),
    ("ui: the label branch", UI,
     [("\tif entry.has(\"label\"):\n\t\t# A named value (a race, an attribute, a hand, a number) reads better\n\t\t# than its bit or index, and the controller has already decided which\n\t\t# names this prompt may show.\n\t\tlabel = str(entry[\"label\"])\n", "")], UIS),
    ("opponent: the sort rule", OPP,
     [("\t\t\"sort\":\n\t\t\tdecision = _sort(options)\n", "")], "tests/duel_opponent_smoke.gd"),
    ("opponent: the counter rule", OPP,
     [("\t\t\"select_counter\":\n\t\t\tdecision = _select_counter(options, view)\n", "")], "tests/duel_opponent_smoke.gd"),
    ("opponent: the scissors rule", OPP,
     [("\t\t\"rps\":\n\t\t\tdecision = _first_of_kind(options, \"hand\")\n", "")], "tests/duel_opponent_smoke.gd"),
]


def run(test_file):
    proc = subprocess.run(
        [GODOT, "--headless", "--path", str(ROOT), "--script", "res://" + test_file],
        capture_output=True, text=True, timeout=180,
    )
    out = proc.stdout + proc.stderr
    return proc.returncode, out


def main():
    results = []
    for label, path, edits, test_file in MUTATIONS:
        target = ROOT / path
        original = target.read_text()
        mutated = original
        applied = True
        for old, new in edits:
            if old not in mutated:
                applied = False
                break
            mutated = mutated.replace(old, new, 1)
        if not applied:
            results.append((label, "MUTATION DID NOT APPLY", []))
            continue
        target.write_text(mutated)
        try:
            code, out = run(test_file)
        finally:
            target.write_text(original)
        fails = [line.strip()[6:] for line in out.splitlines() if line.startswith("FAIL: ")]
        if code == 0 and not fails:
            results.append((label, "STILL GREEN (no test caught it)", []))
        else:
            results.append((label, "RED", fails))
    print("=" * 100)
    for label, status, fails in results:
        print(f"{status:12} | {label}")
        for item in fails:
            print(f"             -> {item}")
    print("=" * 100)
    for label, status, fails in results:
        if status != "RED":
            print(f"UNCLAIMED: {label} -> {status}")


if __name__ == "__main__":
    main()
