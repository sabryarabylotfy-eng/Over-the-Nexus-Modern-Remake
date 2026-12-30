class_name DuelFx
extends Control
## Plays duel effects one after another. It only draws; it never reads engine data.
## Events are dictionaries: {"type": ..., plus positions in this Control's space}.
##   summon{at}  activate{at}  attack{from,to}  destroy{at}
##   damage{seat,amount,at}  recover{seat,amount,at}

signal lp_changed(seat: int, value: int)
signal idle

@export var speed := 1.0
@export var shake_target: Control
var lp: Array[int] = [8000, 8000]
var _queue: Array[Dictionary] = []
var _busy := false
const REQUIRED := {"summon": ["at"], "activate": ["at"], "destroy": ["at"],
	"attack": ["from", "to"], "damage": ["seat", "amount", "at"], "recover": ["seat", "amount", "at"]}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## Returns false for an unknown or incomplete event, so a wiring bug is visible.
func play(event: Dictionary) -> bool:
	var type := String(event.get("type", ""))
	if not REQUIRED.has(type):
		return false
	for key: String in REQUIRED[type]:
		if not event.has(key):
			return false
	if event.has("seat") and not int(event.seat) in [0, 1]:
		return false
	_queue.append(event.duplicate())
	if not _busy:
		_drain()
	return true

func busy() -> bool:
	return _busy

func _drain() -> void:
	_busy = true
	while not _queue.is_empty():
		var e: Dictionary = _queue.pop_front()
		match String(e.type):
			"summon": await _ring(e.at, Color(0.45, 0.8, 1.0), 20.0, 110.0, 0.45)
			"activate": await _ring(e.at, Color(1.0, 0.8, 0.25), 90.0, 40.0, 0.35)
			"attack": await _attack(e.from, e.to)
			"destroy": await _shards(e.at)
			"damage": await _lp(int(e.seat), -absi(int(e.amount)), e.at)
			"recover": await _lp(int(e.seat), absi(int(e.amount)), e.at)
	_busy = false
	idle.emit()

func _tween(seconds: float) -> Tween:
	return create_tween().set_speed_scale(maxf(speed, 0.05)) if seconds > 0.0 else create_tween()

func _box(at: Vector2, box_size: Vector2, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.size = box_size
	r.pivot_offset = box_size / 2.0
	r.position = at - box_size / 2.0
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	return r

func _ring(at: Vector2, color: Color, start: float, end: float, seconds: float) -> void:
	var line := Line2D.new()
	line.width = 6.0
	line.default_color = color
	line.closed = true
	for i in 32:
		line.add_point(Vector2.from_angle(TAU * i / 32.0))
	line.position = at
	line.scale = Vector2.ONE * start
	line.width = 6.0 / start
	add_child(line)
	var t := _tween(seconds).set_parallel()
	t.tween_property(line, "scale", Vector2.ONE * end, seconds)
	t.tween_property(line, "width", 6.0 / end, seconds)
	t.tween_property(line, "modulate:a", 0.0, seconds)
	await t.finished
	line.queue_free()

## A bolt wide enough to read in a still: a pale glow, a bright core, four
## tenths of a second of travel and a fade over the last third of it.
func _attack(from: Vector2, to: Vector2) -> void:
	const TRAVEL := 0.40
	var bolt := Control.new()
	bolt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bolt.position = from
	bolt.rotation = (to - from).angle()
	add_child(bolt)
	# Two rounded strokes rather than two boxes: a glow and a core, so the bolt
	# has ends instead of corners and reads as a strike at any frame.
	for layer in [[34.0, Color(1.0, 0.86, 0.52, 0.5)], [13.0, Color(1.0, 0.99, 0.92)]]:
		var part := Line2D.new()
		part.width = layer[0]
		part.default_color = layer[1]
		part.antialiased = true
		part.begin_cap_mode = Line2D.LINE_CAP_ROUND
		part.end_cap_mode = Line2D.LINE_CAP_ROUND
		part.add_point(Vector2(-85, 0))
		part.add_point(Vector2(85, 0))
		bolt.add_child(part)
	var t := _tween(TRAVEL).set_parallel()
	t.tween_property(bolt, "position", to, TRAVEL).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_property(bolt, "modulate:a", 0.0, TRAVEL * 0.3).set_delay(TRAVEL * 0.7)
	await t.finished
	bolt.queue_free()
	_shake()
	await _ring(to, Color.WHITE, 12.0, 90.0, 0.28)

func _shards(at: Vector2) -> void:
	var t := _tween(0.4).set_parallel()
	var parts: Array[ColorRect] = []
	for i in 12:
		var p := _box(at, Vector2(14, 14), Color(0.9, 0.35, 0.3))
		parts.append(p)
		t.tween_property(p, "position", p.position + Vector2.from_angle(TAU * i / 12.0) * 90.0, 0.4)
		t.tween_property(p, "rotation", PI, 0.4)
		t.tween_property(p, "modulate:a", 0.0, 0.4)
	await t.finished
	for p in parts:
		p.queue_free()

func _lp(seat: int, delta: int, at: Vector2) -> void:
	var old := lp[seat]
	lp[seat] = maxi(old + delta, 0)
	var label := Label.new()
	label.text = "%+d" % delta
	label.add_theme_font_size_override("font_size", 46)
	label.add_theme_color_override("font_color", Color(1.0, 0.35, 0.3) if delta < 0 else Color(0.4, 1.0, 0.55))
	label.add_theme_constant_override("outline_size", 8)
	label.position = at - Vector2(50, 30)
	add_child(label)
	if delta < 0:
		_shake()
	var t := _tween(0.6).set_parallel()
	t.tween_method(func(v: float) -> void: lp_changed.emit(seat, roundi(v)), float(old), float(lp[seat]), 0.5)
	t.tween_property(label, "position:y", label.position.y - 60.0, 0.6)
	t.tween_property(label, "modulate:a", 0.0, 0.6).set_ease(Tween.EASE_IN)
	await t.finished
	lp_changed.emit(seat, lp[seat])
	label.queue_free()

func _shake() -> void:
	if shake_target == null:
		return
	var home: Vector2 = shake_target.get_meta("fx_home", shake_target.position)
	shake_target.set_meta("fx_home", home)
	var t := _tween(0.2)
	for x in [12.0, -9.0, 6.0, -3.0, 0.0]:
		t.tween_property(shake_target, "position", home + Vector2(x, 0), 0.04)
