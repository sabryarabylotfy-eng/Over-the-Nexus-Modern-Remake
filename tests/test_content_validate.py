import copy
import json
import unittest
import tempfile
from pathlib import Path

from tools.content_validate import validate_catalog_parity, validate_package, validate_path

FIXTURE = Path(__file__).parents[1] / "data/content/examples/crash_town_slice.json"


class ContentValidationTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.valid = json.loads(FIXTURE.read_text(encoding="utf-8"))

    def test_example_package_is_valid(self):
        self.assertEqual([], validate_package(self.valid))

    def test_duplicate_ids_are_rejected(self):
        package = copy.deepcopy(self.valid)
        package["areas"].append(copy.deepcopy(package["areas"][0]))
        self.assertTrue(any("duplicate id" in e for e in validate_package(package)))

    def test_missing_references_are_rejected(self):
        package = copy.deepcopy(self.valid)
        package["npcs"][0]["area_id"] = "area.missing"
        self.assertTrue(any("missing area_id" in e for e in validate_package(package)))

    def test_invalid_prerequisite_and_cycle_are_rejected(self):
        package = copy.deepcopy(self.valid)
        package["quests"][0]["prerequisite_quest_ids"] = ["quest.missing"]
        package["quests"][1]["prerequisite_quest_ids"] = ["quest.example_optional_trial"]
        errors = validate_package(package)
        self.assertTrue(any("missing prerequisite" in e for e in errors))
        self.assertTrue(any("cycle" in e for e in errors))

    def test_required_area_must_be_reachable_without_optional_edges(self):
        package = copy.deepcopy(self.valid)
        package["unlock_edges"] = [
            e for e in package["unlock_edges"]
            if e["to_area_id"] != "area.example_garage"
        ]
        self.assertTrue(any("unreachable" in e for e in validate_package(package)))

    def test_optional_content_cannot_block_main_story(self):
        package = copy.deepcopy(self.valid)
        package["quests"][0]["prerequisite_quest_ids"] = ["quest.example_optional_trial"]
        package["unlock_edges"][0]["content_class"] = "optional"
        errors = validate_package(package)
        self.assertTrue(any("main quest depends on optional" in e for e in errors))
        self.assertTrue(any("optional edge cannot lead into required" in e for e in errors))
        package = copy.deepcopy(self.valid)
        package["unlock_edges"][0]["prerequisite_quest_ids"] = ["quest.example_optional_trial"]
        edge_errors = validate_package(package)
        self.assertTrue(any("required story edge depends on optional quest" in e for e in edge_errors))

    def test_missing_sequential_dialogue_target_is_rejected(self):
        package = copy.deepcopy(self.valid)
        package["dialogues"][0]["nodes"][0]["next_node_id"] = "dialogue.missing"
        self.assertTrue(any("next_node_id" in e for e in validate_package(package)))

    def test_missing_reward_reference_is_rejected(self):
        package = copy.deepcopy(self.valid)
        package["quests"][0]["reward_ids"] = ["reward.missing"]
        self.assertTrue(any("missing reward_id" in e for e in validate_package(package)))

    def test_malformed_reference_types_are_reported_not_crashed(self):
        package = copy.deepcopy(self.valid)
        package["npcs"][0]["area_id"] = []
        package["quests"][0]["quest_type"] = []
        package["unlock_edges"][0]["to_area_id"] = {}
        errors = validate_package(package)
        self.assertTrue(any("missing area_id" in e for e in errors))
        self.assertTrue(any("quest_type" in e for e in errors))
        self.assertTrue(any("missing to_area_id" in e for e in errors))

    def test_cross_file_references_are_resolved_as_one_content_library(self):
        package = copy.deepcopy(self.valid)
        areas = package.pop("areas")
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "areas.json").write_text(
                json.dumps({"schema_version": 1, "areas": areas}),
                encoding="utf-8",
            )
            (root / "story.json").write_text(
                json.dumps(package),
                encoding="utf-8",
            )
            self.assertEqual([], validate_path(root))

    def test_missing_localization_key_is_rejected(self):
        package = copy.deepcopy(self.valid)
        package["areas"][0]["display_name_key"] = "missing.localization.key"
        localization = json.loads((Path(__file__).parents[1] / "data/localization/en.json").read_text(encoding="utf-8"))
        errors = validate_package(package, localization_keys=set(localization))
        self.assertTrue(any("missing localization key" in e for e in errors))

    def test_duplicate_choice_ids_are_rejected(self):
        package = copy.deepcopy(self.valid)
        first = copy.deepcopy(package["dialogues"][0]["nodes"][0]["choices"][0])
        package["dialogues"][0]["nodes"][0]["choices"].append(first)
        self.assertTrue(any("duplicate choice id" in e for e in validate_package(package)))

    def test_shipped_catalogs_carry_the_same_keys(self):
        localization = Path(__file__).parents[1] / "data/localization"
        catalogs = sorted(p for p in localization.glob("*.json") if p.name != "en.json")
        self.assertTrue(catalogs, "no second localization catalog is shipped")
        self.assertEqual([], validate_catalog_parity(localization / "en.json", catalogs))

    def test_catalog_missing_a_key_is_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source = root / "en.json"
            other = root / "xx.json"
            source.write_text(json.dumps({"a.one": "One", "a.two": "Two"}), encoding="utf-8")
            other.write_text(json.dumps({"a.one": "Un"}), encoding="utf-8")
            errors = validate_catalog_parity(source, [other])
            self.assertTrue(any("missing key 'a.two'" in e for e in errors))

    def test_catalog_with_an_extra_key_is_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source = root / "en.json"
            other = root / "xx.json"
            source.write_text(json.dumps({"a.one": "One"}), encoding="utf-8")
            other.write_text(json.dumps({"a.one": "Un", "a.two": "Deux"}), encoding="utf-8")
            errors = validate_catalog_parity(source, [other])
            self.assertTrue(any("'a.two' is not in" in e for e in errors))

    def test_catalog_with_an_empty_value_is_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            source = root / "en.json"
            other = root / "xx.json"
            source.write_text(json.dumps({"a.one": "One"}), encoding="utf-8")
            other.write_text(json.dumps({"a.one": "   "}), encoding="utf-8")
            errors = validate_catalog_parity(source, [other])
            self.assertTrue(any("non-empty string" in e for e in errors))

    def test_dialogue_targets_must_exist(self):
        package = copy.deepcopy(self.valid)
        package["dialogues"][0]["nodes"][0]["choices"][0]["target_node_id"] = "missing"
        self.assertTrue(any("choice target" in e for e in validate_package(package)))


if __name__ == "__main__":
    unittest.main()
