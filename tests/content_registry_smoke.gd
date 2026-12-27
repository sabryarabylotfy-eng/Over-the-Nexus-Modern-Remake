extends SceneTree
## Verifies runtime validation parity, localization, atomic loading and
## defensive lookups using the same synthetic package as the Python validator.

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var registry: Node = root.get_node_or_null("ContentRegistry")
	if registry == null:
		_fail("ContentRegistry autoload is missing.")
		return

	if not registry.load_from_directory("res://data/content/examples"):
		_fail("Synthetic example package failed to load: " + "; ".join(registry.last_errors))
		return
	if registry.record_count() != 13:
		_fail("Expected 13 records, got %d." % registry.record_count())
		return
	if not registry.has_record("areas", "area.example_start"):
		_fail("Start area was not indexed.")
		return
	if registry.get_localized_text("dialogue.example_mechanic.greeting") != "Welcome to the example area.":
		_fail("Localization key did not resolve from the English catalog.")
		return
	if not registry.get_localized_text("missing.localization.key").is_empty():
		_fail("Missing localization key returned fallback prose.")
		return

	var quest: Dictionary = registry.get_quest("quest.example_find_garage")
	if quest.get("quest_type") != "main":
		_fail("Quest lookup did not return the expected main quest.")
		return
	var npc: Dictionary = registry.get_npc("npc.example_mechanic")
	if npc.get("dialogue_id") != "dialogue.example_mechanic_intro":
		_fail("NPC dialogue reference was not preserved.")
		return
	var dialogue: Dictionary = registry.get_dialogue("dialogue.example_mechanic_intro")
	if dialogue.get("start_node_id") != "greeting":
		_fail("Dialogue graph start node was not loaded.")
		return
	if registry.get_reward("reward.example_story_token").is_empty():
		_fail("Reward record was not indexed.")
		return

	var edges: Array[Dictionary] = registry.get_unlock_edges_from("area.example_start")
	if edges.size() != 3:
		_fail("Expected three outgoing example area links.")
		return
	if registry.is_unlock_available("edge.example_start_to_garage", []):
		_fail("Quest-gated area unlocked without its prerequisite.")
		return
	if not registry.is_unlock_available("edge.example_start_to_garage", ["quest.example_find_garage"]):
		_fail("Area did not unlock after its prerequisite was completed.")
		return

	var expected_count: int = int(registry.call("record_count"))
	var empty_dir := "user://content_registry_empty"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(empty_dir))
	if registry.load_from_directory(empty_dir):
		_fail("An empty content directory was accepted.")
		return
	if registry.record_count() != expected_count or not registry.has_record("quests", "quest.example_find_garage"):
		_fail("Failed empty load replaced the previously valid registry.")
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(empty_dir))

	var duplicate_choice := _load_example_package()
	var first_choice: Dictionary = duplicate_choice["dialogues"][0]["nodes"][0]["choices"][0].duplicate(true)
	duplicate_choice["dialogues"][0]["nodes"][0]["choices"].append(first_choice)
	if not _assert_package_rejected(registry, duplicate_choice, "duplicate_choice", "duplicate choice id", expected_count):
		return

	var cyclic_quests := _load_example_package()
	cyclic_quests["quests"][0]["prerequisite_quest_ids"] = ["quest.example_optional_trial"]
	if not _assert_package_rejected(registry, cyclic_quests, "quest_cycle", "prerequisite cycle", expected_count):
		return

	var unreachable_area := _load_example_package()
	unreachable_area["unlock_edges"] = unreachable_area["unlock_edges"].filter(
		func(edge: Dictionary) -> bool: return edge.get("to_area_id") != "area.example_garage"
	)
	if not _assert_package_rejected(registry, unreachable_area, "unreachable_area", "unreachable without optional content", expected_count):
		return

	var optional_main_path := _load_example_package()
	optional_main_path["unlock_edges"][0]["content_class"] = "optional"
	if not _assert_package_rejected(registry, optional_main_path, "optional_required_edge", "optional edge cannot lead into required story area", expected_count):
		return

	var optional_edge_prerequisite := _load_example_package()
	optional_edge_prerequisite["unlock_edges"][0]["prerequisite_quest_ids"] = ["quest.example_optional_trial"]
	if not _assert_package_rejected(registry, optional_edge_prerequisite, "optional_edge_prerequisite", "required story edge depends on optional quest", expected_count):
		return

	var missing_translation := _load_example_package()
	missing_translation["areas"][0]["display_name_key"] = "missing.localization.key"
	if not _assert_package_rejected(registry, missing_translation, "missing_translation", "missing localization key", expected_count):
		return

	var quest_manager: Node = root.get_node_or_null("QuestManager")
	if quest_manager == null:
		_fail("QuestManager autoload is missing.")
		return
	var saved_completed: Array = quest_manager.completed_quest_ids.duplicate()
	var saved_active_id: String = quest_manager.active_quest_id
	quest_manager.completed_quest_ids.clear()
	quest_manager.active_quest_id = ""
	if quest_manager.can_start_quest("quest.example_optional_trial"):
		_fail("A quest started before its declared prerequisite was completed.")
		return
	quest_manager.completed_quest_ids.append("quest.example_find_garage")
	if not quest_manager.can_start_quest("quest.example_optional_trial"):
		_fail("A quest remained blocked after its prerequisite was completed.")
		return
	quest_manager.active_quest_id = "quest.example_find_garage"
	if quest_manager.can_start_quest("quest.example_optional_trial"):
		_fail("A second quest started while another quest is active.")
		return
	quest_manager.completed_quest_ids.clear()
	for completed_id in saved_completed:
		quest_manager.completed_quest_ids.append(String(completed_id))
	quest_manager.active_quest_id = saved_active_id

	# Returned records must be defensive copies, never mutable registry storage.
	quest["quest_type"] = "corrupted"
	if registry.get_quest("quest.example_find_garage").get("quest_type") != "main":
		_fail("Caller mutation leaked into the content registry.")
		return

	print("CONTENT REGISTRY TESTS PASSED: localization, source-of-truth loading, empty-load rejection, references, choice IDs, quest cycles, required-area reachability, optional isolation, prerequisites, and defensive copies.")
	quit(0)

func _load_example_package() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/content/examples/crash_town_slice.json"))
	return parsed if parsed is Dictionary else {}

func _assert_package_rejected(registry: Node, package: Dictionary, test_name: String, expected_error: String, expected_count: int) -> bool:
	var directory_uri := "user://content_registry_" + test_name
	var directory_path := ProjectSettings.globalize_path(directory_uri)
	DirAccess.make_dir_recursive_absolute(directory_path)
	var package_path := directory_uri.path_join("invalid.json")
	var file := FileAccess.open(package_path, FileAccess.WRITE)
	if file == null:
		_fail("Could not write temporary invalid package for " + test_name)
		return false
	file.store_string(JSON.stringify(package))
	file.close()

	if registry.load_from_directory(directory_uri):
		_fail("Runtime validator accepted invalid package: " + test_name)
		return false
	var error_text := "; ".join(registry.last_errors)
	if not error_text.contains(expected_error):
		_fail("Runtime validator did not report '%s' for %s: %s" % [expected_error, test_name, error_text])
		return false
	if registry.record_count() != expected_count or not registry.has_record("quests", "quest.example_find_garage"):
		_fail("Invalid package '%s' replaced the previous valid registry." % test_name)
		return false

	DirAccess.remove_absolute(ProjectSettings.globalize_path(package_path))
	DirAccess.remove_absolute(directory_path)
	return true

func _fail(message: String) -> void:
	push_error("CONTENT REGISTRY TEST FAILED: " + message)
	quit(1)
