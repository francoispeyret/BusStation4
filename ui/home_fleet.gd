extends VBoxContainer
## Le choix reste local au garage jusqu'à la validation.

signal chosen(index: int)

const Page := preload("res://ui/arcade/extra_pages.gd")
const Pixel := preload("res://ui/pixel.gd")
const Style := preload("res://ui/coop/menu_style.gd")
const Preview := preload("res://view/coop_coach_preview.gd")
const PAGE_SIZE := 8

var _grid := GridContainer.new()
var _pager := HBoxContainer.new()
var _page_number := Label.new()
var _hint := Label.new()
var _choose := Button.new()
var _fleet: Array
var _coach_styles: Dictionary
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
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 20)
	_grid.add_theme_constant_override("v_separation", 18)
	add_child(_grid)
	var footer := HBoxContainer.new()
	footer.name = "Footer"
	footer.add_theme_constant_override("separation", 12)
	add_child(footer)
	footer.add_child(_pager)
	_pager.add_theme_constant_override("separation", 12)
	_pager.add_child(Style.page_button(-1, _turn_page, true))
	Page.label(_page_number, 26, 700)
	_pager.add_child(_page_number)
	_pager.add_child(Style.page_button(1, _turn_page, true))
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Page.label(_hint, 22, 600)
	footer.add_child(_hint)
	_choose.name = "Choose"
	_choose.custom_minimum_size = Vector2(200, 58)
	_choose.pressed.connect(_confirm)
	footer.add_child(_choose)


func summary() -> String:
	var count := _fleet.filter(func(spec): return _unlocked.call(spec.id)).size()
	return "%d bus disponibles sur %d" % [count, _fleet.size()]


func prepare(fleet: Array, current: int, selected: int, unlocked: Callable, reason: Callable,
		coach_styles := {}) -> Button:
	_coach_styles = coach_styles
	_fleet = fleet
	_current = current
	_unlocked = unlocked
	_reason = reason
	_pages = ceili(float(fleet.size()) / PAGE_SIZE)
	_pager.visible = _pages > 1
	_grid.columns = 3 if fleet.size() == 6 else 4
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
	Page.button(tile)
	for state in ["pressed", "hover_pressed"]:
		tile.get_theme_stylebox(state).bg_color = Page.GOLD
	tile.draw.connect(_draw_lock.bind(tile))
	tile.pressed.connect(_select.bind(slot))
	_grid.add_child(tile)
	var preview := Preview.new()
	preview.name = "Preview"
	preview.texture_filter = TEXTURE_FILTER_LINEAR
	tile.add_child(preview)
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview.offset_top = 16
	preview.offset_bottom = -44
	var serial := Label.new()
	serial.name = "Serial"
	serial.position = Vector2(17, 10)
	serial.mouse_filter = MOUSE_FILTER_IGNORE
	tile.add_child(serial)
	var current := Label.new()
	current.name = "Current"
	current.text = "Actuel"
	current.mouse_filter = MOUSE_FILTER_IGNORE
	tile.add_child(current)
	current.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	current.offset_left = -86
	current.offset_top = 10
	var caption := Label.new()
	caption.name = "Caption"
	caption.mouse_filter = MOUSE_FILTER_IGNORE
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tile.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_left = 6
	caption.offset_right = -6
	caption.offset_top = -46
	caption.offset_bottom = -8


func _draw_lock(tile: Button) -> void:
	if tile.visible and not _unlocked.call(_fleet[_page * PAGE_SIZE + tile.get_index()].id):
		Style.draw_lock(tile, true)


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
		tile.get_node("Serial").text = "%02d" % (i + 1)
		tile.get_node("Current").visible = i == _current and not locked
		tile.get_node("Caption").text = spec.name
		tile.queue_redraw()
		tile.get_node("Preview").show_coach(spec, false, _coach_styles.get(spec.id, Vector3i.ZERO))
	_select(index % PAGE_SIZE)
	return _grid.get_child(index % PAGE_SIZE) as Button


func _select(slot: int) -> void:
	_selected = _page * PAGE_SIZE + slot
	for tile: Button in _grid.get_children():
		if not tile.visible:
			continue
		var active := tile.get_index() == slot
		var spec: Dictionary = _fleet[_page * PAGE_SIZE + tile.get_index()]
		var locked := not bool(_unlocked.call(spec.id))
		var color := Color("7d5964") if locked else Page.INK
		tile.get_node("Preview").modulate.a = (0.65 if active else 0.44) if locked else 1.0
		tile.set_pressed_no_signal(active)
		Pixel.label(tile.get_node("Caption"), 25, 600, Pixel.INK if active else color)
		Pixel.button_label(tile, tile.get_node("Caption"))
		Pixel.label(tile.get_node("Serial"), 20, 600, Page.INK if active else Color("7d5964"))
		Pixel.label(tile.get_node("Current"), 20, 600, Page.INK if active else Page.TEAL)
	var id: String = _fleet[_selected].id
	var available := bool(_unlocked.call(id))
	Page.button(_choose, available, 26)
	_choose.custom_minimum_size.x = 390 if available and _selected != _current else 200
	if available:
		_hint.text = summary()
		var coach: String = _fleet[_selected].name
		var article := "" if coach.begins_with("L’") or coach.begins_with("Le ") else "le "
		_choose.text = "Garder" if _selected == _current else "Choisir " + article + coach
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
