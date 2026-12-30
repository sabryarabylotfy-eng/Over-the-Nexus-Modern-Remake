class_name DuelEffects
extends Control
## Claude's effects layer and sounds, wired to the duel field's own state.
##
## DuelFx draws and DuelSfx synthesises; neither knows what a duel is. This
## adapter is the only part that does. It compares the state the field is about
## to draw with the state it drew last and plays what changed, so a summon, a
## destroy, a damage and a recover each fire at the moment the state reports
## them. A real duel feeds the field through set_state(), which is why the wiring
## lives here rather than in a showcase scene.
##
## An attack is the one event a state dictionary cannot express: nothing in one
## says a monster swung. Whoever answers the attack option says so, through the
## field's announce_attack(), and the bolt flies from that zone to the rival's
## side.
##
## Nothing here awaits: set_state() is called once per duel step, so an effect
## that blocked would stall the duel behind an animation. DuelFx queues its own
## work and plays it in order.

const BIG_ATK := 2500

## The field this layer sits on. Set before the layer is added to the tree.
var field: Control = null
var fx := DuelFx.new()
var sfx := DuelSfx.new()
## What fired, in order, and the sound each one asked for. Read by the smoke
## test; empty means the layer stayed quiet.
var played: Array[String] = []
var sounds: Array[String] = []
## The last event played, with its positions. Read by the smoke tests, which
## check where an effect lands and not only that it fired.
var last_event: Dictionary = {}

func _exit_tree() -> void:
	sfx.stop()

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sfx)
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.shake_target = field.get("_cards_layer") if field != null else null
	add_child(fx)

## Plays what changed between two states. A first state is dealt, not played, so
## it only sets the life totals the damage tween starts from.
func observe(previous: Dictionary, next: Dictionary, reset := false) -> void:
	if reset:
		_sync_lp(next)
		return
	if previous.is_empty():
		_sync_lp(next)
		return
	_sync_lp(previous)
	_placed(previous, next)
	_cleared(previous, next)
	_life(previous, next)

## The bolt of a declared attack, from the attacking seat's zone to the other
## seat's side of the board.
func attack(zone: String, attacker_seat := 0) -> void:
	var from := _centre("%s/%s" % ["player" if attacker_seat == 0 else "rival", zone])
	_fire({"type": "attack", "from": from, "to": _seat_centre(1 - attacker_seat)}, "attack")

func _placed(previous: Dictionary, next: Dictionary) -> void:
	for seat: String in ["player", "rival"]:
		var before: Dictionary = previous.get(seat, {}).get("zones", {})
		var after: Dictionary = next.get(seat, {}).get("zones", {})
		for zone: String in after:
			if before.has(zone):
				continue
			var entry: Dictionary = after[zone]
			var at := _centre("%s/%s" % [seat, zone])
			if zone.begins_with("monster") and not bool(entry.get("face_down", false)):
				var big := _atk(int(entry.get("id", 0))) >= BIG_ATK
				_fire({"type": "summon", "at": at}, "big" if big else "summon")
			elif not bool(entry.get("face_down", false)):
				# A spell or trap turned face up: the same beat, a different ring.
				_fire({"type": "activate", "at": at}, "card")
			else:
				# A card set face down is deliberately quiet: the player is not
				# meant to read it from the sound.
				sfx.play("card")

func _cleared(previous: Dictionary, next: Dictionary) -> void:
	for seat: String in ["player", "rival"]:
		var before: Dictionary = previous.get(seat, {}).get("zones", {})
		var after: Dictionary = next.get(seat, {}).get("zones", {})
		for zone: String in before:
			if after.has(zone):
				continue
			_fire({"type": "destroy", "at": _centre("%s/%s" % [seat, zone])}, "damage")

func _life(previous: Dictionary, next: Dictionary) -> void:
	for seat: int in [0, 1]:
		var seat_name := "player" if seat == 0 else "rival"
		var was := int(previous.get(seat_name, {}).get("lp", 0))
		var now := int(next.get(seat_name, {}).get("lp", 0))
		if now == was:
			continue
		var at := _lp_point(seat)
		if now < was:
			_fire({"type": "damage", "seat": seat, "amount": was - now, "at": at}, "damage")
		else:
			_fire({"type": "recover", "seat": seat, "amount": now - was, "at": at}, "summon")

func _fire(event: Dictionary, sound: String) -> void:
	last_event = event
	played.append(String(event.get("type", "")))
	sounds.append(sound)
	sfx.play(sound)
	fx.play(event)

func _sync_lp(state: Dictionary) -> void:
	var player := int(state.get("player", {}).get("lp", 0))
	var rival := int(state.get("rival", {}).get("lp", 0))
	fx.lp.assign([player, rival])

func _atk(id: int) -> int:
	var library: Variant = field.get("library") if field != null else null
	if library == null:
		return 0
	return int(library.get_card(id).get("atk", 0))

func _centre(key: String) -> Vector2:
	if field == null:
		return size / 2.0
	var cells: Dictionary = field.zone_cells()
	if not cells.has(key):
		return size / 2.0
	var quad: PackedVector2Array = field.zone_quad(cells[key])
	return (quad[0] + quad[1] + quad[2] + quad[3]) / 4.0

## The rival's side of the board: where a declared attack lands.
func _seat_centre(seat: int) -> Vector2:
	return _centre("rival/monster2" if seat == 1 else "player/monster2")

## The seat's life total, so the number and the floating delta share a place.
func _lp_point(seat: int) -> Vector2:
	if field == null:
		return Vector2(size.x / 2.0, 130.0)
	var label: Control = field.get("_rival_lp" if seat == 1 else "_player_lp")
	if label == null:
		return Vector2(size.x / 2.0, 130.0 if seat == 1 else 660.0)
	var centre := label.get_global_rect().get_center() - field.get_global_rect().position
	# The number rises 60 px, so it starts on the board's side of the life total:
	# below the rival's line, above the player's. Anchored on the label itself it
	# climbs straight off the top of the screen and is never read.
	return centre + Vector2(-40.0, 90.0) if seat == 1 else centre + Vector2(-40.0, -70.0)
