extends SceneTree
## Real-path proof for the Duel Field projection.
##
## The other projection test drives a FakeDuel, which proves the projection's
## own logic but not that a real native seat_query_location() response feeds it.
## This one opens a real duel through the OCGDuel extension inside the main game
## project, asks seat_query_location() for both seats, and asserts what the board
## would show: the owner sees its own hand identities, the opponent's hand comes
## through unidentified, both piles are counted, and any hidden opponent field
## card arrives with no code.
##
## Run: godot --headless --path . --script res://tests/ocg_field_projection_real.gd -- --seed=11

const FieldProjectionScript = preload("res://scripts/ocg_field_projection.gd")

const DECK := [46986414,46986414,46986414,46986414,46986414, 55144522,55144522,55144522, 83764718,83764718, 26202165,26202165,26202165, 54652250,54652250, 89631139,89631139,89631139,89631139,89631139, 46986414,46986414,46986414,46986414,46986414, 55144522,55144522, 26202165,26202165,26202165, 54652250,54652250,54652250, 89631139,89631139,89631139, 46986414,46986414,46986414, 55144522,55144522,55144522]

var _failures: Array[String] = []
var _seed := 11

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			_seed = int(arg.trim_prefix("--seed="))
	call_deferred("_run")

func _check(condition: bool, what: String) -> void:
	if not condition:
		_failures.append(what)

func _run() -> void:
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

	# The opening hands are dealt when the core first processes, so pump the
	# seat view until the board has cards rather than asserting on a pre-draw
	# state that would pass trivially.
	var projection = FieldProjectionScript.new()
	var snapshot: Dictionary = {}
	for _i in 8:
		duel.seat_view(0)
		snapshot = projection.snapshot(duel, 0)
		if not bool(snapshot.get("ok", false)):
			print("FAIL: the projection failed on a real duel: ", str(snapshot.get("error", "")))
			quit(2)
			return
		var probe: Dictionary = snapshot["state"]
		if int(probe["player"]["hand_count"]) > 0 and int(probe["rival"]["hand_count"]) > 0:
			break

	var state: Dictionary = snapshot["state"]
	_check(state.has("player") and state.has("rival"), "the snapshot has both sides")
	var player: Dictionary = state.get("player", {})
	var rival: Dictionary = state.get("rival", {})

	# The owner sees its own hand identities.
	_check(int(player.get("hand_count", 0)) > 0, "the owner seat has cards in hand")
	var own_codes := 0
	for code in player.get("hand", []):
		if int(code) > 0:
			own_codes += 1
	_check(own_codes == int(player.get("hand_count", 0)), "every own hand card carries its identity (%d of %d)" % [own_codes, int(player.get("hand_count", 0))])

	# The opponent's hand is counted but not identified.
	_check(int(rival.get("hand_count", 0)) > 0, "the opponent seat has cards in hand")
	var hidden_codes := 0
	for code in rival.get("hand", []):
		if int(code) > 0:
			hidden_codes += 1
	_check(hidden_codes == 0, "no opponent hand card is identified (%d leaked)" % hidden_codes)

	# Piles are counted from the same real queries.
	_check(int(player.get("deck", 0)) > 0, "the owner deck is counted")
	_check(int(rival.get("deck", 0)) > 0, "the opponent deck is counted")

	# Any opponent field card that is face down must arrive without a code.
	var hidden_zone_codes := 0
	var zones: Dictionary = rival.get("zones", {})
	for key in zones.keys():
		var entry: Dictionary = zones[key]
		if bool(entry.get("face_down", false)) and int(entry.get("code", 0)) > 0:
			hidden_zone_codes += 1
	_check(hidden_zone_codes == 0, "no face-down opponent field card is identified (%d leaked)" % hidden_zone_codes)

	if _failures.is_empty():
		print("OCG FIELD PROJECTION REAL-PATH TESTS PASSED (seed=%d, own_hand=%d, rival_hand=%d)" % [_seed, int(player.get("hand_count", 0)), int(rival.get("hand_count", 0))])
		quit(0)
		return
	for failure in _failures:
		print("FAIL: ", failure)
	quit(1)
