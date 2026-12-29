extends Node
const DuelScene := preload("res://scenes/duel/duel_engine.tscn")
const QaCapture = preload("res://scripts/qa_capture.gd")
func _ready() -> void:
	OS.set_environment("OTN_AUTOPLAY", "0")
	var duel: Node = DuelScene.instantiate()
	add_child(duel)
	for i in range(600):
		await get_tree().process_frame
		if bool(duel.get("_waiting_for_human")):
			break
	await get_tree().create_timer(0.4).timeout
	await QaCapture.shot(self, "surface_options")
	get_tree().quit(0)
