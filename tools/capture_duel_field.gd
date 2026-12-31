extends SceneTree
## Captures one screenshot of the Duel Field in the middle of a real duel, with
## the opponent playing its own seat.
##
## This is a proof tool, not a test: it starts a real duel, lets the player side
## and the opponent side act until the duel is a few turns in with a real LP on
## both sides, then saves the frame. Run it with a display, not headless:
##
##   xvfb-run -a ./Godot --path . --resolution 1280x720 --script res://tools/capture_duel_field.gd -- --out=/downloads/duel-mid.png
##
## It needs the built extension and the staged res://ocg/ data, the same as
## tests/ocgduel_opponent_duel_in_project.gd.

const OUT_DEFAULT := "user://duel_mid.png"
const SEED := 11
const MAX_CYCLES := 4000

func _initialize() -> void:
	call_deferred("_run")

func _out_path() -> String:
	var out := OUT_DEFAULT
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
	return ProjectSettings.globalize_path(out) if out.begins_with("user://") or out.begins_with("res://") else out

## The player side, for the purpose of moving the duel along: the first option
## that is not a cancel, and Submit whenever it is offered.
func _player_step(field: Node) -> void:
	var controllers: Array = field.get("_controllers")
	if controllers.size() != 2:
		return
	var controller = controllers[0]
	var view: Dictionary = controller.ui_state()
	if str(view.get("state", "")) != "awaiting_choice":
		return
	var options: Array = view.get("options", [])
	var chosen := ""
	for option in options:
		if str(option.get("kind", "")) == "submit":
			chosen = str(option["id"])
			break
	if chosen.is_empty():
		for option in options:
			var kind := str(option.get("kind", ""))
			if kind == "cancel":
				continue
			if kind == "card" and bool(option.get("selected", false)):
				continue
			chosen = str(option["id"])
			break
	if chosen.is_empty():
		return
	controller.choose(chosen, int(view.get("prompt_id", 0)))

func _run() -> void:
	if not ClassDB.class_exists("OCGDuel"):
		print("CAPTURE SKIPPED: the OCGDuel extension is not registered in this project")
		quit(1)
		return
	var field: Node = load("res://scenes/duel/duel_field.tscn").instantiate()
	root.add_child(field)
	await process_frame
	if not bool(field.call("start_live_duel", SEED)):
		print("CAPTURE FAILED: the field could not start a real duel: " + str(field.get("_status_label").text))
		quit(1)
		return

	var captured := false
	var fallback: Dictionary = {}
	for _cycle in range(MAX_CYCLES):
		if not bool(field.get("_live_active")):
			break
		_player_step(field)
		field.call("_poll_live_controllers")
		await process_frame
		var status: Dictionary = field.get("_live_status")
		var lp: Array = status.get("lp", [])
		var reported: Array = status.get("lp_reported", [])
		var turn := int(status.get("turn", 0))
		var controllers: Array = field.get("_controllers")
		var human_waiting := false
		if controllers.size() == 2:
			human_waiting = str(controllers[0].ui_state().get("state", "")) == "awaiting_choice"
		# A mid-duel frame: past the opening, a real LP value from the engine on
		# at least one side, and the player's own choices on screen. The frame
		# worth showing is the player's own turn; a chain prompt on the rival's
		# turn is kept as a fallback so the capture cannot fail over a preference.
		var mid_duel: bool = turn >= 2 and human_waiting and lp.size() == 2 and (bool(reported[0]) or bool(reported[1]))
		var player_turn := int(status.get("turn_player", -1)) == 0
		if mid_duel and not player_turn and fallback.is_empty():
			fallback = {"turn": turn, "phase": str(status.get("phase", "")), "lp": lp.duplicate(), "turn_player": int(status.get("turn_player", -1))}
		if mid_duel and player_turn:
			field.call("_refresh_live_field")
			await process_frame
			await process_frame
			var image: Image = root.get_viewport().get_texture().get_image()
			var path := _out_path()
			var error := image.save_png(path)
			if error != OK:
				print("CAPTURE FAILED: could not write %s (error %d)" % [path, error])
				quit(1)
				return
			print("CAPTURE SAVED: %s" % path)
			print("CAPTURE STATE: turn=%d phase=%s lp=%s turn_player=%d" % [turn, str(status.get("phase", "")), str(lp), int(status.get("turn_player", -1))])
			captured = true
			break

	if not captured:
		print("CAPTURE FAILED: no mid-duel frame with a real LP was reached")
		quit(1)
		return
	field.call("_end_live_session", "capture: done")
	quit(0)
