extends SceneTree
## Verifies deterministic package loading, references, and defensive lookups.

func _initialize() -> void:
	call_deferred("_run_tests")

func _run_tests() -> void:
	var registry: Node = root.get_node_or_null("ContentRegistry")
	if registry == null:
		_fail("ContentRegistry autoload is missing.")
		return

	if not registry.load_from_directory("res://data/content/examples"):
		_fail("Synthetic example package failed to load: " + str(registry.last_errors))
		return
	if registry.record_count() != 13:
		_fail("Expected 13 records, got %d." % registry.record_count())
		return
	if not registry.has_record("areas", "area.example_start"):
		_fail("Start area was not indexed.")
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

	# Returned records must be defensive copies, never mutable registry storage.
	quest["quest_type"] = "corrupted"
	if registry.get_quest("quest.example_find_garage").get("quest_type") != "main":
		_fail("Caller mutation leaked into the content registry.")
		return

	print("CONTENT REGISTRY TESTS PASSED: package load, stable-ID lookup, cross-record links, unlock prerequisites, and defensive copies.")
	quit(0)

func _fail(message: String) -> void:
	push_error("CONTENT REGISTRY TEST FAILED: " + message)
	quit(1)
