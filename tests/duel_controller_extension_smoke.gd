extends SceneTree
## Real Godot 4.8 + GDExtension proof for the seat-aware DuelController.
## The first-option policy is only a bounded test driver, not opponent AI.
## It stops safely at the first prompt family not yet implemented by the controller.

const Controller = preload("res://scripts/duel_controller.gd")
const DECK := [
	46986414,46986414,46986414,46986414,46986414,
	55144522,55144522,55144522,83764718,83764718,
	26202165,26202165,26202165,54652250,54652250,
	89631139,89631139,89631139,89631139,89631139,
	46986414,46986414,46986414,46986414,46986414,
	55144522,55144522,26202165,26202165,26202165,
	54652250,54652250,54652250,89631139,89631139,89631139,
	46986414,46986414,46986414,55144522,55144522,55144522,
]
const SEAT_ALREADY_ANSWERED := 4
const PROMPT_BUDGET := 80

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if not ClassDB.class_exists("OCGDuel"):
		return _fail("The real OCGDuel GDExtension class is not registered.")
	var duel: Object = ClassDB.instantiate("OCGDuel")
	if duel == null:
		return _fail("The real OCGDuel class could not be instantiated.")
	var seed_value := 11
	if not bool(duel.call("open", seed_value, ProjectSettings.globalize_path("res://scripts"), ProjectSettings.globalize_path("res://cards.bin"))):
		return _fail("The real OCGDuel failed to open: " + str(duel.call("last_error")))
	var deck := PackedInt32Array(DECK)
	if not bool(duel.call("add_deck", 0, deck)) or not bool(duel.call("add_deck", 1, deck)):
		return _fail("The real OCGDuel rejected the test decks: " + str(duel.call("last_error")))
	duel.call("start")
	if not bool(duel.call("seat_open", seed_value)):
		return _fail("The real seat host failed to open: " + str(duel.call("last_error")))
	var token0 := int(duel.call("seat_token", 0))
	var token1 := int(duel.call("seat_token", 1))
	if token0 == 0 or token1 == 0 or token0 == token1:
		return _fail("The native seat host did not produce two distinct seat tokens.")

	var controllers: Array = [Controller.new(), Controller.new()]
	for seat in range(2):
		if not bool(controllers[seat].attach(duel, seat)):
			return _fail("DuelController refused the real extension for seat %d: %s" % [seat, controllers[seat].message])

	var answered := [0, 0]
	var viewed := [0, 0]
	var unsupported_message := ""
	var ended := false
	var idle_steps := 0
	for step in range(PROMPT_BUDGET * 3):
		var submitted_this_step := false
		for seat in range(2):
			var controller = controllers[seat]
			if controller.state == Controller.STATE_UNSUPPORTED:
				unsupported_message = controller.message
				break
			if controller.state == Controller.STATE_ENDED:
				ended = true
				break
			if controller.state == Controller.STATE_ERROR:
				return _fail("Seat %d controller error in the real duel: %s" % [seat, controller.message])
			var view: Dictionary = controller.poll()
			viewed[seat] += 1
			if int(view.get("seat", -1)) != seat:
				return _fail("The UI state for seat %d was returned as seat %d." % [seat, int(view.get("seat", -1))])
			if _contains_private_ui_data(view):
				return _fail("Seat %d UI state exposed raw bytes or internal card/zone references." % seat)

			match str(view.get("state", "")):
				Controller.STATE_AWAITING_CHOICE:
					if int(view.get("player", -1)) != seat:
						return _fail("Seat %d received a prompt owned by player %d." % [seat, int(view.get("player", -1))])
					var prompt_id := int(view.get("prompt_id", 0))
					if prompt_id <= 0:
						return _fail("Seat %d prompt had no native prompt_id." % seat)
					var ids: Array = controller.option_ids()
					if ids.is_empty():
						return _fail("Seat %d prompt had no verified options." % seat)
					var option_id := str(ids[0])
					if str(view.get("prompt_kind", "")) == "select_card" and bool(view.get("prompt", {}).get("multi", false)):
						if ids.has("select_card:submit"):
							option_id = "select_card:submit"
						else:
							option_id = ""
							for candidate in view.get("options", []):
								if str(candidate.get("kind", "")) == "card" and not bool(candidate.get("selected", false)):
									option_id = str(candidate.get("id", ""))
									break
						if option_id.is_empty():
							return _fail("Seat %d multi-card selection had no unselected candidate or valid submit option." % seat)
					var choice: Dictionary = controller.choose(option_id, prompt_id)
					if not bool(choice.get("ok", false)):
						return _fail("Seat %d controller failed to handle its own offered option: %s" % [seat, str(choice.get("error", ""))])
					submitted_this_step = true
					if not bool(choice.get("toggled", false)):
						answered[seat] += 1
						# The host, not the UI controller, must refuse a replayed prompt ID.
						var replay_code := int(duel.call("seat_answer", seat, prompt_id, PackedByteArray([0])))
						if replay_code != SEAT_ALREADY_ANSWERED:
							return _fail("Native host did not refuse a replay for seat %d prompt %d (code %d)." % [seat, prompt_id, replay_code])
				Controller.STATE_UNSUPPORTED:
					var unsupported_options: Array = view.get("options", [])
					if not unsupported_options.is_empty():
						return _fail("Unsupported prompt exposed an action option to the UI.")
					unsupported_message = str(view.get("message", "Unsupported prompt"))
					break
				Controller.STATE_ENDED:
					ended = true
					break
				Controller.STATE_ERROR:
					return _fail("Seat %d returned an error state: %s" % [seat, str(view.get("message", ""))])
				_:
					pass
			if not unsupported_message.is_empty() or ended:
				break
		if not unsupported_message.is_empty() or ended:
			break
		if submitted_this_step:
			idle_steps = 0
		else:
			idle_steps += 1
			if idle_steps >= 8:
				break

	if answered[0] + answered[1] == 0:
		return _fail("The real extension never delivered a supported prompt to the DuelController.")
	print("REAL GDEXTENSION CONTROLLER: prompts=%d seat0_answers=%d seat1_answers=%d seat0_views=%d seat1_views=%d ended=%s" % [
		answered[0] + answered[1], answered[0], answered[1], viewed[0], viewed[1], str(ended)
	])
	if not unsupported_message.is_empty():
		print("CONTROLLER SAFELY STOPPED AT UNSUPPORTED PROMPT: ", unsupported_message)
	if ended:
		print("CONTROLLER REAL DUEL ENDED")
	print("DUEL CONTROLLER REAL GDEXTENSION TESTS PASSED")
	quit(0)

func _contains_private_ui_data(value: Variant) -> bool:
	if typeof(value) == TYPE_PACKED_BYTE_ARRAY:
		return true
	if value is Dictionary:
		for key in ["response_bytes", "response_index", "sequence", "position", "controller", "location"]:
			if value.has(key):
				return true
		for key in value:
			if _contains_private_ui_data(value[key]):
				return true
	elif value is Array:
		for item in value:
			if _contains_private_ui_data(item):
				return true
	return false

func _fail(reason: String) -> void:
	push_error("DUEL CONTROLLER REAL GDEXTENSION TEST FAILED: " + reason)
	quit(1)
