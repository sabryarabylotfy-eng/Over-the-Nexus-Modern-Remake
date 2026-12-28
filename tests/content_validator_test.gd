extends SceneTree
## Headless tests for tools/content_validator.gd.

const Validator := preload("res://tools/content_validator.gd")
const EXAMPLE := "res://docs/examples/content_example.json"
const QUEST := "quest.crash_town.find_the_garage"

var failures := 0
var pack: Dictionary = {}

func _initialize() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(EXAMPLE))
	if not (parsed is Dictionary):
		printerr("CONTENT VALIDATOR TESTS FAILED: cannot read the example")
		quit(1)
		return
	pack = parsed
	var clean: Array[String] = Validator.new().validate(pack)
	_check(clean.is_empty(), "example is valid %s" % str(clean))

	var data := pack.duplicate(true)
	data["records"].append(_record(data, QUEST).duplicate(true))
	_expect(data, "duplicate_id")

	data = pack.duplicate(true)
	_record(data, "npc.crash_town.resident")["area"] = "area.nope"
	_expect(data, "missing_ref")

	data = pack.duplicate(true)
	_record(data, QUEST)["requires"] = [{"quest_completed": QUEST}]
	_expect(data, "bad_prerequisite")

	data = pack.duplicate(true)
	data["records"].append({"id": "flag.never_set", "type": "flag", "class": "expanded"})
	_record(data, QUEST)["requires"] = [{"flag": "flag.never_set"}]
	_expect(data, "unreachable_required")

	data = pack.duplicate(true)
	_record(data, QUEST)["requires"] = [{"quest_completed": "quest.outskirts.look_around"}]
	_expect(data, "isolation")

	data = pack.duplicate(true)
	_record(data, QUEST)["class"] = "optional"
	_expect(data, "isolation")

	data = pack.duplicate(true)
	data["strings"]["en"].erase("quest.garage.title")
	_expect(data, "missing_text")

	data = pack.duplicate(true)
	_record(data, "area.crash_town")["class"] = "canon"
	_expect(data, "canon_source")

	_expect({"records": 1}, "schema")
	data = pack.duplicate(true)
	data["records"].append(5)
	_expect(data, "schema")

	if failures == 0:
		print("CONTENT VALIDATOR TESTS PASSED")
		quit(0)
	else:
		print("CONTENT VALIDATOR TESTS FAILED: %d" % failures)
		quit(1)

func _record(data: Dictionary, id: String) -> Dictionary:
	for record in data["records"]:
		if record["id"] == id:
			return record
	return {}

func _expect(data: Variant, code: String) -> void:
	var errors: Array[String] = Validator.new().validate(data)
	var found := false
	for message in errors:
		if message.begins_with(code + ":"):
			found = true
	_check(found, "reports %s %s" % [code, str(errors)])

func _check(condition: bool, what: String) -> void:
	if condition:
		print("  ok   " + what)
	else:
		failures += 1
		printerr("  FAIL " + what)
