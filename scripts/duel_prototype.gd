extends Control
## Standalone card-first presentation prototype.
## Card identities come from the curated manifest; rules still belong to ocgcore.

var phases: Array[String] = ["DRAW", "STANDBY", "MAIN 1", "BATTLE", "MAIN 2", "END"]
var phase_index: int = 0
var turn_number: int = 1
var player_lp: int = 4000
var opponent_lp: int = 4000
var normal_summon_used: bool = false
var ace_available: bool = true

var _card_catalog := CardCatalog.new()
var _selected_card: Dictionary = {}
var _phase_label: Label
var _player_lp_label: Label
var _opponent_lp_label: Label
var _status_label: Label
var _player_monster_label: Label
var _opponent_monster_label: Label
var _ace_overlay: ColorRect
var _ace_title: Label
var _ace_description: Label

func _ready() -> void:
	if not _card_catalog.load_catalog():
		push_error("Duel prototype could not load the card identity catalog.")
	_build_ui()
	_refresh_ui()

func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)

	var heading := Label.new()
	heading.text = "OVER THE NEXUS  |  CARD DATA PROTOTYPE"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 25)
	column.add_child(heading)

	var phase_row := HBoxContainer.new()
	phase_row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(phase_row)
	_phase_label = Label.new()
	_phase_label.add_theme_font_size_override("font_size", 18)
	phase_row.add_child(_phase_label)

	var lp_row := HBoxContainer.new()
	lp_row.add_theme_constant_override("separation", 40)
	lp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(lp_row)
	_opponent_lp_label = _make_lp_label("RIVAL")
	lp_row.add_child(_opponent_lp_label)
	_player_lp_label = _make_lp_label("YOU")
	lp_row.add_child(_player_lp_label)

	var board := HBoxContainer.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.add_theme_constant_override("separation", 18)
	column.add_child(board)
	var opponent_zone := _make_duel_zone("RIVAL FIELD")
	board.add_child(opponent_zone)
	var center_zone := _make_duel_zone("DUEL STATUS")
	board.add_child(center_zone)
	var player_zone := _make_duel_zone("YOUR FIELD")
	board.add_child(player_zone)
	_opponent_monster_label = opponent_zone.get_node("ZoneContent/MonsterSlot/MonsterText") as Label
	_status_label = center_zone.get_node("ZoneContent/MonsterSlot/MonsterText") as Label
	_player_monster_label = player_zone.get_node("ZoneContent/MonsterSlot/MonsterText") as Label
	_opponent_monster_label.text = "EMPTY\nMONSTER ZONE"
	_player_monster_label.text = "EMPTY\nMONSTER ZONE"
	_status_label.text = "Card identities loaded from the starter manifest.\nSelect a Main Deck candidate."

	var hand_title := Label.new()
	hand_title.text = "YUSEI STARTER POOL  —  MAIN DECK CANDIDATES"
	hand_title.add_theme_font_size_override("font_size", 16)
	column.add_child(hand_title)
	var hand := HBoxContainer.new()
	hand.add_theme_constant_override("separation", 10)
	column.add_child(hand)
	for entry in _card_catalog.get_cards("main"):
		var card := Button.new()
		card.text = str(entry.get("name", "Unknown")) + "\nID " + str(entry.get("id", ""))
		card.custom_minimum_size = Vector2(0, 76)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.pressed.connect(_on_card_selected.bind(entry))
		hand.add_child(card)

	var controls := HBoxContainer.new()
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	controls.add_theme_constant_override("separation", 12)
	column.add_child(controls)
	var summon_button := Button.new()
	summon_button.text = "DEMO SUMMON"
	summon_button.custom_minimum_size = Vector2(170, 46)
	summon_button.pressed.connect(_on_normal_summon)
	controls.add_child(summon_button)
	var ace_button := Button.new()
	ace_button.text = "ACE PRESENTATION"
	ace_button.custom_minimum_size = Vector2(170, 46)
	ace_button.pressed.connect(_on_ace_summon)
	controls.add_child(ace_button)
	var phase_button := Button.new()
	phase_button.text = "NEXT PHASE"
	phase_button.custom_minimum_size = Vector2(140, 46)
	phase_button.pressed.connect(_on_next_phase)
	controls.add_child(phase_button)
	var return_button := Button.new()
	return_button.text = "RETURN TO CRASH TOWN"
	return_button.custom_minimum_size = Vector2(190, 46)
	return_button.pressed.connect(_on_return_to_town)
	controls.add_child(return_button)

	var note := Label.new()
	note.text = "Real card identities only. Database stats, artwork, legal actions and effects are not connected yet; this remains a presentation prototype."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 13)
	column.add_child(note)

	_build_ace_overlay()

func _make_lp_label(owner_name: String) -> Label:
	var label := Label.new()
	label.text = owner_name + "  |  4000 LP"
	label.add_theme_font_size_override("font_size", 20)
	return label

func _make_duel_zone(zone_title: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var column := VBoxContainer.new()
	column.name = "ZoneContent"
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var title := Label.new()
	title.text = zone_title
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 16)
	column.add_child(title)
	var slot := PanelContainer.new()
	slot.name = "MonsterSlot"
	slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(slot)
	var text_label := Label.new()
	text_label.name = "MonsterText"
	text_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_label.add_theme_font_size_override("font_size", 18)
	slot.add_child(text_label)
	return panel

func _build_ace_overlay() -> void:
	_ace_overlay = ColorRect.new()
	_ace_overlay.color = Color(0.015, 0.025, 0.08, 0.94)
	_ace_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ace_overlay.visible = false
	add_child(_ace_overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ace_overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 300)
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 18)
	panel.add_child(content)
	_ace_title = Label.new()
	_ace_title.text = "ACE MONSTER"
	_ace_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ace_title.add_theme_font_size_override("font_size", 32)
	content.add_child(_ace_title)
	_ace_description = Label.new()
	_ace_description.text = "Presentation-only signature summon moment."
	_ace_description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ace_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ace_description.add_theme_font_size_override("font_size", 18)
	content.add_child(_ace_description)
	var close_button := Button.new()
	close_button.text = "CONTINUE DUEL"
	close_button.custom_minimum_size = Vector2(0, 46)
	close_button.pressed.connect(func() -> void: _ace_overlay.visible = false)
	content.add_child(close_button)

func _refresh_ui() -> void:
	_phase_label.text = "TURN %d  /  %s" % [turn_number, phases[phase_index]]
	_player_lp_label.text = "YOU  |  " + str(player_lp) + " LP"
	_opponent_lp_label.text = "RIVAL  |  " + str(opponent_lp) + " LP"

func _on_card_selected(card_entry: Dictionary) -> void:
	_selected_card = card_entry.duplicate(true)
	_status_label.text = "Selected: " + str(_selected_card.get("name", "Unknown")) + " (ID " + str(_selected_card.get("id", "")) + ")\nPresentation selection only; engine legality is not connected."

func _on_normal_summon() -> void:
	if _selected_card.is_empty():
		_status_label.text = "Select a Main Deck card first."
		return
	if str(_selected_card.get("zone", "")) != "main":
		_status_label.text = "Only Main Deck candidates can be selected here."
		return
	if phases[phase_index] not in ["MAIN 1", "MAIN 2"]:
		_status_label.text = "The demo summon button is available during a Main Phase."
		return
	if normal_summon_used:
		_status_label.text = "The demo summon allowance for this turn has been used."
		return
	normal_summon_used = true
	var card_name := str(_selected_card.get("name", "Unknown"))
	_player_monster_label.text = card_name.to_upper() + "\nDEMO ONLY — NOT AN ENGINE SUMMON"
	_status_label.text = card_name + " was placed in the presentation slot.\nNo core action or card effect was executed."

func _on_ace_summon() -> void:
	if not ace_available:
		_status_label.text = "The Ace presentation has already been used."
		return
	ace_available = false
	_ace_title.text = "ACE PRESENTATION  —  STARDUST DRAGON"
	_ace_description.text = "Presentation-only card cut-in placeholder. No card artwork or real Synchro Summon is included."
	_ace_overlay.visible = true
	_player_monster_label.text = "STARDUST DRAGON\nPRESENTATION ONLY"
	_status_label.text = "Stardust Dragon presentation triggered; the duel engine is not connected."

func _on_next_phase() -> void:
	phase_index += 1
	if phase_index >= phases.size():
		phase_index = 0
		turn_number += 1
		normal_summon_used = false
		_status_label.text = "Turn %d begins. Opponent logic remains a presentation placeholder." % turn_number
	elif phases[phase_index] == "BATTLE":
		_status_label.text = "Battle Phase reached. Combat and damage are not implemented."
	else:
		_status_label.text = phases[phase_index] + " PHASE"
	_refresh_ui()

func _on_return_to_town() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")
