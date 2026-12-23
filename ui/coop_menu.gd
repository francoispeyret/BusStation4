extends Control
## Écrans coop. La session valide les choix et décide du départ.

signal back_requested
signal mode_requested(mode: String)
signal join_requested(address: String)
signal coach_selected(player: int, id: String)
signal coach_confirmed(player: int)
signal guidance_changed(player: int, enabled: bool)
signal ready_changed(player: int, ready: bool)

const CoopInput := preload("res://ui/coop_driver_input.gd")
const GuidanceButton := preload("res://ui/guidance_button.gd")
const Keyboard := preload("res://ui/keyboard_bindings.gd")
const Preview := preload("res://view/coop_coach_preview.gd")
const MODELS := preload("res://view/arcade_meshes.res")
const MENU_THEME := preload("res://ui/menu_theme.tres")
const CHEVRON := preload("res://ui/icons/nav-next.svg")
const MODES := {
	"local_keyboard": ["Clavier local", "Un clavier pour les deux pilotes", "clavier"],
	"local_gamepads": ["Deux manettes locales", "Une manette par pilote", "manettes"],
	"lan_host": ["LAN · Héberger", "Ouvrir un salon sur le réseau local", "heberger"],
	"lan_join": ["LAN · Rejoindre", "Saisir l’adresse de l’hôte", "rejoindre"],
}
const PLAYER_COLORS := [Color("#ffce73"), Color("#76e1af")]
const INK := Color("#111e24")
const PANEL := Color("#1a3039")
const EDGE := Color("#38535e")
const CELL_COLOR := Color("#243b45")
const MUTED := Color("#b7cacc")
const DIRECTIONS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.UP]
const PAD_DIRECTIONS := {JOY_BUTTON_DPAD_LEFT: Vector2i.LEFT, JOY_BUTTON_DPAD_RIGHT: Vector2i.RIGHT,
	JOY_BUTTON_DPAD_UP: Vector2i.UP, JOY_BUTTON_DPAD_DOWN: Vector2i.DOWN}

var _fleet: Array = MODELS.get_meta("fleet")
var _mode := ""
var _local_players := []
var _unlocked := []
var _players := []
var _gamepads := []
var _mouse_player := 0
var _axis_directions := {}
var _player_panels: Array[Dictionary] = []
var _tiles: Array[Dictionary] = []
var _title: Label
var _back: Button
var _status: Label
var _status_frame: PanelContainer
var _margin: MarginContainer
var _content: VBoxContainer
var _modes_page: VBoxContainer
var _modes: GridContainer
var _mode_art: Array[Control] = []
var _mode_descriptions: Array[Label] = []
var _mode_buttons: Array[Button] = []
var _join_page: ScrollContainer
var _join_frame: PanelContainer
var _join: VBoxContainer
var _address: LineEdit
var _keypad_toggle: Button
var _keypad: GridContainer
var _catalogue: VBoxContainer
var _scroll: ScrollContainer
var _grid: GridContainer
var _fleet_summary: Label


func _ready() -> void:
	name = "CoopMenu"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = MENU_THEME
	add_child(_make_backdrop())
	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_margin)
	_content = VBoxContainer.new()
	_margin.add_child(_content)
	_build_header()
	_build_modes()
	_build_join()
	_status_frame = PanelContainer.new()
	var status_style := _box(PANEL, PLAYER_COLORS[1], 10)
	status_style.set_border_width_all(0)
	status_style.border_width_left = 3
	_status_frame.add_theme_stylebox_override("panel", status_style)
	_content.add_child(_status_frame)
	_status = _label("", 15, MUTED)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_frame.add_child(_status)
	resized.connect(_arrange)
	hide()


func _make_backdrop() -> TextureRect:
	var rect := TextureRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("#203640"), INK])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2(0, 0)
	texture.fill_to = Vector2(0.65, 1)
	rect.texture = texture
	return rect


func show_modes() -> void:
	_show_page(_modes_page, "Mode coop")
	_mode_buttons[0].grab_focus()


func show_join() -> void:
	_show_page(_join_page, "Rejoindre une partie LAN")
	_set_keypad_open(false)
	_address.grab_focus()


func show_catalogue(mode: String, local_players: Array, unlocked: Array, players: Array, gamepads := []) -> void:
	if not _catalogue:
		_build_catalogue()
	_mode = mode
	_local_players = local_players.duplicate()
	_mouse_player = _local_players.front() if not _local_players.is_empty() else 0
	set_gamepads(gamepads)
	_show_page(_catalogue, "Choix des bus")
	_update_grid_size()
	update_catalogue(unlocked, players)


func set_gamepads(gamepads: Array) -> void:
	if _gamepads != gamepads:
		_gamepads = gamepads.duplicate()
		_axis_directions.clear()
		for player: int in _player_panels.size():
			_update_player_panel(player)


func update_catalogue(unlocked: Array, players: Array) -> void:
	_unlocked = unlocked.duplicate()
	_players = players.duplicate(true)
	if not _catalogue:
		return
	for player: int in _player_panels.size():
		_update_player_panel(player)
	_fleet_summary.text = "%d bus disponibles sur %d" % [_unlocked.size(), _fleet.size()]
	for tile: Dictionary in _tiles:
		_update_tile(tile)


func set_status(text: String) -> void:
	_status.text = text
	_status_frame.visible = not text.is_empty()
	_status.visible = _status_frame.visible
	_arrange()


func _show_page(page: Control, heading: String) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if focus:
		focus.release_focus()
	for view: Control in [_modes_page, _join_page, _catalogue]:
		if view:
			view.visible = view == page
	_title.text = heading
	set_status("")
	show()


func _build_header() -> void:
	var band := VBoxContainer.new()
	band.add_theme_constant_override("separation", 10)
	_content.add_child(band)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 18)
	band.add_child(header)
	_title = _label("", 34)
	_title.theme_type_variation = &"MenuTitle"
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	_back = Button.new()
	_back.name = "RetourCoop"
	_back.text = "Retour"
	_back.theme_type_variation = &"MenuBack"
	_back.custom_minimum_size = Vector2(94, 38)
	_back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_back.pressed.connect(func(): back_requested.emit())
	header.add_child(_back)
	var rule := ColorRect.new()
	rule.color = EDGE
	rule.custom_minimum_size.y = 1.0
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.add_child(rule)


func _build_modes() -> void:
	_modes_page = VBoxContainer.new()
	_modes_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_modes_page.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_child(_modes_page)
	_modes = GridContainer.new()
	_modes.name = "ModesCoop"
	_modes.columns = 2
	_modes_page.add_child(_modes)
	for mode: String in MODES:
		var info: Array = MODES[mode]
		var accent: Color = PLAYER_COLORS[1] if mode.begins_with("lan_") else PLAYER_COLORS[0]
		var frame := PanelContainer.new()
		frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		frame.add_theme_stylebox_override("panel", _box(PANEL, EDGE, 10))
		_modes.add_child(frame)
		var card := VBoxContainer.new()
		card.add_theme_constant_override("separation", 6)
		frame.add_child(card)
		var illustration := TextureRect.new()
		illustration.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		illustration.mouse_filter = Control.MOUSE_FILTER_IGNORE
		illustration.texture = load("res://assets/coop/%s.webp" % info[2])
		illustration.custom_minimum_size.y = 75
		card.add_child(illustration)
		_mode_art.append(illustration)
		var choose := Button.new()
		choose.name = mode
		choose.theme_type_variation = &"MenuTile"
		choose.text = info[0]
		choose.tooltip_text = info[1]
		choose.alignment = HORIZONTAL_ALIGNMENT_LEFT
		choose.icon = CHEVRON
		choose.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		choose.pressed.connect(func(): mode_requested.emit(mode))
		_style_mode_button(choose, accent)
		card.add_child(choose)
		_mode_buttons.append(choose)
		var description := _label(info[1], 14, MUTED)
		description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		card.add_child(description)
		_mode_descriptions.append(description)


func _style_mode_button(button: Button, color: Color) -> void:
	button.add_theme_color_override("font_color", color)
	button.add_theme_color_override("font_hover_color", color.lightened(0.2))
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_color_override("font_focus_color", color)
	button.add_theme_stylebox_override("normal", _box(Color("#25414c"), EDGE, 8))
	button.add_theme_stylebox_override("hover", _box(Color("#304f59"), color, 8))
	var pressed := _box(color, Color.TRANSPARENT, 8)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)


func _build_join() -> void:
	_join_page = ScrollContainer.new()
	_join_page.name = "RejoindreLAN"
	_join_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_join_page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_join_page.follow_focus = true
	_content.add_child(_join_page)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_join_page.add_child(center)
	_join_frame = PanelContainer.new()
	_join_frame.add_theme_stylebox_override("panel", _box(PANEL, EDGE, 20))
	center.add_child(_join_frame)
	_join = VBoxContainer.new()
	_join.add_theme_constant_override("separation", 12)
	_join_frame.add_child(_join)
	_join.add_child(_label("Adresse de la machine hôte", 18))
	var instructions := _label("Recopie l’adresse affichée dans le salon LAN de l’hôte.", 15, MUTED)
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_join.add_child(instructions)
	_address = LineEdit.new()
	_address.name = "AdresseHote"
	_address.accessibility_name = "Adresse de la machine hôte"
	_address.placeholder_text = "192.168.1.20"
	_address.custom_minimum_size.y = 48
	_address.add_theme_font_size_override("font_size", 17)
	_address.add_theme_stylebox_override("normal", _box(INK, EDGE, 9))
	_address.max_length = 96
	_address.clear_button_enabled = true
	_address.text_submitted.connect(_submit_address)
	_join.add_child(_address)
	_keypad_toggle = Button.new()
	_keypad_toggle.name = "ClavierAdresse"
	_keypad_toggle.theme_type_variation = &"MenuBack"
	_keypad_toggle.custom_minimum_size.y = 34
	_keypad_toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_keypad_toggle.pressed.connect(func(): _set_keypad_open(not _keypad.visible))
	_join.add_child(_keypad_toggle)
	_keypad = GridContainer.new()
	_keypad.columns = 3
	_keypad.add_theme_constant_override("h_separation", 8)
	_keypad.add_theme_constant_override("v_separation", 8)
	_join.add_child(_keypad)
	for digit: String in ["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", "Effacer"]:
		var button := Button.new()
		button.text = digit
		button.custom_minimum_size.y = 34
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_press_address_key.bind(digit))
		_keypad.add_child(button)
	var connect_button := Button.new()
	connect_button.name = "ConnexionLAN"
	connect_button.text = "Rejoindre"
	connect_button.theme_type_variation = &"ExpressCoop"
	connect_button.custom_minimum_size.y = 46
	connect_button.icon = preload("res://ui/icons/express-duo.svg")
	connect_button.pressed.connect(func(): _submit_address(_address.text))
	_join.add_child(connect_button)


func _set_keypad_open(open: bool) -> void:
	_keypad.visible = open
	_keypad_toggle.text = "Fermer le clavier" if open else "Clavier à l’écran"
	if open:
		_keypad.get_child(0).grab_focus()


func _press_address_key(digit: String) -> void:
	if digit == "Effacer":
		_address.text = _address.text.left(-1)
	elif _address.text.length() < _address.max_length:
		_address.text += digit
	_address.caret_column = _address.text.length()


func _submit_address(value: String) -> void:
	var address := value.strip_edges()
	if address.is_empty():
		set_status("Saisis l’adresse affichée sur l’ordinateur hôte.")
		_address.grab_focus()
	else:
		join_requested.emit(address)


func _build_catalogue() -> void:
	_catalogue = VBoxContainer.new()
	_catalogue.name = "CatalogueCoop"
	_catalogue.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_catalogue.add_theme_constant_override("separation", 12)
	_content.add_child(_catalogue)
	_content.move_child(_catalogue, _status_frame.get_index())
	var players_row := HBoxContainer.new()
	players_row.add_theme_constant_override("separation", 16)
	_catalogue.add_child(players_row)
	for player: int in 2:
		_build_player_panel(players_row, player)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 12)
	_catalogue.add_child(heading)
	var fleet_label := _label("Catalogue", 17)
	fleet_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(fleet_label)
	_fleet_summary = _label("", 14, MUTED)
	heading.add_child(_fleet_summary)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_catalogue.add_child(_scroll)
	_grid = GridContainer.new()
	_grid.name = "BusCoop"
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_grid)
	_scroll.resized.connect(_update_grid_size)
	for spec: Dictionary in _fleet:
		_build_tile(spec)


func _build_player_panel(row: HBoxContainer, player: int) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(panel)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	panel.add_child(columns)
	var preview := Preview.new()
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.size_flags_stretch_ratio = 0.9
	preview.custom_minimum_size = Vector2(80, 102)
	columns.add_child(preview)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_theme_constant_override("separation", 4)
	columns.add_child(text)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	text.add_child(header)
	var picker := Button.new()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker.icon = preload("res://ui/icons/driver.svg")
	picker.add_theme_color_override("icon_normal_color", PLAYER_COLORS[player])
	picker.add_theme_constant_override("h_separation", 6)
	picker.text = "Joueur %d" % (player + 1)
	picker.focus_mode = Control.FOCUS_NONE
	picker.alignment = HORIZONTAL_ALIGNMENT_LEFT
	picker.tooltip_text = "Sélectionner un bus à la souris pour ce joueur"
	picker.pressed.connect(_set_mouse_player.bind(player))
	picker.add_theme_font_size_override("font_size", 15)
	picker.add_theme_color_override("font_color", PLAYER_COLORS[player])
	picker.add_theme_color_override("font_hover_color", PLAYER_COLORS[player].lightened(0.2))
	picker.add_theme_color_override("font_disabled_color", PLAYER_COLORS[player].lerp(MUTED, 0.55))
	picker.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	picker.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	picker.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	picker.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	header.add_child(picker)
	var guidance := GuidanceButton.new()
	guidance.name = "GuidageJ%d" % (player + 1)
	guidance.player = player
	guidance.focus_mode = Control.FOCUS_NONE
	header.add_child(guidance)
	guidance.toggled.connect(func(enabled: bool): guidance_changed.emit(player, enabled))
	var coach := _label("", 19)
	coach.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_child(coach)
	var controls := _label("", 13, MUTED)
	controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(controls)
	var action := Button.new()
	action.name = "ActionJ%d" % (player + 1)
	action.focus_mode = Control.FOCUS_NONE
	action.custom_minimum_size.y = 32
	action.pressed.connect(_activate_player.bind(player))
	action.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_tint_action(action, PLAYER_COLORS[player])
	text.add_child(action)
	_player_panels.append({"panel": panel, "preview": preview, "picker": picker, "guidance": guidance,
		"coach": coach, "controls": controls, "action": action})


func _build_tile(spec: Dictionary) -> void:
	var tile := Button.new()
	tile.name = spec.id
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tile.focus_mode = Control.FOCUS_NONE
	tile.custom_minimum_size.y = 80
	tile.tooltip_text = spec.name
	tile.accessibility_name = spec.name
	tile.pressed.connect(_select_from_mouse.bind(spec.id))
	_grid.add_child(tile)
	var graphic := VBoxContainer.new()
	graphic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	graphic.add_theme_constant_override("separation", 3)
	graphic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	tile.add_child(graphic)
	var preview := Preview.new()
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	graphic.add_child(preview)
	var caption := HBoxContainer.new()
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	graphic.add_child(caption)
	var label := _label(spec.name, 13)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	caption.add_child(label)
	var markers: Array[Label] = []
	for player: int in 2:
		var marker := _label("J%d" % (player + 1), 11, PLAYER_COLORS[player])
		caption.add_child(marker)
		markers.append(marker)
	_tiles.append({"button": tile, "preview": preview, "label": label, "markers": markers, "spec": spec})


func _update_tile(tile: Dictionary) -> void:
	var id: String = tile.spec.id
	var locked := id not in _unlocked
	var outline := Color.TRANSPARENT
	for player: int in 2:
		var selected: bool = _record(player).get("coach", "") == id
		tile.markers[player].visible = selected
		if selected:
			outline = outline.lerp(PLAYER_COLORS[player], 0.5) if outline.a > 0 else PLAYER_COLORS[player]
	if outline.a == 0:
		outline = EDGE
	tile.preview.show_coach(tile.spec, locked)
	tile.label.modulate = MUTED if locked else Color.WHITE
	tile.button.disabled = not _can_select(_mouse_player, id)
	tile.button.tooltip_text = "%s · indisponible" % tile.spec.name if locked else tile.spec.name
	tile.button.add_theme_stylebox_override("normal", _box(CELL_COLOR, outline))
	tile.button.add_theme_stylebox_override("disabled", _box(Color("#283e48") if locked else CELL_COLOR, outline))
	tile.button.add_theme_stylebox_override("hover", _box(Color("#34515d"), outline))
	tile.button.add_theme_stylebox_override("pressed", _box(Color("#3f606d"), outline))


func _update_player_panel(player: int) -> void:
	var panel := _player_panels[player]
	var entry := _record(player)
	var spec := _coach_spec(entry.get("coach", ""))
	var ready: bool = entry.get("ready", false)
	var confirmed: bool = entry.get("confirmed", false)
	var local := player in _local_players
	var reserved := _partner_reserved(player, entry.get("coach", ""))
	var outline: Color = PLAYER_COLORS[player] if local and player == _mouse_player else EDGE
	var player_style := _box(PANEL, outline, 12)
	player_style.border_width_left = 3
	panel.panel.add_theme_stylebox_override("panel", player_style)
	panel.picker.disabled = not local
	panel.guidance.disabled = not local
	panel.guidance.sync(entry.get("guidance", false))
	panel.coach.text = spec.get("name", "Choisis un bus" if local else "Joueur distant")
	panel.coach.tooltip_text = spec.get("name", "")
	panel.preview.show_coach(spec, false)
	panel.controls.text = _controls_hint(player) if local else _remote_status(entry)
	panel.action.visible = local
	panel.action.disabled = spec.is_empty() or reserved or (confirmed and not _pads_can_start())
	if reserved:
		panel.action.text = "Bus réservé"
	elif ready:
		panel.action.text = "Annuler prêt"
	else:
		panel.action.text = "Prêt" if confirmed else "Confirmer le bus"


func _remote_status(entry: Dictionary) -> String:
	if entry.get("ready", false):
		return "Prêt"
	return "Bus confirmé" if entry.get("confirmed", false) else "En attente de son choix"


func _controls_hint(player: int) -> String:
	match _mode:
		"local_keyboard":
			if player == 0:
				return "%s %s %s %s · %s\nGuidage · %s ou %s" % [
					Keyboard.names("speed_up")[0], Keyboard.names("drive_left")[0],
					Keyboard.names("speed_down")[0], Keyboard.names("drive_right")[0], Keyboard.names("brake")[0],
					Keyboard.names("dodge_left")[0], Keyboard.names("dodge_right")[0]]
			return "%s ou %s · %s\nGuidage · %s ou %s" % [
				_right_keys(0, 4), _right_keys(0, 4, 1), Keyboard.names("brake_p2")[0],
				_right_keys(5, 7), _right_keys(5, 7, 1)]
		"local_gamepads":
			return "Croix ou joystick · A / ✕\nGuidage · L1 / R1 ou LB / RB"
		_:
			return "%s · %s  /  Manette · A / ✕\nGuidage · %s / %s ou L1 / R1" % [
				_right_keys(0, 4),
				Keyboard.names("brake_p2")[0], Keyboard.names("dodge_left")[0], Keyboard.names("dodge_right")[0]]


func _right_keys(start: int, end: int, slot := 0) -> String:
	var keys := PackedStringArray()
	var keypad := true
	for index in range(start, end):
		var key := Keyboard.names(Keyboard.RIGHT[index])[slot]
		keys.append(key)
		keypad = keypad and key.begins_with("Pavé ")
	var separator := " / " if start == Keyboard.MOVEMENT_COUNT else " "
	var label := separator.join(keys)
	return "Pavé " + label.replace("Pavé ", "") if keypad else label


func _coach_spec(id: String) -> Dictionary:
	for coach: Dictionary in _fleet:
		if coach.id == id:
			return coach
	return {}


func _record(player: int) -> Dictionary:
	return _players[player] if player >= 0 and player < _players.size() else {}


func _partner_reserved(player: int, id: String) -> bool:
	var partner := _record(1 - player)
	return partner.get("confirmed", false) and partner.get("coach", "") == id


func _set_mouse_player(player: int) -> void:
	if player in _local_players and player != _mouse_player:
		_mouse_player = player
		update_catalogue(_unlocked, _players)


func _can_select(player: int, id: String) -> bool:
	return player in _local_players and id in _unlocked and not _partner_reserved(player, id) \
		and not _record(player).get("ready", false)


func _pads_can_start() -> bool:
	return _mode != "local_gamepads" or (_gamepads.size() == 2 and not _gamepads.has(-1))


func _select_from_mouse(id: String) -> void:
	_select(_mouse_player, id)


func _select(player: int, id: String) -> void:
	if _can_select(player, id) and _record(player).get("coach", "") != id:
		coach_selected.emit(player, id)


func _activate_player(player: int) -> void:
	var entry := _record(player)
	var id: String = entry.get("coach", "")
	if player not in _local_players or id.is_empty() or _partner_reserved(player, id):
		return
	if entry.get("confirmed", false):
		if _pads_can_start():
			ready_changed.emit(player, not entry.get("ready", false))
	else:
		coach_confirmed.emit(player)


func _arrange() -> void:
	var compact := size.y <= 500.0
	var inset := 20 if compact or size.x < 850.0 else 36
	var margin_x := maxi(inset, floori((size.x - 1320.0) * 0.5))
	var margin_y := 16 if compact else 26
	var gap := 12 if compact else 18
	for side: String in ["left", "right", "top", "bottom"]:
		_margin.add_theme_constant_override("margin_" + side, margin_x if side in ["left", "right"] else margin_y)
	_content.add_theme_constant_override("separation", gap)
	_title.add_theme_font_size_override("font_size", 25 if compact else 34)
	_modes.add_theme_constant_override("h_separation", gap)
	_modes.add_theme_constant_override("v_separation", gap)
	_join_frame.custom_minimum_size.x = clampf(size.x - 2.0 * margin_x - 20.0, 300.0, 478.0)

	var status_height := 44.0 if _status_frame.visible else 0.0
	var available := size.y - 2 * margin_y - 54.0 - 2 * gap - status_height
	var card_width := (size.x - 2 * margin_x - gap) * 0.5
	var art_height := clampf(available * 0.5 - (62.0 if compact else 92.0),
		56.0, maxf(56.0, minf(224.0, card_width * 0.64)))
	for i in _mode_buttons.size():
		_mode_art[i].custom_minimum_size.y = art_height
		_mode_descriptions[i].visible = not compact
		_mode_buttons[i].add_theme_font_size_override("font_size", 15 if compact else 18)
	if _grid:
		_update_grid_size()


func _update_grid_size() -> void:
	var width := size.x
	_grid.columns = 6 if width >= 1360.0 else (5 if width >= 880.0 else 4)
	var gap := 8 if width < 880.0 else 12
	_grid.add_theme_constant_override("h_separation", gap)
	_grid.add_theme_constant_override("v_separation", gap)
	var rows := ceili(float(_tiles.size()) / _grid.columns)
	var row_height := floorf((_scroll.size.y - (rows - 1) * gap) / maxf(1, rows))
	for tile: Dictionary in _tiles:
		tile.button.custom_minimum_size.y = clampf(row_height, 78, 126)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if _join_page.visible and event is InputEventJoypadButton and event.pressed:
		if _join_pad_shortcut(event):
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
		return
	if not _catalogue or not _catalogue.visible:
		return
	if event is InputEventKey:
		_catalogue_key(event)
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_catalogue_gamepad(event)


func _join_pad_shortcut(event: InputEventJoypadButton) -> bool:
	if event.button_index == JOY_BUTTON_A and _address.has_focus():
		_set_keypad_open(true)
	elif event.button_index == JOY_BUTTON_B and _keypad.visible:
		_set_keypad_open(false)
		_address.grab_focus()
	elif event.button_index == JOY_BUTTON_START:
		_submit_address(_address.text)
	else:
		return false
	return true


func _catalogue_key(event: InputEventKey) -> void:
	if _mode == "local_gamepads" or not event.pressed:
		return
	if CoopInput.dodge_direction(event) != 0:
		var pilot := 0 if CoopInput.dodge_direction(event, 0) != 0 else 1
		_toggle_guidance(pilot if _mode == "local_keyboard" else _mouse_player)
		return
	var index := CoopInput.movement(event, 0)
	var left := index >= 0 or event.is_action("release_spell")
	if not left:
		index = CoopInput.movement(event, 1)
	var player := (0 if left else 1) if _mode == "local_keyboard" else _mouse_player
	if index >= 0 and index < DIRECTIONS.size():
		get_viewport().set_input_as_handled()
		_move_cursor(player, DIRECTIONS[index])
	elif index == 4 or CoopInput.is_spell_event(event):
		get_viewport().set_input_as_handled()
		if not event.echo:
			_activate_player(player)


func _catalogue_gamepad(event: InputEvent) -> void:
	if _mode == "local_keyboard" or _local_players.is_empty():
		return
	var player: int = _local_players.front()
	if _mode == "local_gamepads":
		player = _gamepads.find(event.device)
		if player not in _local_players:
			return
	elif not _gamepads.is_empty() and event.device not in _gamepads:
		return
	if event is InputEventJoypadButton and event.pressed:
		if CoopInput.dodge_direction(event) != 0:
			_toggle_guidance(player)
		elif event.button_index in PAD_DIRECTIONS:
			get_viewport().set_input_as_handled()
			_move_cursor(player, PAD_DIRECTIONS[event.button_index])
		elif event.button_index in [JOY_BUTTON_A, JOY_BUTTON_START]:
			get_viewport().set_input_as_handled()
			_activate_player(player)
	elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		var axis := Vector2i(event.device, event.axis)
		var previous: int = _axis_directions.get(axis, 0)
		if absf(event.axis_value) < 0.35:
			_axis_directions.erase(axis)
		elif absf(event.axis_value) > 0.63 and signf(event.axis_value) != previous:
			var value := signi(roundi(event.axis_value))
			_axis_directions[axis] = value
			var direction := Vector2i(value, 0) if event.axis == JOY_AXIS_LEFT_X else Vector2i(0, value)
			_move_cursor(player, direction)
		get_viewport().set_input_as_handled()


func _toggle_guidance(player: int) -> void:
	get_viewport().set_input_as_handled()
	if player in _local_players:
		var button: Button = _player_panels[player].guidance
		button.button_pressed = not button.button_pressed


func _move_cursor(player: int, direction: Vector2i) -> void:
	var id: String = _record(player).get("coach", "")
	var index := -1
	for i: int in _fleet.size():
		if _fleet[i].id == id:
			index = i
			break
	var offset := direction.x + direction.y * _grid.columns
	# Une rangée de silhouettes peut être entièrement verrouillée.
	# Dans ce cas, continuer dans le même sens jusqu’à la prochaine case jouable.
	var fallback := signi(offset)
	var start := index + offset if index >= 0 else (0 if fallback > 0 else _fleet.size() - 1)
	for step: int in _fleet.size():
		var candidate := posmod(start + fallback * step, _fleet.size())
		if _can_select(player, _fleet[candidate].id):
			_select(player, _fleet[candidate].id)
			_scroll.ensure_control_visible(_tiles[candidate].button)
			return


func _label(text: String, size_px: int, color := Color("#fff1d9")) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size_px)
	label.add_theme_color_override("font_color", color)
	return label


func _box(fill: Color, outline := Color.TRANSPARENT, padding := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(0 if outline.a == 0 else 1)
	style.set_corner_radius_all(8)
	for side: int in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_content_margin(side, padding)
	return style


func _tint_action(action: Button, color: Color) -> void:
	action.add_theme_font_size_override("font_size", 14)
	action.add_theme_color_override("font_color", INK)
	action.add_theme_color_override("font_hover_color", INK)
	action.add_theme_color_override("font_pressed_color", INK)
	action.add_theme_color_override("font_disabled_color", MUTED)
	action.add_theme_stylebox_override("normal", _box(color, Color.TRANSPARENT, 6))
	action.add_theme_stylebox_override("hover", _box(color.lightened(0.18), Color.TRANSPARENT, 6))
	action.add_theme_stylebox_override("pressed", _box(color.darkened(0.12), Color.TRANSPARENT, 6))
	action.add_theme_stylebox_override("disabled", _box(INK, EDGE, 6))
