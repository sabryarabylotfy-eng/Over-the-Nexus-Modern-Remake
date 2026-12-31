extends SceneTree
## Renders the Duel Field with a hand-built board and saves a PNG.
##
## No native extension and no card data are needed: this uses the same
## set_state() path the field smoke test uses, so the layout can be checked in
## pixels - zone captions against the cards drawn in them, the turn strip
## against the rival's hand - without starting a duel.
##
##   xvfb-run -a ./Godot --path . --resolution 1280x720 --script res://tools/capture_field_layout.gd -- --out=/downloads/field-layout.png

const OUT_DEFAULT := "/tmp/field-layout.png"

func _initialize() -> void:
	call_deferred("_run")

func _out_path() -> String:
	var out := OUT_DEFAULT
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
	return out

func _run() -> void:
	var field: Node = load("res://scenes/duel/duel_field.tscn").instantiate()
	root.add_child(field)
	await process_frame
	# A mid-duel board: three player monsters (one in defence), one face-down
	# rival monster, a set spell, a grave pile and both LP values.
	field.call("set_state", {
		"player": {
			"lp": 6500,
			"hand": [46986414, 55144522, 83764718, 26202165, 54652250],
			"zones": {
				"monster0": {"id": 46986414, "face_down": false, "defense": false},
				"monster1": {"id": 89631139, "face_down": false, "defense": false},
				"monster2": {"id": 26202165, "face_down": false, "defense": true},
				"spell0": {"id": 55144522, "face_down": true, "defense": false},
				"grave": {"id": 83764718, "face_down": false, "defense": false},
			},
			"deck": 30,
			"extra": 15,
			"grave_count": 3,
		},
		"rival": {
			"lp": 4200,
			"hand_count": 5,
			"zones": {
				"monster0": {"id": 54652250, "face_down": true, "defense": true},
				"monster1": {"id": 89631139, "face_down": false, "defense": false},
				"spell1": {"id": 83764718, "face_down": true, "defense": false},
				"grave": {"id": 46986414, "face_down": false, "defense": false},
			},
			"deck": 31,
			"extra": 15,
			"grave_count": 2,
		},
	})
	# The live turn strip, set through the same status fields the live path uses.
	field.set("_live_status", {
		"lp": [6500, 4200],
		"lp_reported": [true, true],
		"turn": 2,
		"turn_player": 1,
		"phase": "battle start",
		"winner": -1,
		"ended": false,
	})
	field.call("_apply_status_labels")
	# A chain prompt on the opponent's turn, to check the panel's heading says
	# what is being asked rather than whose turn it is.
	field.set("_prompt_panel", field.get("_prompt_panel"))
	field.get("_prompt_panel").visible = true
	field.call("_show_human_prompt", {
		"state": "awaiting_choice",
		"prompt_id": 42,
		"prompt_kind": "chain",
		"message": "A verified chain prompt for seat 0 is awaiting a choice.",
		"options": [{"id": "chain:pass", "kind": "pass", "action_type": -1, "index": -1, "entry": {}}],
		"flags": {"forced": false, "spe_count": 1},
		"selection": [],
	})
	field.set("_mode_label", field.get("_mode_label"))
	await process_frame
	await process_frame
	var image: Image = root.get_viewport().get_texture().get_image()
	var path := _out_path()
	var error := image.save_png(path)
	if error != OK:
		print("LAYOUT CAPTURE FAILED: could not write %s (error %d)" % [path, error])
		quit(1)
		return
	print("LAYOUT CAPTURE SAVED: %s" % path)
	# The end-of-duel frame: the board is cleared and the result banner is what
	# the player is left with, so it is worth seeing in pixels too.
	field.set("_live_status", {
		"lp": [6500, 0],
		"lp_reported": [true, true],
		"turn": 9,
		"turn_player": 0,
		"phase": "end",
		"winner": 0,
		"ended": true,
	})
	field.call("_end_live_session", "The OCG engine reports that the duel has ended.")
	await process_frame
	await process_frame
	var end_image: Image = root.get_viewport().get_texture().get_image()
	var end_path := _out_path().replace(".png", "-result.png")
	var end_error := end_image.save_png(end_path)
	if end_error != OK:
		print("RESULT CAPTURE FAILED: could not write %s (error %d)" % [end_path, end_error])
		quit(1)
		return
	print("RESULT CAPTURE SAVED: %s" % end_path)
	quit(0)
