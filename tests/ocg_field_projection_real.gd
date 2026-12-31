extends SceneTree
## Real-path proof for the Duel Field projection.
##
## The other projection test drives a FakeDuel, which proves the projection's
## own logic but not that a real native seat_query_location() response feeds it.
## This one opens a real duel through the OCGDuel extension inside the main game
## project, drives it with the real DuelController until the opponent actually
## has a face-down field card, then snapshots both seats through the projection
## and asserts what the board would show.
##
## Run:      godot --headless --path . --script res://tests/ocg_field_projection_real.gd -- --seed=11
## Self-test: godot --headless --path . --script res://tests/ocg_field_projection_real.gd -- --self-check
##            (runs the assertions against synthetic snapshots, no extension needed)

const FieldProjectionScript = preload("res://scripts/ocg_field_projection.gd")
const Controller = preload("res://scripts/duel_controller.gd")

const DECK := [46986414,46986414,46986414,46986414,46986414, 55144522,55144522,55144522, 83764718,83764718, 26202165,26202165,26202165, 54652250,54652250, 89631139,89631139,89631139,89631139,89631139, 46986414,46986414,46986414,46986414,46986414, 55144522,55144522, 26202165,26202165,26202165, 54652250,54652250,54652250, 89631139,89631139,89631139, 46986414,46986414,46986414, 55144522,55144522,55144522]

## How many prompt/answer rounds the driver may take before it gives up on
## producing a face-down opponent field card. Generous on purpose: the opening
## turns are where monsters get set, and a cap that is too low turns a real
## failure into a timeout.
const MAX_STEPS := 400

var _seed := 11
var _self_check := false

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			_seed = int(arg.trim_prefix("--seed="))
		elif arg == "--self-check":
			_self_check = true
	call_deferred("_run")

func _run() -> void:
	if _self_check:
		_run_self_check()
		return
	_run_real()

# ---------------------------------------------------------------- assertions

## Everything the board would be wrong about, as a list of sentences. An empty
## list means the snapshot is safe to draw.
func assert_snapshot(state: Dictionary) -> Array[String]:
	var failures: Array[String] = []
	if not state.has("player") or not state.has("rival"):
		failures.append("the snapshot is missing a side")
		return failures
	var player: Dictionary = state["player"]
	var rival: Dictionary = state["rival"]

	var own_total := int(player.get("hand_count", 0))
	if own_total <= 0:
		failures.append("the owner seat has no cards in hand, so the identity check never ran")
	var own_identified := 0
	for code in player.get("hand", []):
		if int(code) > 0:
			own_identified += 1
	if own_identified != own_total:
		failures.append("only %d of %d own hand cards carry an identity" % [own_identified, own_total])

	if int(rival.get("hand_count", 0)) <= 0:
		failures.append("the opponent seat has no cards in hand, so the hand redaction check never ran")
	for code in rival.get("hand", []):
		if int(code) > 0:
			failures.append("an opponent hand card was identified (code %d)" % int(code))
			break

	if int(player.get("deck", 0)) <= 0:
		failures.append("the owner deck was not counted")
	if int(rival.get("deck", 0)) <= 0:
		failures.append("the opponent deck was not counted")

	# The projection names a card's identity "id" (see _card_entry). Reading
	# "code" here was a bug that made this check unable to fail, so the key
	# matters as much as the comparison.
	var face_down_seen := 0
	var zones: Dictionary = rival.get("zones", {})
	for key in zones.keys():
		var entry: Dictionary = zones[key]
		if not bool(entry.get("face_down", false)):
			continue
		face_down_seen += 1
		if int(entry.get("id", 0)) > 0:
			failures.append("a face-down opponent field card was identified in %s (id %d)" % [str(key), int(entry.get("id", 0))])
	if face_down_seen == 0:
		failures.append("the opponent had no face-down field card, so the field redaction check never ran")
	return failures

# ---------------------------------------------------------------- self-check

func _run_self_check() -> void:
	var clean := {
		"player": {"hand": [111, 222], "hand_count": 2, "deck": 35, "extra": 0, "grave_count": 0, "banished_count": 0, "zones": {}},
		"rival": {"hand": [0, 0], "hand_count": 2, "deck": 35, "extra": 0, "grave_count": 0, "banished_count": 0,
			"zones": {"monster0": {"id": 0, "face_down": true}}},
	}
	var leaked: Dictionary = clean.duplicate(true)
	leaked["rival"]["zones"]["monster0"]["id"] = 46986414

	var clean_failures := assert_snapshot(clean)
	var leaked_failures := assert_snapshot(leaked)
	print("SELF-CHECK CLEAN: %d failures" % clean_failures.size())
	for failure in clean_failures:
		print("  unexpected: ", failure)
	print("SELF-CHECK LEAK: %d failures" % leaked_failures.size())
	for failure in leaked_failures:
		print("  detected: ", failure)
	if clean_failures.is_empty() and leaked_failures.size() == 1:
		print("OCG FIELD PROJECTION SELF-CHECK PASSED")
		quit(0)
		return
	print("FAIL: the assertion did not discriminate a clean snapshot from a leaked one")
	quit(1)

# ---------------------------------------------------------------- real path

func _run_real() -> void:
	if not ClassDB.class_exists("OCGDuel"):
		print("FAIL: the OCGDuel extension class is not registered in the main project")
		quit(2)
		return
	var duel: Object = ClassDB.instantiate("OCGDuel")
	if not duel.open(_seed, ProjectSettings.globalize_path("res://ocg/scripts"), ProjectSettings.globalize_path("res://ocg/cards.bin")):
		print("FAIL: open failed: ", duel.last_error())
		quit(2)
		return
	var deck := PackedInt32Array(DECK)
	if not duel.add_deck(0, deck) or not duel.add_deck(1, deck):
		print("FAIL: deck rejected: ", duel.last_error())
		quit(2)
		return
	duel.start()
	if not duel.seat_open(_seed):
		print("FAIL: the seat host refused to open: ", duel.last_error())
		quit(2)
		return

	var projection = FieldProjectionScript.new()
	var seat0 = Controller.new()
	var seat1 = Controller.new()
	seat0.attach(duel, 0)
	seat1.attach(duel, 1)

	var state: Dictionary = {}
	var steps := 0
	var idle_rounds := 0
	for step in MAX_STEPS:
		steps = step
		var snapshot: Dictionary = projection.snapshot(duel, 0)
		if bool(snapshot.get("ok", false)):
			state = snapshot["state"]
			if _has_face_down_opponent_card(state):
				break
		var moved := false
		for controller in [seat0, seat1]:
			# The controller pumps the seat session one batch per poll and only
			# offers options once it holds a prompt, so a single poll can come
			# back empty on a healthy duel. Poll a few times before deciding
			# the seat has nothing to do.
			var ids: Array = []
			for _pump in 3:
				controller.poll()
				ids = controller.option_ids()
				if not ids.is_empty():
					break
			if ids.is_empty():
				continue
			# Prefer setting a monster face down. Taking the first option every
			# time summons face up, so the board never reaches the state this
			# test exists to check, and the assertion then fires on an empty set
			# rather than on a leak. Setting is a legal idle action whenever it
			# is offered, so preferring it does not need a special case.
			var choice: Dictionary = controller.choose(_preferred_option(ids), controller.current_prompt_id())
			if bool(choice.get("ok", false)):
				moved = true
		if not moved:
			idle_rounds += 1
			if idle_rounds >= 20:
				var s0: Dictionary = seat0.ui_state()
				var s1: Dictionary = seat1.ui_state()
				print("drive stopped after %d steps, %d idle rounds: seat0=%s (%s) seat1=%s (%s)" % [
					step, idle_rounds, str(s0.get("state", "")), str(s0.get("message", "")),
					str(s1.get("state", "")), str(s1.get("message", ""))])
				break
		else:
			idle_rounds = 0

	var final_snapshot: Dictionary = projection.snapshot(duel, 0)
	if not bool(final_snapshot.get("ok", false)):
		print("FAIL: the projection failed on a real duel: ", str(final_snapshot.get("error", "")))
		quit(2)
		return
	state = final_snapshot["state"]

	var failures := assert_snapshot(state)
	if failures.is_empty():
		print("OCG FIELD PROJECTION REAL-PATH TESTS PASSED (seed=%d, steps=%d)" % [_seed, steps])
		quit(0)
		return
	for failure in failures:
		print("FAIL: ", failure)
	quit(1)

## Set a monster face down when that is on offer, otherwise take the first
## action. Both seats use this, so whichever seat gets to set one does.
func _preferred_option(ids: Array) -> String:
	for wanted in ["set_monster", "set_spell_trap"]:
		for id in ids:
			if str(id).contains(wanted):
				return str(id)
	return str(ids[0])

func _has_face_down_opponent_card(state: Dictionary) -> bool:
	var zones: Dictionary = state.get("rival", {}).get("zones", {})
	for key in zones.keys():
		if bool(zones[key].get("face_down", false)):
			return true
	return false
