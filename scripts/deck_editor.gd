extends Control
## Deck editor over the legacy card pool. Card effect text is not available.

const SAVE_PATH := "user://decks/my_deck.json"
const RESULT_LIMIT := 200
const FILTERS := ["All cards", "Monsters", "Spells", "Traps", "Extra Deck"]
const SORTS := ["Name", "ATK", "Level"]

var library := LegacyDeckLibrary.new()
var model: DeckModel
var save_path := SAVE_PATH
var results: Array[Dictionary] = []
var _all: Array[Dictionary] = []
var _search: LineEdit
var _filter: OptionButton
var _sort: OptionButton
var _templates: OptionButton
var _list: ItemList
var _preview: CardFace
var _info: Label
var _status: Label
var _grids: Dictionary = {}
var _titles: Dictionary = {}
var _selected := 0

func _ready() -> void:
	QuestManager.visible = false
	var cards: Dictionary = {}
	if library.load_from_files():
		var pool: Array = JSON.parse_string(FileAccess.get_file_as_string(LegacyDeckLibrary.POOL_PATH))
		for entry in pool:
			var card: Dictionary = library.get_card(int(entry["id"]))
			cards[int(card["id"])] = card
			_all.append(card)
	model = DeckModel.new(cards)
	_build_ui()
	var loaded := model.load_from(save_path)
	if not library.last_error.is_empty():
		_say("Card data failed to load: " + library.last_error)
	elif loaded == OK:
		_say("Loaded your saved deck.")
	elif loaded != ERR_FILE_NOT_FOUND:
		_say("The saved deck is damaged and was not loaded.")
	refresh_results()
	_refresh_deck()

func _exit_tree() -> void:
	QuestManager.visible = true

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = Color("0a1022")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	margin.add_child(columns)

	var left := _column(columns, 240)
	_info = _label(left, "Hover a card to inspect it.")
	_preview = CardFace.new({}, false, Vector2(200, 290))
	_preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	left.add_child(_preview)
	_button(left, "Add to deck", func() -> void: add_card(_selected, false))
	_button(left, "Add to side", func() -> void: add_card(_selected, true))
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(filler)

	var middle := _column(columns, 0)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bar := HBoxContainer.new()
	middle.add_child(bar)
	_templates = OptionButton.new()
	_templates.fit_to_longest_item = false
	_templates.custom_minimum_size.x = 170
	_templates.add_item("Copy a legacy deck…")
	for deck_name in library.deck_names():
		_templates.add_item(deck_name)
	_templates.item_selected.connect(_on_template)
	bar.add_child(_templates)
	_button(bar, "Save", save_deck)
	_button(bar, "Clear", func() -> void:
		model.clear()
		_refresh_deck())
	_button(bar, "Duel field", func() -> void: get_tree().change_scene_to_file("res://scenes/duel/duel_field.tscn"))
	_button(bar, "Back to town", func() -> void: get_tree().change_scene_to_file("res://scenes/main.tscn"))
	_status = _label(middle, "Left click: inspect. Right click a deck card: remove it.")
	var deck_area := MarginContainer.new()
	deck_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# A gap under the scroll region. Without it the region ends at the window edge
	# and a row that continues past it reads as clipped by the screen rather than
	# as content below a boundary with a scrollbar beside it.
	deck_area.add_theme_constant_override("margin_bottom", 18)
	middle.add_child(deck_area)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.clip_contents = true
	deck_area.add_child(scroll)
	var decks := VBoxContainer.new()
	decks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(decks)
	for section in DeckModel.SECTIONS:
		_titles[section] = _label(decks, section)
		var grid := HFlowContainer.new()
		grid.custom_minimum_size.y = 110
		decks.add_child(grid)
		_grids[section] = grid
	# Room under the last row: a row that scrolls out of view should read as "there
	# is more below", not as a row cut off by the edge of the window.
	var spacer := Control.new()
	spacer.custom_minimum_size.y = 24
	decks.add_child(spacer)

	var right := _column(columns, 300)
	_search = LineEdit.new()
	_search.placeholder_text = "Search by name"
	_search.text_changed.connect(func(_text: String) -> void: refresh_results())
	right.add_child(_search)
	var options := HBoxContainer.new()
	right.add_child(options)
	_filter = _options(options, FILTERS)
	_sort = _options(options, SORTS)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(func(index: int) -> void: inspect(results[index]))
	_list.item_activated.connect(func(index: int) -> void: add_card(int(results[index]["id"]), false))
	right.add_child(_list)
	_label(right, "Double click a result to add it.")

func _column(parent: Control, width: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = width
	parent.add_child(column)
	return column

func _label(parent: Control, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(label)
	return label

func _button(parent: Control, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.pressed.connect(action)
	parent.add_child(button)

func _options(parent: Control, items: Array) -> OptionButton:
	var option := OptionButton.new()
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for item in items:
		option.add_item(item)
	option.item_selected.connect(func(_index: int) -> void: refresh_results())
	parent.add_child(option)
	return option

func refresh_results() -> void:
	var query := _search.text.strip_edges().to_lower()
	var kind := _filter.selected
	var matches: Array[Dictionary] = []
	for card in _all:
		var type := int(card.get("type", 0))
		if type & DeckModel.TYPE_TOKEN:
			continue
		if not query.is_empty() and not str(card["name"]).to_lower().contains(query):
			continue
		if kind == 1 and not type & DeckModel.TYPE_MONSTER: continue
		if kind == 2 and not type & DeckModel.TYPE_SPELL: continue
		if kind == 3 and not type & DeckModel.TYPE_TRAP: continue
		if kind == 4 and not DeckModel.is_extra(card): continue
		matches.append(card)
	var key: String = ["name", "atk", "level"][_sort.selected]
	matches.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if key != "name":
			var left := int(a.get(key, 0)) & (0xff if key == "level" else -1)
			var right := int(b.get(key, 0)) & (0xff if key == "level" else -1)
			if left != right:
				return left > right
		return str(a["name"]).naturalnocasecmp_to(str(b["name"])) < 0)
	results = matches.slice(0, RESULT_LIMIT)
	_list.clear()
	for card in results:
		_list.add_item(str(card["name"]))
		_list.set_item_custom_fg_color(_list.item_count - 1, CardFace.frame_color(card).lightened(0.35))
	_list.tooltip_text = "%d matches, showing %d" % [matches.size(), results.size()]

func inspect(card: Dictionary) -> void:
	_selected = int(card["id"])
	_preview.set_card(card)
	var lines: Array[String] = [str(card["name"]), "ID %d" % _selected]
	if int(card.get("type", 0)) & DeckModel.TYPE_MONSTER:
		lines.append("Level/Rank %d" % (int(card.get("level", 0)) & 0xff))
		lines.append("ATK %s  DEF %s" % [CardFace.stat(card.get("atk", 0)), CardFace.stat(card.get("def", 0))])
	lines.append("In deck: %d" % model.copies(_selected))
	_info.text = "\n".join(lines)

func add_card(id: int, to_side: bool) -> void:
	if id == 0:
		_say("Select a card first.")
		return
	var reason := model.add(id, to_side)
	_say(reason if not reason.is_empty() else "Added.")
	_refresh_deck()

func remove_card(section: String, index: int) -> void:
	if model.remove(section, index):
		_say("Removed.")
		_refresh_deck()

func save_deck() -> void:
	var error := model.save_to(save_path)
	if error != OK:
		_say("Save failed: " + error_string(error))
	elif model.problems().is_empty():
		_say("Deck saved.")
	else:
		_say("Saved as a draft. " + model.problems()[0])

func _on_template(index: int) -> void:
	if index == 0:
		return
	model.load_deck(library.get_deck(_templates.get_item_text(index)))
	_templates.select(0)
	var found := model.problems()
	_say("Deck copied. Press Save to keep it." if found.is_empty() else "Copied. " + found[0])
	_refresh_deck()

func _say(text: String) -> void:
	_status.text = text

func _refresh_deck() -> void:
	for section in DeckModel.SECTIONS:
		var grid: HFlowContainer = _grids[section]
		for child in grid.get_children():
			grid.remove_child(child)
			child.queue_free()
		var ids: Array = model.sections[section]
		_titles[section].text = "%s Deck  %d / %d" % [section.capitalize(), ids.size(), DeckModel.LIMITS[section]]
		for index in ids.size():
			var face := CardFace.new(library.get_card(ids[index]), false, Vector2(72, 104))
			face.hovered.connect(inspect)
			face.picked.connect(inspect)
			face.alternate.connect(func(_card: Dictionary) -> void: remove_card.call_deferred(section, index))
			grid.add_child(face)
