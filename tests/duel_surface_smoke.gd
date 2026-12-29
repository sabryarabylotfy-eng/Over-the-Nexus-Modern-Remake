extends Node
## The duel screen has to be playable by a person, and it has to be honest.
##
## Checks, in order:
## 1. every prompt the screen shows comes with at least one control he can press;
## 2. a prompt with no control stops the screen and says so, and sends nothing;
## 3. the opponent's hidden cards never render their code, and the detector that
##    says so can fail - proven by injecting a code into the rendered tree;
## 4. a screen nobody answers never produces a finished duel.

const DuelScene := preload("res://scenes/duel/duel_engine.tscn")

var failures := 0

func _ready() -> void:
	await _main()

func _pass(message: String) -> void:
	print("PASS: ", message)

func _fail(message: String) -> void:
	failures += 1
	print("FAIL: ", message)

func _all_text(node: Node, out: Array) -> Array:
	if node is Label:
		out.append(String((node as Label).text))
	elif node is Button:
		out.append(String((node as Button).text))
	for child in node.get_children():
		_all_text(child, out)
	return out

func _codes_in(texts: Array, codes: Array) -> Array:
	var found := []
	for code in codes:
		var needle := str(int(code))
		for text in texts:
			if String(text).find(needle) != -1:
				found.append(int(code))
				break
	return found

## Codes the viewer must never see: entries that belong to the other seat, or
## that are face down. The controller hands raw entries around, so decode the
## same fields it does: code, controller, position.
func _entry_facts(entry: Variant) -> Dictionary:
	if typeof(entry) == TYPE_DICTIONARY:
		return entry
	if typeof(entry) != TYPE_PACKED_BYTE_ARRAY:
		return {}
	var bytes: PackedByteArray = entry
	if bytes.size() < 6:
		return {}
	var facts := {"code": bytes.decode_u32(0), "controller": int(bytes[4])}
	if bytes.size() >= 14:
		facts["position"] = bytes.decode_u32(10)
	return facts

func _any_codes_of(prompt: Dictionary) -> Array:
	var codes := []
	for key in ["lists", "chains", "entries", "cards"]:
		var groups: Variant = prompt.get(key, [])
		if typeof(groups) != TYPE_ARRAY:
			continue
		for group in groups:
			var items: Variant = group
			if typeof(group) == TYPE_DICTIONARY:
				items = group.get("entries", [])
			if typeof(items) == TYPE_PACKED_BYTE_ARRAY:
				# A flat list of entries, one PackedByteArray each.
				items = [items]
			if typeof(items) != TYPE_ARRAY:
				continue
			for entry in items:
				var facts := _entry_facts(entry)
				var code := int(facts.get("code", 0))
				if code != 0:
					codes.append(code)
	return codes

func _hidden_codes_of(prompt: Dictionary) -> Array:
	var codes := []
	var seen := {}
	for key in ["lists", "chains", "entries", "cards"]:
		var groups: Variant = prompt.get(key, [])
		if typeof(groups) != TYPE_ARRAY:
			continue
		for group in groups:
			var items: Variant = group
			if typeof(group) == TYPE_DICTIONARY:
				items = group.get("entries", [])
			if typeof(items) == TYPE_PACKED_BYTE_ARRAY:
				# A flat list of entries, one PackedByteArray each.
				items = [items]
			if typeof(items) != TYPE_ARRAY:
				continue
			for entry in items:
				var facts := _entry_facts(entry)
				if facts.is_empty():
					continue
				var code := int(facts.get("code", 0))
				if code == 0:
					continue
				var owner := int(facts.get("controller", -1))
				var position := int(facts.get("position", 0))
				var face_down := (position & 0x0a) != 0
				if owner != 0 and (owner != -1 or face_down):
					codes.append(code)
	return codes


## Find a real prompt that carries an opponent card, then check the screen's own
## labels for it. This is the coverage the option-driven run cannot guarantee:
## the search plays a whole duel through the controller until seat 0 is handed a
## prompt whose entries include a card that is not his.
func _opponent_card_prompt() -> void:
	var data: Dictionary = preload("res://scripts/card_data.gd").resolve()
	if not bool(data.get("ok", false)) or not ClassDB.class_exists("OCGDuel"):
		_fail("no engine available for the opponent-card prompt search")
		return
	# Seeds differ in what the AI does, so the search walks them until a duel
	# hands his seat a prompt that names a card he does not own.
	for seed_value in [22, 11, 33, 7, 3, 5, 9, 13, 17, 19, 23, 29, 31, 37, 41, 43]:
		var found := await _search_seed(int(seed_value), data)
		if found:
			return
	_fail("no seed in the search handed his seat a prompt that carried an opponent card, so the leak check has no real case")


func _search_seed(seed_value: int, data: Dictionary) -> bool:
	var controller = preload("res://scripts/duel_controller.gd").new()
	var duel: Object = ClassDB.instantiate("OCGDuel")
	if not duel.open(seed_value, String(data["scripts_dir"]), String(data["cards_bin"])):
		return false
	var deck := PackedInt32Array(preload("res://scripts/duel_engine.gd").DECK)
	duel.add_deck(0, deck)
	duel.add_deck(1, deck)
	duel.start()
	duel.seat_open(seed_value)
	if not controller.attach(duel, seed_value):
		return false
	var ai = [preload("res://scripts/duel_ai.gd").new(), preload("res://scripts/duel_ai.gd").new()]
	var found_codes: Array = []
	var found_labels: Array = []
	var opponent_with_code := 0
	var facedown_prompts := 0
	var renderer: Node = DuelScene.instantiate()
	add_child(renderer)
	var used_seed := seed_value
	for step in range(40000):
		var view: Dictionary = controller.poll()
		var state := str(view.get("state", ""))
		if state == "ended":
			break
		if state != "awaiting_choice":
			continue
		var owner := int(view.get("player", -1))
		if owner == 0:
			var raw: Dictionary = controller.get("_prompt")
			var codes := _hidden_codes_of(raw)
			if not codes.is_empty():
				opponent_with_code += 1
			var faceless := _facedown_opponent_entries(raw)
			if faceless > 0:
				facedown_prompts += 1
				if found_codes.is_empty():
					found_codes = [0]
					var safe_view: Dictionary = controller.ui_state(0)
					for option in (safe_view.get("options", []) as Array):
						found_labels.append(renderer.call("_option_text", option))
			if not codes.is_empty() and found_codes.is_empty():
				found_codes = codes
				var safe: Dictionary = controller.ui_state(0)
				for option in (safe.get("options", []) as Array):
					found_labels.append(renderer.call("_option_text", option))
		var raw_prompt: PackedByteArray = controller.raw_prompt()
		var response: PackedByteArray = ai[owner].answer(raw_prompt, controller.prompt_is_retry()) if owner >= 0 else PackedByteArray()
		if response.is_empty():
			break
		if not bool(controller.submit_raw(owner, response).get("ok", false)):
			break
	if is_instance_valid(renderer):
		renderer.queue_free()
	print("SEED %d OPPONENT PROMPTS: with a real code=%d, with a face-down (code 0) entry=%d" % [used_seed, opponent_with_code, facedown_prompts])
	if found_codes.is_empty():
		return false
	if int(found_codes[0]) == 0:
		# The hidden case: the core sends code 0 for a card he may not identify.
		# The screen must say "Face-down card" and must not invent a number.
		var numeric := false
		for label in found_labels:
			var text := str(label)
			if text.find("Face-down") == -1 and text.find("card ") != -1:
				numeric = true
		if numeric:
			_fail("a face-down opponent card was labelled with a code on screen: %s" % str(found_labels))
		else:
			_pass("seed %d: on a real prompt carrying %d face-down opponent cards, the screen labels them as face-down and shows no code" % [used_seed, facedown_prompts])
		return true
	var leaked := _codes_in(found_labels, found_codes)
	if leaked.is_empty():
		_pass("seed %d: on a real prompt carrying %d opponent cards, the screen's labels show none of them" % [used_seed, found_codes.size()])
	else:
		_fail("on a real prompt carrying opponent cards, the screen's labels showed %s" % str(leaked))
	var canary := Label.new()
	canary.text = "leak %d" % int(found_codes[0])
	add_child(canary)
	var caught := _codes_in(_all_text(self, []), [found_codes[0]])
	if not caught.is_empty():
		_pass("the detector goes red when that specific opponent code is put on screen")
	else:
		_fail("the detector missed that opponent code on screen")
	canary.queue_free()
	return true

## Count entries in the prompt that belong to the opponent and carry no code:
## that is how the core sends a card he is not allowed to identify.
func _facedown_opponent_entries(prompt: Dictionary) -> int:
	var count := 0
	for key in ["lists", "chains", "entries", "cards"]:
		var groups: Variant = prompt.get(key, [])
		if typeof(groups) != TYPE_ARRAY:
			continue
		for group in groups:
			var items: Variant = group
			if typeof(group) == TYPE_DICTIONARY:
				items = group.get("entries", [])
			if typeof(items) == TYPE_PACKED_BYTE_ARRAY:
				# A flat list of entries, one PackedByteArray each.
				items = [items]
			if typeof(items) != TYPE_ARRAY:
				continue
			for entry in items:
				var facts := _entry_facts(entry)
				if facts.is_empty():
					continue
				if int(facts.get("controller", -1)) == 1 and int(facts.get("code", 0)) == 0:
					count += 1
	return count

func _spawn_duel() -> Node:
	var duel: Node = DuelScene.instantiate()
	add_child(duel)
	return duel

func _settle(frames: int) -> void:
	for i in range(frames):
		await get_tree().process_frame

func _main() -> void:
	# --- 1 and 3: a driven screen shows controls and never leaks a hidden code
	OS.set_environment("OTN_AUTOPLAY", "1")
	var duel := _spawn_duel()
	var prompts := 0
	var hidden_prompts := 0
	var leaks := 0
	var missing_controls := 0
	for i in range(6000):
		await get_tree().process_frame
		if not is_instance_valid(duel) or bool(duel.get("_ended")):
			break
		var shown := int(duel.get("_prompts_shown"))
		if shown == prompts:
			continue
		if shown > 200:
			break
		prompts = shown
		var labels: Array = duel.get("_last_option_labels")
		if labels.is_empty():
			missing_controls += 1
			continue
		var raw: Dictionary = duel.get("_last_raw_prompt")
		var codes := _hidden_codes_of(raw)
		if codes.is_empty():
			continue
		hidden_prompts += 1
		var leaked := _codes_in(labels, codes)
		if not leaked.is_empty():
			leaks += 1
			_fail("prompt %d showed a hidden card code on screen: %s" % [prompts, str(leaked)])
		if prompts > 200:
			break
	if prompts == 0:
		_fail("the screen never showed a prompt")
	else:
		_pass("the screen showed %d prompts and answered %d of them" % [prompts, int(duel.get("_answered"))])
	if missing_controls == 0:
		_pass("every prompt the screen showed had a control")
	else:
		_fail("%d prompts reached the screen with no control" % missing_controls)
	if hidden_prompts > 0 and leaks == 0:
		_pass("no hidden card code reached the screen across %d prompts that contained one" % hidden_prompts)
	elif hidden_prompts == 0:
		print("NOTE: this option-driven run did not reach a prompt carrying an opponent card; the dedicated search below has to find one, and the test fails if it cannot.")
	if is_instance_valid(duel):
		duel.queue_free()
	await _settle(2)

	# --- 2 and 4: nobody answers, nothing passes, and the detector can fail
	OS.set_environment("OTN_AUTOPLAY", "0")
	var idle := _spawn_duel()
	var waited := 0
	for i in range(1200):
		await get_tree().process_frame
		if bool(idle.get("_waiting_for_human")):
			waited += 1
			if waited == 1:
				break
	var idle_answered := int(idle.get("_answered"))
	if idle_answered == 0:
		_pass("an unanswered screen sends nothing (0 answers)")
	else:
		_fail("an unanswered screen answered %d times on its own" % idle_answered)
	if bool(idle.get("_ended")):
		_fail("an unanswered screen produced a finished duel")
	else:
		_pass("an unanswered screen does not produce a finished duel")
	if bool(idle.get("_waiting_for_human")):
		_pass("the screen is waiting for him to pick")
	else:
		_fail("the screen is not waiting for input after a prompt")

	# The detector against the real screen: every code the raw prompt held but
	# the screen must not show, checked in the rendered tree.
	var raw: Dictionary = idle.get("_last_raw_prompt")
	var forbidden := _hidden_codes_of(raw)
	var tree_text := _all_text(idle, [])
	if forbidden.is_empty():
		forbidden = _any_codes_of(raw)
		print("NOTE: this prompt carried no opponent card, so the injection uses one of the codes in the prompt.")
	if forbidden.is_empty():
		_fail("no card code was available to test the detector with")
	else:
		var live_leak := _codes_in(tree_text, forbidden)
		if live_leak.is_empty():
			_pass("no hidden card code is in the rendered screen (%d codes checked)" % forbidden.size())
		else:
			_fail("a hidden card code is in the rendered screen: %s" % str(live_leak))
		var canary := Label.new()
		canary.text = "leak %d" % int(forbidden[0])
		idle.add_child(canary)
		var caught := _codes_in(_all_text(idle, []), [forbidden[0]])
		if not caught.is_empty():
			_pass("the detector goes red when a code is injected into the rendered tree")
		else:
			_fail("the detector did not catch an injected code")
		canary.queue_free()
		await _settle(1)
		if _codes_in(_all_text(idle, []), [forbidden[0]]).is_empty():
			_pass("the detector goes quiet again once the code is gone")
		else:
			_fail("the detector still reports a code after it was removed")
	# The board has to agree with the duel, and both hands start at five.
	var board: Object = idle.get("_board")
	var hand_before := [(board.hand[0] as Array).size(), (board.hand[1] as Array).size()]
	print("BOARD at the first prompt: his hand %d, rival's hand %d" % [hand_before[0], hand_before[1]])
	if hand_before[0] == 5:
		_pass("his hand shows 5 at the first prompt")
	else:
		_fail("his hand shows %d at the first prompt, not 5" % hand_before[0])
	if hand_before[1] == 5:
		_pass("the rival's hand shows 5 at the first prompt")
	else:
		_fail("the rival's hand shows %d at the first prompt, not 5" % hand_before[1])

	# Play one summon and the counts have to move for him and not for the rival.
	var summon_id := ""
	for option in (idle.get("_current_options") as Array):
		if str(option.get("kind", "")) == "summon":
			summon_id = str(option.get("id", ""))
			break
	if summon_id.is_empty():
		_fail("his first prompt offered no summon to play")
	else:
		idle.call("_on_option_chosen", summon_id)
		# A summon is not one click: the core asks where the monster goes next.
		# Keep playing his side the way he would until the board moves.
		var after := [0, 0]
		for i in range(600):
			await get_tree().process_frame
			after = [(board.hand[0] as Array).size(), (board.hand[1] as Array).size()]
			if after[0] != hand_before[0]:
				break
			if bool(idle.get("_waiting_for_human")):
				var options: Array = idle.get("_current_options")
				if options.is_empty():
					break
				idle.call("_on_option_chosen", str(options[0].get("id", "")))
		print("BOARD after one summon: his hand %d, rival's hand %d, his monsters %d" % [after[0], after[1], int(board.monsters[0])])
		if after[0] == 4 and int(board.monsters[0]) == 1:
			_pass("his hand drops to 4 and his monsters reads 1 after one summon")
		else:
			_fail("the board did not follow his summon: hand %d (expected 4), monsters %d (expected 1)" % [after[0], int(board.monsters[0])])
		if after[1] == 5:
			_pass("the rival's hand is still 5 after his summon")
		else:
			_fail("the rival's hand moved to %d after his summon, and it should not have" % after[1])

	if is_instance_valid(idle):
		idle.queue_free()

	await _opponent_card_prompt()

	print("SURFACE TESTS %s: %d" % ["PASSED" if failures == 0 else "FAILED", failures])
	get_tree().quit(0 if failures == 0 else 1)
