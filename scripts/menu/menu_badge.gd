extends Control
## Round key-hint badge with a centred letter.

var letter := "A"
var fill_color := Color.WHITE
var text_color := Color.BLACK
var badge_font: Font
var font_size := 22


func _draw() -> void:
	var r := minf(size.x, size.y) * 0.5
	draw_circle(Vector2(size.x * 0.5, size.y * 0.5), r, fill_color)
	if badge_font == null:
		return
	var ts := badge_font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var asc := badge_font.get_ascent(font_size)
	var desc := badge_font.get_descent(font_size)
	var x := (size.x - ts.x) * 0.5
	var y := (size.y - (asc + desc)) * 0.5 + asc
	# draw_string takes a baseline; get_ascent opens above it, so y is a baseline.
	draw_string(badge_font, Vector2(roundf(x), roundf(y)), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, text_color)
