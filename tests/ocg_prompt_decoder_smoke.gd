extends SceneTree
## Fixtures for the verified SELECT_IDLECMD and SELECT_BATTLECMD layouts.

const Decoder = preload("res://scripts/ocg_prompt_decoder.gd")

func _initialize() -> void:
	call_deferred("_run")

func _append_u32(bytes: PackedByteArray, value: int) -> void:
	var offset := bytes.size()
	bytes.resize(offset + 4)
	bytes.encode_u32(offset, value)

func _append_entries(bytes: PackedByteArray, entry_size: int, count: int) -> void:
	_append_u32(bytes, count)
	for index in range(count):
		for byte_index in range(entry_size):
			bytes.append((index + byte_index) % 256)

func _run() -> void:
	var decoder = Decoder.new()
	var idle := PackedByteArray([1])
	for entry_size in [10, 10, 7, 10, 10]:
		_append_entries(idle, entry_size, 1)
	_append_entries(idle, 18, 2)
	idle.append_array(PackedByteArray([1, 0, 1]))
	var idle_result: Dictionary = decoder.decode({"type": 11, "body": idle})
	_expect(idle_result.get("ok", false), "idle prompt decodes")
	if idle_result.get("ok", false):
		var prompt: Dictionary = idle_result.prompt
		_expect(prompt.player == 1, "idle prompt player is preserved")
		_expect(prompt.lists.size() == 5, "idle prompt exposes five action lists")
		_expect(prompt.lists[2][0].size() == 7, "idle prompt preserves the seven-byte entry layout")
		_expect(prompt.chains.size() == 2, "idle prompt chain choices decode")
		_expect(prompt.to_battle and not prompt.to_end and prompt.can_shuffle, "idle prompt phase flags decode")

	var battle := PackedByteArray([0])
	_append_entries(battle, 18, 1)
	_append_entries(battle, 11, 2)
	battle.append_array(PackedByteArray([1, 1]))
	var battle_result: Dictionary = decoder.decode({"type": 10, "body": battle})
	_expect(battle_result.get("ok", false), "battle prompt decodes")
	if battle_result.get("ok", false):
		var battle_prompt: Dictionary = battle_result.prompt
		_expect(battle_prompt.player == 0, "battle prompt player is preserved")
		_expect(battle_prompt.chains.size() == 1, "battle prompt chain choices decode")
		_expect(battle_prompt.attacks.size() == 2, "battle prompt attack choices decode")
		_expect(battle_prompt.to_main2 and battle_prompt.to_end, "battle prompt phase flags decode")

	var truncated := PackedByteArray([0, 1, 0, 0, 0, 1])
	var bad_result: Dictionary = decoder.decode({"type": 11, "body": truncated})
	_expect(not bad_result.get("ok", true), "truncated idle prompt is rejected")
	var unsupported: Dictionary = decoder.decode({"type": 5, "body": PackedByteArray([0])})
	_expect(not unsupported.get("ok", true), "non-menu message type is rejected")

	if failures == 0:
		print("OCG PROMPT DECODER TESTS PASSED")
		quit(0)
	else:
		push_error("OCG PROMPT DECODER TESTS FAILED: %d failure(s)" % failures)
		quit(1)

var failures := 0

func _expect(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)
