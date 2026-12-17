extends VBoxContainer
## Le choix reste local au garage jusqu'à la validation.

signal chosen(index: int)

const Preview := preload("res://view/coop_coach_preview.gd")
const PAGE_SIZE := 8

var _grid := GridContainer.new()
var _page_number := Label.new()
var _hint := Label.new()
var _choose := Button.new()
var _fleet: Array
var _current := 0
var _selected := 0
var _page := 0
var _pages := 1
var _unlocked: Callable
var _reason: Callable


func _ready() -> void:
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_theme_constant_override("separation", 14)
	_grid.name = "Grid"
	_grid.columns = 4
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	add_child(_grid)
	var footer := HBoxContainer.new()
	footer.name = "Footer"
	footer.add_theme_constant_override("separation", 12)
	add_child(footer)
	footer.add_child(_page_button(-1))
	_page_number.add_theme_font_size_override("font_size", 15)
	footer.add_child(_page_number)
	footer.add_child(_page_button(1))
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_font_size_override("font_size", 15)
	footer.add_child(_hint)
	_choose.name = "Choose"
	_choose.custom_minimum_size = Vector2(136, 44)
	_choose.pressed.connect(_confirm)
	footer.add_child(_choose)


func _page_button(step: int) -> Button:
	var button := Button.new()
	button.name = "PrevPage" if step < 0 else "NextPage"
	button.text = "‹" if step < 0 else "›"
	button.accessibility_name = "Page précédente" if step < 0 else "Page suivante"
	button.custom_minimum_size = Vector2(44, 44)
	button.add_theme_font_size_override("font_size", 23)
	button.pressed.connect(_turn_page.bind(step))
	return button


func prepare(fleet: Array, current: int, selected: int, unlocked: Callable, reason: Callable) -> Button:
	_fleet = fleet
	_current = current
	_unlocked = unlocked
	_reason = reason
	_pages = ceili(float(fleet.size()) / PAGE_SIZE)
	if _grid.get_child_count() == 0:
		for slot in PAGE_SIZE:
			_add_tile(slot)
	return _show_page(selected)


func _add_tile(slot: int) -> void:
	var tile := Button.new()
	tile.name = "Bus%d" % slot
	tile.theme_type_variation = &"MenuTile"
	tile.custom_minimum_size.y = 90
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tile.toggle_mode = true
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("1b333b")
	normal.set_corner_radius_all(8)
	tile.add_theme_stylebox_override("normal", normal)
	var hover: StyleBoxFlat = normal.duplicate()
	hover.bg_color = Color("294750")
	tile.add_theme_stylebox_override("hover", hover)
	var selected: StyleBoxFlat = normal.duplicate()
	selected.bg_color = Color("374743")
	selected.set_border_width_all(2)
	selected.border_color = Color("ffca6c")
	tile.add_theme_stylebox_override("pressed", selected)
	tile.add_theme_stylebox_override("hover_pressed", selected)
	tile.pressed.connect(_select.bind(slot))
	_grid.add_child(tile)
	var preview := Preview.new()
	preview.name = "Preview"
	tile.add_child(preview)
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview.offset_top = 16
	preview.offset_bottom = -26
	var serial := Label.new()
	serial.name = "Serial"
	serial.position = Vector2(9, 5)
	serial.add_theme_font_size_override("font_size", 12)
	tile.add_child(serial)
	var caption := Label.new()
	caption.name = "Caption"
	caption.add_theme_font_size_override("font_size", 14)
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tile.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_left = 6
	caption.offset_right = -6
	caption.offset_top = -25
	caption.offset_bottom = -5


func _show_page(index: int) -> Button:
	_page = floori(float(index) / PAGE_SIZE)
	_page_number.text = "%d / %d" % [_page + 1, _pages]
	for slot in PAGE_SIZE:
		var tile := _grid.get_child(slot) as Button
		var i := _page * PAGE_SIZE + slot
		tile.visible = i < _fleet.size()
		if not tile.visible:
			continue
		var spec: Dictionary = _fleet[i]
		var locked := not bool(_unlocked.call(spec.id))
		var status := "Verrouillé" if locked else ("Actuel" if i == _current else "")
		tile.accessibility_name = ("%s %s" % [spec.name, status]).strip_edges()
		tile.tooltip_text = tile.accessibility_name
		tile.get_node("Serial").text = "%02d  %s" % [i + 1, status]
		tile.get_node("Serial").modulate = Color("85e0b6") if i == _current and not locked else Color("bacbc8")
		tile.get_node("Caption").text = spec.name
		tile.get_node("Caption").modulate = Color("bacbc8") if locked else Color.WHITE
		tile.get_node("Preview").show_coach(spec, locked)
	_select(index % PAGE_SIZE)
	return _grid.get_child(index % PAGE_SIZE) as Button


func _select(slot: int) -> void:
	_selected = _page * PAGE_SIZE + slot
	for tile: Button in _grid.get_children():
		tile.set_pressed_no_signal(tile.get_index() == slot)
	var id: String = _fleet[_selected].id
	var available := bool(_unlocked.call(id))
	_choose.theme_type_variation = &"ExpressPrimary" if available else &"Button"
	if available:
		_hint.text = "Bus actuel" if _selected == _current else "Bus disponible"
		_choose.text = "Garder" if _selected == _current else "Choisir"
	else:
		_hint.text = _reason.call(id)
		_choose.text = "Bus actuel"


func _turn_page(step: int) -> void:
	_show_page(posmod(_page + step, _pages) * PAGE_SIZE)


func _confirm() -> void:
	if _unlocked.call(_fleet[_selected].id):
		chosen.emit(_selected)
	else:
		_show_page(_current).grab_focus()
