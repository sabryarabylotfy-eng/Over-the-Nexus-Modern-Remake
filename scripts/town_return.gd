extends CanvasLayer
## The town's half of the Crash Town loop: put the player back where they were,
## say how the last duel ended, and say what an unfinished duel means.
##
## It reads state and draws text. It never starts a duel: that is the NPC's job,
## so there is one place where a duel can begin.

const BANNER_SECONDS := 9.0

const OUTCOME_WIN := "win"
const OUTCOME_LOSS := "loss"
const OUTCOME_DRAW := "draw"

var _banner: Label
var _notice: Label
var _banner_left := 0.0

func _ready() -> void:
	layer = 16
	_build_ui()
	# Deferred so the player and the NPCs have finished entering the tree.
	call_deferred("_apply_town_state")

func _build_ui() -> void:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	_banner = Label.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_left = -320
	_banner.offset_top = 96
	_banner.offset_right = 320
	_banner.offset_bottom = 148
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_font_size_override("font_size", 28)
	_banner.add_theme_color_override("font_outline_color", Color(0.06, 0.06, 0.08, 0.9))
	_banner.add_theme_constant_override("outline_size", 6)
	_banner.visible = false
	root.add_child(_banner)

	_notice = Label.new()
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_notice.offset_left = -420
	_notice.offset_top = -128
	_notice.offset_right = 420
	_notice.offset_bottom = -64
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.add_theme_font_size_override("font_size", 18)
	_notice.add_theme_color_override("font_outline_color", Color(0.06, 0.06, 0.08, 0.9))
	_notice.add_theme_constant_override("outline_size", 5)
	_notice.visible = false
	root.add_child(_notice)

func _process(delta: float) -> void:
	if _banner_left <= 0.0:
		return
	_banner_left -= delta
	if _banner_left <= 0.0:
		_banner.visible = false

## Applies the position the loop kept for the player, then says what happened.
func _apply_town_state() -> void:
	var loop := get_node_or_null("/root/CrashTownLoop")
	if loop == null:
		return
	_apply_anchor(loop.call("take_town_anchor"))
	_show_result(loop.call("take_result_notice"))
	_show_pending(loop)
	var refusal := String(loop.get("last_refusal"))
	if not refusal.is_empty():
		_show_notice(refusal)

func _apply_anchor(anchor: Dictionary) -> void:
	if anchor.is_empty():
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var position: Variant = anchor.get("position", null)
	if typeof(position) != TYPE_VECTOR3:
		return
	player.global_position = position
	player.rotation.y = float(anchor.get("rotation_y", player.rotation.y))
	# A player returned mid-step keeps the step otherwise, and slides out of the
	# spot the save recorded.
	if player is CharacterBody3D:
		(player as CharacterBody3D).velocity = Vector3.ZERO

func _show_result(result: Dictionary) -> void:
	if result.is_empty():
		return
	var outcome := String(result.get("outcome", ""))
	var text := ""
	match outcome:
		OUTCOME_WIN:
			text = "YOU WON THE DUEL"
		OUTCOME_LOSS:
			text = "YOU LOST THE DUEL"
		OUTCOME_DRAW:
			text = "THE DUEL WAS A DRAW"
		_:
			return
	var challenger := _npc_name(String(result.get("npc_id", "")))
	if not challenger.is_empty():
		text = "%s  ·  %s" % [text, challenger]
	_banner.text = text
	_banner.visible = true
	_banner_left = BANNER_SECONDS

## An unfinished duel is not a lost one, but it also does not continue where it
## stopped. Say both, or the player will read a restart from turn one as a bug.
func _show_pending(loop: Node) -> void:
	var pending: Dictionary = loop.call("take_pending_duel")
	if pending.is_empty():
		return
	var challenger := _npc_name(String(pending.get("npc_id", "")))
	var text := "A duel is unfinished."
	if not challenger.is_empty():
		text = "A duel with %s is unfinished." % challenger
	_show_notice("%s  Talk to them again to start it over from the first turn." % text)

func _show_notice(text: String) -> void:
	_notice.text = text
	_notice.visible = true

func _npc_name(npc_id: String) -> String:
	if npc_id.is_empty():
		return ""
	var npc: Dictionary = ContentRegistry.get_npc(npc_id)
	if npc.is_empty():
		return ""
	return ContentRegistry.get_localized_text(String(npc.get("display_name_key", "")))
