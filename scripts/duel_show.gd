extends "res://scripts/duel_field.gd"
## Presentation showcase on the field preview. No duel rules run here:
## click a hand card to put it on the field, click it again to strike.
const BIG_ATK := 2500
var fx := DuelFx.new()
var sfx := DuelSfx.new()
var acting := false
var fast := false
var _mine: Array[CardFace] = []

func _ready() -> void:
	super()
	# The field now carries its own effects layer. The show drives its own one
	# explicitly, beat by beat, so the field's copy would fire the same events a
	# second time. Drop it and keep the show's.
	if _effects != null:
		_effects.queue_free()
		_effects = null
	add_child(sfx)
	fx.set_anchors_preset(PRESET_FULL_RECT)
	fx.shake_target = _cards_layer
	add_child(fx)
	fx.lp = [4000, 4000]
	fx.lp_changed.connect(func(seat: int, v: int) -> void:
		(_player_lp if seat == 0 else _rival_lp).text = "%s  %d LP" % [["YOU", "RIVAL"][seat], v])
	_button(Vector2(1164, 460), "Speed x1", _toggle_speed)
	_button(Vector2(1164, 512), "Skip", func() -> void: fx.speed = 30.0)

func set_state(next: Dictionary) -> void:
	_mine.clear()
	super(next)
	fx.lp = [4000, 4000]

func deal_preview() -> void:
	if not acting:
		super()

func _toggle_speed() -> void:
	fast = not fast
	fx.speed = 2.0 if fast else 1.0
	for child in get_children():
		if child is Button and child.text.begins_with("Speed"):
			child.text = "Speed x2" if fast else "Speed x1"

func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or acting:
		return
	for face in _mine:
		if face.get_global_rect().has_point(event.position):
			strike(face)
			return
	for child in _cards_layer.get_children():
		if child is CardFace and child.position.y >= BOTTOM_Y and child.get_global_rect().has_point(event.position):
			summon(child)
			return

func _center(face: Control) -> Vector2:
	return face.position + face.size / 2.0

## Waits for the queued effect, then restores the chosen speed after a Skip.
func _effect(event: Dictionary, sound: String) -> void:
	sfx.play(sound)
	fx.play(event)
	if fx.busy():
		await fx.idle

func _seconds(base: float) -> float:
	return base / fx.speed

func summon(face: CardFace) -> bool:
	if acting or _mine.size() >= 5 or face in _mine:
		return false
	acting = true
	var card: Dictionary = face.get("card") if face.get("card") is Dictionary else {}
	if int(card.get("type", 0)) & 0x1 == 0: # only monsters take a monster zone
		acting = false
		return false
	var quad := zone_quad(zone_cells()["player/monster%d" % _mine.size()])
	var at := (quad[0] + quad[1] + quad[2] + quad[3]) / 4.0
	var big := int(card.get("atk", 0)) >= BIG_ATK
	_mine.append(face)
	face.pivot_offset = face.size / 2.0
	face.move_to_front()
	sfx.play("card")
	var fly := create_tween().set_parallel()
	fly.tween_property(face, "position", at - face.size / 2.0, _seconds(0.35)).set_trans(Tween.TRANS_CUBIC)
	fly.tween_property(face, "scale", Vector2(0.05, 1.25), _seconds(0.35))
	await fly.finished
	var flip := create_tween()
	flip.tween_property(face, "scale", Vector2.ONE, _seconds(0.18)).set_trans(Tween.TRANS_BACK)
	await flip.finished
	# Settle into the zone's perspective.
	var mat := CardTilt.apply(face, quad, false, 0.0)
	var lay := create_tween()
	lay.tween_property(mat, "shader_parameter/amount", 1.0, _seconds(0.15))
	await lay.finished
	if big:
		await _zoom(at, 1.18)
	await _effect({"type": "summon", "at": at}, "big" if big else "summon")
	if big:
		await _zoom(at, 1.0)
	_done()
	return true

func strike(face: CardFace) -> bool:
	if acting or not face in _mine:
		return false
	acting = true
	var card: Dictionary = face.get("card") if face.get("card") is Dictionary else {}
	var power := maxi(int(card.get("atk", 0)), 0)
	# The middle of the rival's monster row, read from the board's own quads.
	# A stored point goes stale the moment the slab moves.
	var rival_quad := zone_quad(zone_cells()["rival/monster2"])
	var rival := (rival_quad[0] + rival_quad[1] + rival_quad[2] + rival_quad[3]) / 4.0
	if power >= BIG_ATK:
		await _zoom(rival, 1.15)
	await _effect({"type": "attack", "from": _center(face), "to": rival}, "attack")
	await _effect({"type": "damage", "seat": 1, "amount": power, "at": rival}, "damage")
	await _zoom(rival, 1.0)
	_done()
	return true

func _zoom(at: Vector2, amount: float) -> void:
	pivot_offset = at
	var t := create_tween()
	t.tween_property(self, "scale", Vector2.ONE * amount, _seconds(0.2))
	await t.finished

func _done() -> void:
	fx.speed = 2.0 if fast else 1.0
	acting = false
