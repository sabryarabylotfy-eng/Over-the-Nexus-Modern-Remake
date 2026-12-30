extends SceneTree
## Checks that a declared attack reaches the board through the duel's own option
## path, not through a call to the hook. A test that calls announce_attack proves
## the hook; this one answers a battle prompt the controller offered and then
## asks the board what it played, the same trap as a test that enters through
## _init and never runs.

const Controller = preload("res://scripts/duel_controller.gd")
const Source = preload("res://scripts/duel_seat_source.gd")
const Shape = preload("res://scripts/ocg_answer_shape.gd")

var failed := false

## The smallest seat-capable duel that offers a battle prompt with one attacker.
## Only the documented frame format is fabricated; nothing here is engine state.
class FakeDuel:
	extends RefCounted
	var batches: Array[PackedByteArray] = []
	var responses: Array[PackedByteArray] = []
	var next_prompt_id := 200
	var pending_prompt_id := 0
	var pending_prompt_seat := -1
	var pending_type := 0
	var pending_facts: Dictionary = {}

	func seat_view(seat: int) -> Dictionary:
		var batch: PackedByteArray = batches.pop_front() if not batches.is_empty() else PackedByteArray()
		var prompt_id := 0
		if batch.size() >= 6:
			var message_type := int(batch[4])
			if Shape.is_prompt_type(message_type):
				prompt_id = next_prompt_id
				next_prompt_id += 1
				pending_prompt_id = prompt_id
				pending_prompt_seat = int(batch[5])
				pending_type = message_type
				pending_facts = Shape.facts_from_body(message_type, batch.slice(5))
		return {"ok": true, "bytes": batch, "prompt_id": prompt_id, "is_retry": false, "seat": seat, "error": ""}

	func seat_answer(seat: int, prompt_id: int, data: PackedByteArray) -> int:
		if seat != pending_prompt_seat or prompt_id != pending_prompt_id:
			return 3
		var shape := Shape.validate(pending_type, pending_facts, data)
		if not bool(shape.get("ok", false)) or data.is_empty():
			return 1
		responses.append(data)
		pending_prompt_id = 0
		pending_prompt_seat = -1
		return 0

func check(ok: bool, what: String) -> void:
	if not ok:
		failed = true
		push_error(what)

func _initialize() -> void:
	call_deferred("_run")

func _finish() -> void:
	if not failed:
		print("DUEL ATTACK WIRING TESTS PASSED")
	quit(1 if failed else 0)

## A battle prompt for player 0 with one attacker in monster zone 2.
func _battle_frame() -> PackedByteArray:
	var body := PackedByteArray([0])                       # the prompt belongs to seat 0
	body.append_array(PackedByteArray([0, 0, 0, 0]))       # no activatable chains
	body.append_array(PackedByteArray([1, 0, 0, 0]))       # one attacker
	var entry := PackedByteArray()
	entry.resize(8)
	entry.encode_u32(0, 89631139)                          # Blue-Eyes
	entry.encode_u8(4, 0)                                  # controller
	entry.encode_u8(5, 4)                                  # location: monster zone
	entry.encode_u8(6, 2)                                  # sequence: monster2
	entry.encode_u8(7, 1)                                  # direct attackable
	body.append_array(entry)
	body.append_array(PackedByteArray([1, 0]))             # to_main2 = 1, to_end = 0
	var payload := PackedByteArray([10])                   # MSG_SELECT_BATTLE
	payload.append_array(body)
	var frame := PackedByteArray()
	frame.resize(4)
	frame.encode_u32(0, payload.size())
	frame.append_array(payload)
	return frame

func _run() -> void:
	var field = load("res://scenes/duel/duel_field.tscn").instantiate()
	field.set("deck_path", "user://tests/no_such_deck.json")
	root.add_child(field)
	await process_frame
	var effects: DuelEffects = field.get("_effects")
	check(effects != null, "The field has no effects layer.")
	if effects == null:
		return _finish()
	effects.fx.speed = 30.0
	var before := effects.played.size()

	# The real path: a seat view, the controller's own options, the seat layer's
	# own answer, and only then the board.
	var duel := FakeDuel.new()
	duel.batches.append(_battle_frame())
	var controller = Controller.new()
	check(bool(controller.attach(duel, 0)), "the controller refused the fake seat: %s" % str(controller.message))
	var source = Source.new()
	source.controller = controller
	source.seat = 0
	source.available = true
	source.field = field
	source.poll()
	check(source.phase == "awaiting_choice", "the battle prompt did not reach the seat layer: %s" % source.phase)
	var ids: Array = source.option_ids()
	check(ids.has("battle:attack:0"), "the controller did not offer the attack: %s" % str(ids))
	check(effects.played.size() == before, "the board played an effect before any attack was declared.")

	var answer: Dictionary = source.answer("battle:attack:0")
	check(bool(answer.get("ok", false)), "the attack answer was refused: %s" % str(answer.get("error", "")))
	check(duel.responses.size() == 1, "the attack never reached the seat host.")
	await process_frame
	check(effects.played.size() == before + 1 and effects.played.back() == "attack",
		"answering the attack option did not put an attack on the board: %s" % str(effects.played))
	check(effects.sounds.back() == "attack", "the wrong sound for the attack: %s" % str(effects.sounds))

	# The bolt leaves the zone the prompt named, not the middle of the screen.
	var cells: Dictionary = field.zone_cells()
	var quad: PackedVector2Array = field.zone_quad(cells["player/monster2"])
	var inside := Geometry2D.is_point_in_polygon(effects.last_event.get("from", Vector2.ZERO), quad)
	check(inside, "the bolt started at %s, outside the player's monster2 zone." % str(effects.last_event.get("from", Vector2.ZERO)))

	# A prompt that is not an attack must not fire one.
	var before_quiet := effects.played.size()
	duel.batches.append(_battle_frame())
	source.poll()
	var no_attack: Dictionary = source.answer("battle:to_main2:0")
	check(bool(no_attack.get("ok", false)), "the Main Phase 2 answer was refused.")
	await process_frame
	check(effects.played.size() == before_quiet, "an answer that was not an attack played an attack: %s" % str(effects.played))

	# A board with no seat attached must not be talked to.
	var detached = Source.new()
	detached.controller = controller
	detached.seat = 0
	detached.available = true
	duel.batches.append(_battle_frame())
	detached.poll()
	check(bool(detached.answer("battle:attack:0").get("ok", false)), "the detached seat could not answer.")
	await process_frame
	check(effects.played.size() == before_quiet, "a seat with no board still reached one: %s" % str(effects.played))

	effects.fx.speed = 60.0
	for i in 90:
		await process_frame
	field.free()
	await process_frame
	_finish()
