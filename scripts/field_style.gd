class_name FieldStyle
extends RefCounted
## Original board art drawn in code: playmat, zone frames, zone icons, phase bar.

const GOLD := Color("ffc75a")

static func _at(q: PackedVector2Array, u: float, v: float) -> Vector2:
	return q[0].lerp(q[1], u).lerp(q[3].lerp(q[2], u), v)

static func _loop(c: CanvasItem, pts: PackedVector2Array, color: Color, width: float) -> void:
	var p := pts.duplicate()
	p.append(pts[0])
	c.draw_polyline(p, color, width, true)

static func _shape(c: CanvasItem, q: PackedVector2Array, pts: Array, color: Color, closed := true) -> void:
	# pts are offsets from the zone centre in zone units, so icons follow the perspective.
	var out := PackedVector2Array()
	for p: Vector2 in pts:
		out.append(_at(q, 0.5 + p.x, 0.5 + p.y))
	if closed:
		out.append(out[0])
	c.draw_polyline(out, color, 2.0, true)

static func zone(c: CanvasItem, q: PackedVector2Array, kind: String, color: Color) -> void:
	c.draw_polygon(q, PackedColorArray([Color(color, 0.03), Color(color, 0.03), Color(color, 0.17), Color(color, 0.17)]))
	_loop(c, q, Color(color, 0.16), 6.0)
	_loop(c, q, Color(color, 0.75), 1.5)
	for i in 4: # bright corner brackets
		c.draw_line(q[i], q[i].lerp(q[(i + 1) % 4], 0.18), color, 3.0, true)
		c.draw_line(q[i], q[i].lerp(q[(i + 3) % 4], 0.18), color, 3.0, true)
	icon(c, q, kind, Color(color, 0.42))

static func icon(c: CanvasItem, q: PackedVector2Array, kind: String, color: Color) -> void:
	var v := func(x: float, y: float) -> Vector2: return Vector2(x, y)
	match kind:
		"monster": # crossed blades
			_shape(c, q, [v.call(-0.2, -0.25), v.call(0.2, 0.22)], color, false)
			_shape(c, q, [v.call(0.2, -0.25), v.call(-0.2, 0.22)], color, false)
			_shape(c, q, [v.call(-0.22, 0.08), v.call(-0.06, 0.24)], color, false)
			_shape(c, q, [v.call(0.22, 0.08), v.call(0.06, 0.24)], color, false)
		"spell": # four-point spark
			_shape(c, q, [v.call(0, -0.3), v.call(0.05, -0.06), v.call(0.22, 0), v.call(0.05, 0.06), v.call(0, 0.3), v.call(-0.05, 0.06), v.call(-0.22, 0), v.call(-0.05, -0.06)], color)
		"grave":
			_shape(c, q, [v.call(-0.16, 0.25), v.call(-0.16, -0.12), v.call(-0.08, -0.26), v.call(0.08, -0.26), v.call(0.16, -0.12), v.call(0.16, 0.25)], color)
			_shape(c, q, [v.call(0, -0.14), v.call(0, 0.1)], color, false)
			_shape(c, q, [v.call(-0.08, -0.06), v.call(0.08, -0.06)], color, false)
		"deck", "extra":
			for i in 3:
				var o := (i - 1) * 0.11
				_shape(c, q, [v.call(0, -0.14 + o), v.call(0.22, o), v.call(0, 0.14 + o), v.call(-0.22, o)], color)
		"field": # compass
			_shape(c, q, [v.call(0, -0.3), v.call(0.2, 0), v.call(0, 0.3), v.call(-0.2, 0)], color)
			_shape(c, q, [v.call(-0.3, 0), v.call(0.3, 0)], color, false)
		"banished": # broken ring
			var arc: Array = []
			for i in 12:
				arc.append(Vector2.from_angle(TAU * i / 14.0) * Vector2(0.14, 0.3))
			_shape(c, q, arc, color, false)

static func board(c: CanvasItem, mat: PackedVector2Array) -> void:
	c.draw_polygon(mat, PackedColorArray([Color("1a0f24"), Color("1a0f24"), Color("0b2038"), Color("0b2038")]))
	_loop(c, mat, Color(GOLD, 0.15), 10.0)
	_loop(c, mat, GOLD, 2.0)
	var mid := _at(mat, 0.5, 0.485)
	for r in [34.0, 56.0]:
		c.draw_arc(mid, r, 0.0, TAU, 48, Color(GOLD, 0.16), 2.0, true)

static func phases(c: CanvasItem, mid: Vector2, font: Font, active: int) -> void:
	var names := ["DP", "SP", "M1", "BP", "M2", "EP"]
	c.draw_line(mid + Vector2(-250, 0), mid + Vector2(250, 0), Color(GOLD, 0.35), 2.0)
	for i in names.size():
		var at := mid + Vector2((i - 2.5) * 52.0, 0)
		var hex := PackedVector2Array()
		for k in 6:
			hex.append(at + Vector2.from_angle(TAU * k / 6.0) * Vector2(23, 17))
		c.draw_colored_polygon(hex, GOLD if i == active else Color("111a33"))
		_loop(c, hex, GOLD, 1.5)
		c.draw_string(font, at + Vector2(-20, 5), names[i], HORIZONTAL_ALIGNMENT_CENTER, 40, 13, Color("1a1020") if i == active else Color(1, 1, 1, 0.8))

static func button(b: Button, kind: String) -> void:
	for state in ["normal", "hover", "pressed"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("14213f") if state == "normal" else Color("24406e")
		box.border_color = GOLD if state != "normal" else Color(GOLD, 0.45)
		box.set_border_width_all(1)
		box.set_corner_radius_all(8)
		box.content_margin_left = 30.0
		b.add_theme_stylebox_override(state, box)
	b.add_theme_font_size_override("font_size", 13)
	b.draw.connect(func() -> void:
		var o := Vector2(16, b.size.y / 2.0)
		var lines: Array = {"New hand": [[-6, -8, 6, -8, 6, 8, -6, 8, -6, -8]],
			"Edit deck": [[-6, 7, 5, -7], [-6, 7, -2, 6]], "Back to town": [[-7, 0, 0, -7, 7, 0], [-5, 0, -5, 7, 5, 7, 5, 0]],
			"Speed": [[-7, -6, 0, 0, -7, 6], [0, -6, 7, 0, 0, 6]], "Skip": [[-6, -6, 3, 0, -6, 6], [6, -6, 6, 6]]}.get("Speed" if kind.begins_with("Speed") else kind, [])
		for line: Array in lines:
			var pts := PackedVector2Array()
			for i in range(0, line.size(), 2):
				pts.append(o + Vector2(line[i], line[i + 1]))
			b.draw_polyline(pts, GOLD, 2.0, true))
