extends SceneTree
## Throwaway capture: the effects layer on the real field, at the player's camera.
## The field is the shipped scene, fed through set_state() the way a duel feeds
## it, and the attack goes through the duel's own option path: a seat view, the
## controller's options, the seat layer's answer, then the board. Nothing here is
## a showcase scene of its own.

const OUT := "/downloads/duel-effects/"
const BLUE_EYES := 89631139
const SANGAN := 26202165
const REBORN := 83764718
const Controller = preload("res://scripts/duel_controller.gd")
const Source = preload("res://scripts/duel_seat_source.gd")
const Shape = preload("res://scripts/ocg_answer_shape.gd")

## The smallest seat-capable duel that offers a battle prompt with one attacker.
class FakeDuel:
	extends RefCounted
	var batches: Array[PackedByteArray] = []
	var responses: Array[PackedByteArray] = []
	var next_prompt_id := 300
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

func _initialize() -> void:
	call_deferred("_run")

func _settle(n: int = 8) -> void:
	for i in n:
		await process_frame

## Real time, not frames: under a virtual display the frame rate is not 60, so a
## tween of 0.4 s needs the clock rather than a count of frames.
func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _shot(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png(OUT + name + ".png")
	print("SHOT %s %dx%d" % [name, img.get_width(), img.get_height()])

## A battle prompt for seat 0 with one attacker in monster zone 0.
func _battle_frame() -> PackedByteArray:
	var body := PackedByteArray([0])
	body.append_array(PackedByteArray([0, 0, 0, 0]))
	body.append_array(PackedByteArray([1, 0, 0, 0]))
	var entry := PackedByteArray()
	entry.resize(8)
	entry.encode_u32(0, BLUE_EYES)
	entry.encode_u8(4, 0)
	entry.encode_u8(5, 4)
	entry.encode_u8(6, 0)
	entry.encode_u8(7, 1)
	body.append_array(entry)
	body.append_array(PackedByteArray([1, 0]))
	var payload := PackedByteArray([10])
	payload.append_array(body)
	var frame := PackedByteArray()
	frame.resize(4)
	frame.encode_u32(0, payload.size())
	frame.append_array(payload)
	return frame

func _board(player_zones: Dictionary, hand: Array, rival_lp: int, player_lp := 4000) -> Dictionary:
	return {
		"player": {"lp": player_lp, "hand": hand, "zones": player_zones, "deck": 30, "extra": 15},
		"rival": {"lp": rival_lp, "hand_count": 3, "zones": {}, "deck": 30, "extra": 15},
	}

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.size = Vector2i(1280, 720)
	await _settle(3)

	var field = load("res://scenes/duel/duel_field.tscn").instantiate()
	root.add_child(field)
	field.set_title("DUEL FIELD\nsummon and strike")
	field.set_info("Blue-Eyes in hand. Click it, then click it again.")
	await _settle(8)

	# The state before the summon: the card is still in the hand.
	field.set_state(_board({"spell0": {"id": REBORN, "face_down": true}}, [BLUE_EYES, SANGAN], 4000))
	await _settle(6)

	# The summon: Blue-Eyes arrives in the player's first monster zone.
	field.set_state(_board({"monster0": {"id": BLUE_EYES}, "spell0": {"id": REBORN, "face_down": true}}, [SANGAN], 4000))
	await _wait(0.22)
	await _shot("01_summon")
	await _wait(0.40)

	# The strike: the attack is declared by answering the controller's own battle
	# prompt, and then the rival's life points fall.
	var duel := FakeDuel.new()
	duel.batches.append(_battle_frame())
	var controller = Controller.new()
	controller.attach(duel, 0)
	var source = Source.new()
	source.controller = controller
	source.seat = 0
	source.available = true
	source.field = field
	source.poll()
	print("OPTIONS %s" % str(source.option_ids()))
	print("ANSWER %s" % str(source.answer("battle:attack:0")))
	await _wait(0.12)
	await _shot("02_attack_a")
	await _wait(0.10)
	await _shot("02_attack_b")
	await _wait(0.08)
	await _shot("02_attack_c")
	await _wait(0.08)
	await _shot("02_attack_d")

	# The damage beat queues behind the bolt, so the number appears once the
	# attack has finished: about 0.68 s after the state says the life total moved.
	# Let the bolt finish first, so the damage number is caught as it appears
	# instead of behind a queue that already spent half its fade.
	var effects_now = field.get("_effects")
	while effects_now.fx.busy():
		await process_frame
	field.set_state(_board({"monster0": {"id": BLUE_EYES}, "spell0": {"id": REBORN, "face_down": true}}, [SANGAN], 1000))
	await _wait(0.06)
	await _shot("03_damage_a")
	await _wait(0.10)
	await _shot("03_damage_b")
	await _wait(0.10)
	await _shot("03_damage_c")

	var effects = field.get("_effects")
	print("PLAYED %s" % str(effects.played))
	print("SOUNDS %s" % str(effects.sounds))
	quit(0)
