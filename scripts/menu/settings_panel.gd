extends Control
## The settings panel the title screen hosts.
##
## It carries the one setting this build has: the interface language. The panel
## owns its layout, its selection and nothing else — it emits language_chosen and
## the host applies it through Settings. When Settings reports the change the
## panel rebuilds itself, so choosing Arabic re-lays the panel out right to left
## while it is still open.

signal language_chosen(code: String)
signal closed

const ARABIC_BOLD := "res://assets/fonts/Tajawal-Bold.ttf"
const ARABIC_MEDIUM := "res://assets/fonts/Tajawal-Medium.ttf"
const PANEL_WIDTH := 660.0
const ROW_HEIGHT := 56.0
## A language names itself in the list, in both interfaces, so a player who
## cannot read the current language can still find their own.
const LANGUAGE_NAME_KEYS := {
	"en": "ui.language.english",
	"ar": "ui.language.arabic",
}

var _panel: PanelContainer
var _title: Label
var _caption: Label
var _note: Label
var _hint: Label
var _rows_box: VBoxContainer
var _rows: Array = []
var _selected := 0
var _open := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_build()
	Settings.language_changed.connect(_on_language_changed)
	_apply_language()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.05, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	_panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(_panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	_panel.add_child(column)

	_title = _make_label(32, Color(0.98, 0.80, 0.34), ARABIC_BOLD)
	column.add_child(_title)

	_caption = _make_label(20, Color(0.62, 0.74, 0.88), ARABIC_MEDIUM)
	column.add_child(_caption)

	_rows_box = VBoxContainer.new()
	_rows_box.add_theme_constant_override("separation", 10)
	column.add_child(_rows_box)
	for code in Settings.available_languages():
		var row := _make_row(String(code))
		_rows_box.add_child(row)
		_rows.append(row)

	_note = _make_label(18, Color(0.78, 0.86, 0.96), ARABIC_MEDIUM)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_note)

	_hint = _make_label(16, Color(0.62, 0.74, 0.88), ARABIC_MEDIUM)
	column.add_child(_hint)


func _make_label(size: int, color: Color, font_path: String) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", _font(font_path))
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _make_row(code: String) -> PanelContainer:
	var row := PanelContainer.new()
	row.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 22)
	pad.add_theme_constant_override("margin_right", 22)
	pad.add_theme_constant_override("margin_top", 6)
	pad.add_theme_constant_override("margin_bottom", 6)
	row.add_child(pad)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	pad.add_child(h)
	var marker := Panel.new()
	marker.custom_minimum_size = Vector2(14, 14)
	marker.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var marker_style := StyleBoxFlat.new()
	marker_style.bg_color = Color(0.98, 0.76, 0.27)
	marker_style.set_corner_radius_all(7)
	marker.add_theme_stylebox_override("panel", marker_style)
	h.add_child(marker)
	var label := _make_label(26, Color(0.93, 0.95, 0.97), ARABIC_MEDIUM)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(label)
	row.gui_input.connect(_on_row_input.bind(String(code)))
	row.mouse_entered.connect(_on_row_hover.bind(String(code)))
	row.set_meta("code", String(code))
	row.set_meta("marker", marker)
	row.set_meta("label", label)
	row.set_meta("box", h)
	return row


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.09, 0.19, 0.98)
	# The panel edge is a deeper gold than the selected row's, so the two do not
	# read as the same border competing for attention.
	style.border_color = Color(0.69, 0.51, 0.16)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 34
	style.content_margin_right = 34
	style.content_margin_top = 26
	style.content_margin_bottom = 24
	style.shadow_color = Color(0.02, 0.08, 0.2, 0.6)
	style.shadow_size = 12
	return style


func _row_style(selected: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(11)
	style.set_border_width_all(2)
	if selected:
		style.bg_color = Color(0.10, 0.20, 0.36, 0.98)
		style.border_color = Color(0.98, 0.76, 0.27)
	else:
		style.bg_color = Color(0.055, 0.13, 0.27, 0.92)
		style.border_color = Color(0.37, 0.70, 1.0, 0.55)
	return style


# ------------------------------------------------------------------ language

func _apply_language() -> void:
	_title.text = ContentRegistry.get_localized_text("ui.settings.title")
	_caption.text = ContentRegistry.get_localized_text("ui.settings.language")
	_note.text = ContentRegistry.get_localized_text("ui.settings.language_note")
	_hint.text = ContentRegistry.get_localized_text("ui.settings.hint")
	for label in [_title, _caption, _note, _hint]:
		label.text_direction = Settings.text_direction()
		label.horizontal_alignment = Settings.text_alignment()
	for row in _rows:
		var code := String(row.get_meta("code"))
		var label: Label = row.get_meta("label")
		label.text = _language_name(code)
		label.text_direction = Settings.text_direction()
		label.horizontal_alignment = Settings.text_alignment()
		var box: HBoxContainer = row.get_meta("box")
		box.move_child(row.get_meta("marker"), 1 if Settings.is_rtl() else 0)
	_apply_selection()


func _language_name(code: String) -> String:
	var key := String(LANGUAGE_NAME_KEYS.get(code, ""))
	if key.is_empty():
		return code.to_upper()
	return ContentRegistry.get_localized_text(key)


func _apply_selection() -> void:
	for i in _rows.size():
		var row: PanelContainer = _rows[i]
		var is_selected := i == _selected
		row.add_theme_stylebox_override("panel", _row_style(is_selected))
		var marker: Panel = row.get_meta("marker")
		marker.visible = String(row.get_meta("code")) == Settings.language
		var label: Label = row.get_meta("label")
		label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.66) if is_selected else Color(0.93, 0.95, 0.97))


func _on_language_changed(_language: String) -> void:
	_apply_language()


func _on_row_hover(code: String) -> void:
	select_row(code)


func _on_row_input(event: InputEvent, code: String) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		select_row(code)
		apply_selected()


# ------------------------------------------------------------------ public API

func open() -> void:
	select_row(Settings.language)
	visible = true
	_open = true


func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	closed.emit()


func is_open() -> bool:
	return _open


func select_row(code: String) -> void:
	for i in _rows.size():
		if String(_rows[i].get_meta("code")) == code:
			_selected = i
			_apply_selection()
			return


func selected_language() -> String:
	if _selected < 0 or _selected >= _rows.size():
		return Settings.language
	return String(_rows[_selected].get_meta("code"))


func available_languages() -> Array[String]:
	var codes: Array[String] = []
	for row in _rows:
		codes.append(String(row.get_meta("code")))
	return codes


## Apply the highlighted language. The host listens to language_chosen and calls
## Settings; a capture tool or a test can call this directly.
func apply_selected() -> void:
	language_chosen.emit(selected_language())


func _input(event: InputEvent) -> void:
	if not _open or not event.is_pressed() or event.is_echo():
		return
	if event.is_action("ui_down"):
		_step(1)
		get_viewport().set_input_as_handled()
	elif event.is_action("ui_up"):
		_step(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action("ui_accept"):
		apply_selected()
		get_viewport().set_input_as_handled()
	elif event.is_action("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _step(direction: int) -> void:
	if _rows.is_empty():
		return
	_selected = (_selected + direction + _rows.size()) % _rows.size()
	_apply_selection()


func _font(path: String) -> FontFile:
	return load(path) as FontFile
