extends Control
var fx := DuelFx.new()

func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var board := Control.new()
	board.size = Vector2(1280, 720)
	add_child(board)
	var cards := [Vector2(640, 500), Vector2(640, 220)]
	var labels: Array[Label] = []
	for seat in 2:
		var card := ColorRect.new()
		card.color = Color(0.2, 0.3, 0.5)
		card.size = Vector2(90, 130)
		card.position = cards[seat] - card.size / 2.0
		board.add_child(card)
		var l := Label.new()
		l.position = Vector2(40, 640 - seat * 600)
		l.add_theme_font_size_override("font_size", 32)
		l.text = "%s  8000" % ["YOU", "RIVAL"][seat]
		board.add_child(l)
		labels.append(l)
	fx.set_anchors_preset(PRESET_FULL_RECT)
	fx.shake_target = board
	add_child(fx)
	fx.lp_changed.connect(func(seat: int, v: int) -> void: labels[seat].text = "%s  %d" % [["YOU", "RIVAL"][seat], v])
	var button := Button.new()
	button.text = "PLAY EFFECTS"
	button.position = Vector2(1040, 340)
	button.pressed.connect(run)
	add_child(button)

func run() -> void:
	if fx.busy():
		return
	var me := Vector2(640, 500)
	var rival := Vector2(640, 220)
	fx.play({"type": "summon", "at": me})
	fx.play({"type": "activate", "at": me})
	fx.play({"type": "attack", "from": me, "to": rival})
	fx.play({"type": "destroy", "at": rival})
	fx.play({"type": "damage", "seat": 1, "amount": 1800, "at": rival})
	fx.play({"type": "recover", "seat": 0, "amount": 500, "at": me})
