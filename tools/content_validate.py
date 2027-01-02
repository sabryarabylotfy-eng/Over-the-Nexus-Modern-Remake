#!/usr/bin/env python3
"""Offline validator for data-driven story content packages (Python stdlib only)."""
from __future__ import annotations

import argparse
import json
import re
import sys
from collections import defaultdict, deque
from pathlib import Path
from typing import Any

CLASSES = {"original_canon", "expanded_canon", "optional"}
ID_RE = re.compile(r"^[a-z][a-z0-9_]*(?:\.[a-z][a-z0-9_]*)+$")
KINDS = ("areas", "npcs", "quests", "dialogues", "rewards", "unlock_edges", "duels")


def validate_package(package: Any, source: str = "<memory>", localization_keys: set[str] | None = None) -> list[str]:
    errors: list[str] = []

    def fail(message: str) -> None:
        errors.append(f"{source}: {message}")

    def require_key(owner: str, key: Any, field: str) -> None:
        if not isinstance(key, str) or not key:
            fail(f"{owner}: {field} is required")
        elif localization_keys is not None and key not in localization_keys:
            fail(f"{owner}: missing localization key '{key}'")

    if not isinstance(package, dict):
        return [f"{source}: package root must be an object"]
    if type(package.get("schema_version")) is not int or package.get("schema_version") != 1:
        fail("schema_version must be integer 1")
    records: dict[str, list[dict[str, Any]]] = {}
    ids: dict[str, str] = {}
    for kind in KINDS:
        values = package.get(kind, [])
        if not isinstance(values, list):
            fail(f"{kind} must be an array")
            values = []
        records[kind] = [v for v in values if isinstance(v, dict)]
        if len(records[kind]) != len(values):
            fail(f"{kind} entries must be objects")
        for index, record in enumerate(records[kind]):
            rid = record.get("id")
            if not isinstance(rid, str) or not ID_RE.fullmatch(rid):
                fail(f"{kind}[{index}] has invalid namespaced id")
                continue
            if rid in ids:
                fail(f"duplicate id '{rid}' in {kind}; already declared in {ids[rid]}")
            else:
                ids[rid] = kind
            if not isinstance(record.get("content_class"), str) or record.get("content_class") not in CLASSES:
                fail(f"{rid}: content_class must be one of {sorted(CLASSES)}")

    areas = {r.get("id"): r for r in records["areas"] if isinstance(r.get("id"), str)}
    npcs = {r.get("id"): r for r in records["npcs"] if isinstance(r.get("id"), str)}
    quests = {r.get("id"): r for r in records["quests"] if isinstance(r.get("id"), str)}
    dialogues = {r.get("id"): r for r in records["dialogues"] if isinstance(r.get("id"), str)}
    rewards = {r.get("id"): r for r in records["rewards"] if isinstance(r.get("id"), str)}
    duels = {r.get("id"): r for r in records["duels"] if isinstance(r.get("id"), str)}
    for rid, reward in rewards.items():
        if not isinstance(reward.get("reward_type"), str) or reward.get("reward_type") not in {"story_flag", "item", "currency", "cosmetic", "deck"}:
            fail(f"{rid}: unsupported reward_type")
        require_key(rid, reward.get("label_key"), "label_key")

    starts = {aid for aid, a in areas.items() if a.get("is_start_area") is True}
    required = {aid for aid, a in areas.items() if a.get("required_for_main_story") is True}
    for aid, area in areas.items():
        require_key(aid, area.get("display_name_key"), "display_name_key")
        for flag in ("is_start_area", "required_for_main_story"):
            if flag in area and type(area[flag]) is not bool:
                fail(f"{aid}: {flag} must be boolean")

    for nid, npc in npcs.items():
        if not isinstance(npc.get("area_id"), str) or npc.get("area_id") not in areas:
            fail(f"{nid}: missing area_id '{npc.get('area_id')}'")
        require_key(nid, npc.get("display_name_key"), "display_name_key")
        did = npc.get("dialogue_id")
        if not isinstance(did, str) or did not in dialogues:
            fail(f"{nid}: missing dialogue_id '{did}'")
        quest_id = npc.get("quest_id")
        if quest_id is not None and (not isinstance(quest_id, str) or quest_id not in quests):
            fail(f"{nid}: missing quest_id '{quest_id}'")
        duel_id = npc.get("duel_id")
        if duel_id is not None and (not isinstance(duel_id, str) or duel_id not in duels):
            fail(f"{nid}: missing duel_id '{duel_id}'")

    # A duel record is the whole of what the two seats play: which deck the player
    # brings, which deck the opponent brings, and the rules. An empty field would
    # resolve to a duel nobody can play, so each one is required. The opponent's
    # deck is a legacy deck name, which this tool cannot resolve without the card
    # data; that check lives in DuelDecks, at the moment a duel is accepted.
    for did, duel in duels.items():
        area_id = duel.get("area_id")
        if area_id is not None and (not isinstance(area_id, str) or area_id not in areas):
            fail(f"{did}: missing area_id '{area_id}'")
        for field in ("player_deck", "opponent_deck", "rules"):
            value = duel.get(field)
            if not isinstance(value, str) or not value.strip():
                fail(f"{did}: {field} must be a non-empty string")

    quest_graph: dict[str, list[str]] = defaultdict(list)
    for qid, quest in quests.items():
        if not isinstance(quest.get("quest_type"), str) or quest.get("quest_type") not in {"main", "side"}:
            fail(f"{qid}: quest_type must be main or side")
        if not isinstance(quest.get("area_id"), str) or quest.get("area_id") not in areas:
            fail(f"{qid}: missing area_id '{quest.get('area_id')}'")
        giver = quest.get("giver_npc_id")
        if giver is not None and (not isinstance(giver, str) or giver not in npcs):
            fail(f"{qid}: missing giver_npc_id '{giver}'")
        require_key(qid, quest.get("title_key"), "title_key")
        require_key(qid, quest.get("objective_key"), "objective_key")
        for optional_key in ("completion_title_key", "completion_text_key"):
            if optional_key in quest:
                require_key(qid, quest.get(optional_key), optional_key)
        reward_ids = quest.get("reward_ids", [])
        if not isinstance(reward_ids, list):
            fail(f"{qid}: reward_ids must be an array")
            reward_ids = []
        for reward_id in reward_ids:
            if not isinstance(reward_id, str) or reward_id not in rewards:
                fail(f"{qid}: missing reward_id '{reward_id}'")
        prereqs = quest.get("prerequisite_quest_ids", [])
        if not isinstance(prereqs, list):
            fail(f"{qid}: prerequisite_quest_ids must be an array")
            prereqs = []
        for dep in prereqs:
            if not isinstance(dep, str) or dep not in quests:
                fail(f"{qid}: missing prerequisite quest '{dep}'")
            else:
                quest_graph[qid].append(dep)
                if quest.get("quest_type") == "main" and quests[dep].get("content_class") == "optional":
                    fail(f"{qid}: main quest depends on optional quest '{dep}'")

    # Detect prerequisite cycles with a depth-first traversal.
    visiting: set[str] = set()
    visited: set[str] = set()

    def visit(qid: str) -> None:
        if qid in visiting:
            fail(f"quest prerequisite cycle includes '{qid}'")
            return
        if qid in visited:
            return
        visiting.add(qid)
        for dep in quest_graph.get(qid, []):
            visit(dep)
        visiting.remove(qid)
        visited.add(qid)

    for qid in quests:
        visit(qid)

    for did, dialogue in dialogues.items():
        speaker = dialogue.get("speaker_npc_id")
        if not isinstance(speaker, str) or speaker not in npcs:
            fail(f"{did}: missing speaker_npc_id '{speaker}'")
        nodes = dialogue.get("nodes", [])
        if not isinstance(nodes, list):
            fail(f"{did}: nodes must be an array")
            nodes = []
        node_map: dict[str, dict[str, Any]] = {}
        for node in nodes:
            if not isinstance(node, dict) or not isinstance(node.get("id"), str):
                fail(f"{did}: each node needs a string id")
                continue
            node_id = node["id"]
            if node_id in node_map:
                fail(f"{did}: duplicate node id '{node_id}'")
            node_map[node_id] = node
        if not isinstance(dialogue.get("start_node_id"), str) or dialogue.get("start_node_id") not in node_map:
            fail(f"{did}: start_node_id does not reference a node")
        for node_id, node in node_map.items():
            require_key(f"{did}/{node_id}", node.get("line_key"), "line_key")
            next_node = node.get("next_node_id")
            if next_node is not None and (not isinstance(next_node, str) or next_node not in node_map):
                fail(f"{did}/{node_id}: next_node_id '{next_node}' is missing")
            choices = node.get("choices", [])
            if not isinstance(choices, list):
                fail(f"{did}/{node_id}: choices must be an array")
                continue
            choice_ids: set[str] = set()
            for choice in choices:
                if not isinstance(choice, dict):
                    fail(f"{did}/{node_id}: choice must be an object")
                    continue
                cid = choice.get("id")
                if not isinstance(cid, str) or not cid:
                    fail(f"{did}/{node_id}: choice id must be a non-empty string")
                else:
                    if cid in choice_ids:
                        fail(f"{did}/{node_id}: duplicate choice id '{cid}'")
                    choice_ids.add(cid)
                if not isinstance(choice.get("target_node_id"), str) or choice.get("target_node_id") not in node_map:
                    fail(f"{did}/{node_id}: choice target '{choice.get('target_node_id')}' is missing")
                require_key(f"{did}/{node_id}", choice.get("label_key"), "choice label_key")
            valid_choice_ids = [
                choice.get("id") for choice in choices
                if isinstance(choice, dict) and isinstance(choice.get("id"), str) and choice.get("id")
            ]
            if len(valid_choice_ids) != len(set(valid_choice_ids)):
                fail(f"{did}/{node_id}: duplicate choice id")

    adjacency: dict[str, list[str]] = defaultdict(list)
    for edge in records["unlock_edges"]:
        eid = edge.get("id", "<edge>")
        src, dst = edge.get("from_area_id"), edge.get("to_area_id")
        if not isinstance(src, str) or src not in areas:
            fail(f"{eid}: missing from_area_id '{src}'")
        if not isinstance(dst, str) or dst not in areas:
            fail(f"{eid}: missing to_area_id '{dst}'")
        prereqs = edge.get("prerequisite_quest_ids", [])
        if not isinstance(prereqs, list):
            fail(f"{eid}: prerequisite_quest_ids must be an array")
            prereqs = []
        for dep in prereqs:
            if not isinstance(dep, str) or dep not in quests:
                fail(f"{eid}: missing prerequisite quest '{dep}'")
            elif isinstance(dst, str) and dst in required and edge.get("content_class") != "optional" and quests[dep].get("content_class") == "optional":
                fail(f"{eid}: required story edge depends on optional quest '{dep}'")
        if isinstance(src, str) and src in areas and isinstance(dst, str) and dst in areas and edge.get("content_class") != "optional":
            adjacency[src].append(dst)
        if isinstance(dst, str) and dst in required and edge.get("content_class") == "optional":
            fail(f"{eid}: optional edge cannot lead into required story area '{dst}'")

    reachable = set(starts)
    queue = deque(starts)
    while queue:
        current = queue.popleft()
        for target in adjacency.get(current, []):
            if target not in reachable:
                reachable.add(target)
                queue.append(target)
    if required and not starts:
        fail("required story areas exist but no start area is declared")
    for aid in sorted(required - reachable):
        fail(f"required story area '{aid}' is unreachable from every start area without optional content")

    return errors


SOURCE_CATALOG = Path("data/localization/en.json")


def validate_catalog_parity(source_path: Path, catalog_paths: list[Path]) -> list[str]:
    """Every key the source catalog defines must exist in every other catalog.

    A key missing from one language is a line that reads in the other, which is
    the half-translated interface this check exists to stop. A key that only one
    language has is the same mistake from the other side.
    """
    errors: list[str] = []
    try:
        source = json.loads(source_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        return [f"{source_path}: cannot read localization catalog: {exc}"]
    if not isinstance(source, dict) or not source:
        return [f"{source_path}: localization root must be a non-empty object"]
    for path in catalog_paths:
        try:
            catalog = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError) as exc:
            errors.append(f"{path}: cannot read localization catalog: {exc}")
            continue
        if not isinstance(catalog, dict) or not catalog:
            errors.append(f"{path}: localization root must be a non-empty object")
            continue
        for key in sorted(k for k in source if k not in catalog):
            errors.append(f"{path}: missing key '{key}' that {source_path} defines")
        for key in sorted(k for k in catalog if k not in source):
            errors.append(f"{path}: key '{key}' is not in {source_path}")
        for key, value in catalog.items():
            if not isinstance(value, str) or not value.strip():
                errors.append(f"{path}: '{key}' must be a non-empty string")
    return errors


def validate_path(root: Path, localization_path: Path = SOURCE_CATALOG) -> list[str]:
    errors: list[str] = []
    files = sorted(root.rglob("*.json")) if root.is_dir() else [root]
    if not files:
        return [f"{root}: no JSON content packages found"]

    localization_keys: set[str] = set()
    try:
        localization = json.loads(localization_path.read_text(encoding="utf-8"))
        if not isinstance(localization, dict) or not localization:
            errors.append(f"{localization_path}: localization root must be a non-empty object")
        else:
            for key, value in localization.items():
                if not isinstance(key, str) or not key or not isinstance(value, str) or not value:
                    errors.append(f"{localization_path}: localization keys and values must be non-empty strings")
                else:
                    localization_keys.add(key)
    except (OSError, json.JSONDecodeError) as exc:
        errors.append(f"{localization_path}: cannot read localization catalog: {exc}")

    # Merge packages before validation so stable-ID references can cross files.
    merged: dict[str, Any] = {"schema_version": 1}
    for kind in KINDS:
        merged[kind] = []
    loaded_any = False
    for path in files:
        try:
            package = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError) as exc:
            errors.append(f"{path}: cannot read JSON: {exc}")
            continue
        if not isinstance(package, dict):
            errors.append(f"{path}: package root must be an object")
            continue
        loaded_any = True
        if type(package.get("schema_version")) is not int or package.get("schema_version") != 1:
            errors.append(f"{path}: schema_version must be integer 1")
        for kind in KINDS:
            values = package.get(kind, [])
            if not isinstance(values, list):
                errors.append(f"{path}: {kind} must be an array")
                continue
            merged[kind].extend(values)
    if loaded_any:
        errors.extend(validate_package(merged, str(root), localization_keys))
    return errors

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("path", nargs="?", type=Path, default=Path("data/content"))
    args = parser.parse_args()
    errors = validate_path(args.path)
    localization_directory = SOURCE_CATALOG.parent
    if localization_directory.is_dir():
        catalogs = sorted(
            path for path in localization_directory.glob("*.json")
            if path.name != SOURCE_CATALOG.name
        )
        errors.extend(validate_catalog_parity(SOURCE_CATALOG, catalogs))
    if errors:
        print("\n".join(errors), file=sys.stderr)
        return 1
    print(f"Content validation passed: {args.path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
