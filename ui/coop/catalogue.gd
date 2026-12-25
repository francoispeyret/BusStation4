extends VBoxContainer
## Gère les choix locaux et applique à l’affichage l’état validé par la session.

signal coach_selected(player: int, id: String)
signal coach_confirmed(player: int)
signal guidance_changed(player: int, enabled: bool)
signal ready_changed(player: int, ready: bool)

const Style := preload("res://ui/coop/menu_style.gd")
const CatalogueInput := preload("res://ui/coop/catalogue_input.gd")
const PlayerPanel := preload("res://ui/coop/player_panel.gd")
const CoachTile := preload("res://ui/coop/coach_tile.gd")
const MODELS := preload("res://view/arcade_meshes.res")

var _controls := CatalogueInput.new()
var _fleet: Array = MODELS.get_meta("fleet")
var _index_by_id: Dictionary[String, int] = {}
var _local_players := []
var _unlocked := []
var _players := []
var _mouse_player := 0

var _player_panels: Array[PlayerPanel] = []
var _tiles: Array[CoachTile] = []
var _window_width := 0.0
var _scroll: ScrollContainer
var _grid: GridContainer
var _fleet_summary: Label


func _ready() -> void:
	_controls.move_requested.connect(_move_cursor)
	_controls.activate_requested.connect(_activate_player)
	_controls.guidance_requested.connect(_toggle_guidance)
	name = "CatalogueCoop"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 12)
	var players_row := HBoxContainer.new()
	players_row.add_theme_constant_override("separation", 16)
	add_child(players_row)
	for player: int in 2:
		var panel := PlayerPanel.new(player)
		panel.picked.connect(_set_mouse_player)
		panel.activated.connect(_activate_player)
		panel.guidance_changed.connect(guidance_changed.emit)
		players_row.add_child(panel)
		_player_panels.append(panel)
	_build_grid()


func _build_grid() -> void:
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 12)
	add_child(heading)
	var fleet_label := Style.label("Catalogue", 17)
	fleet_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(fleet_label)
	_fleet_summary = Style.label("", 14, Style.MUTED)
	heading.add_child(_fleet_summary)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_grid = GridContainer.new()
	_grid.name = "BusCoop"
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_grid)
	_scroll.resized.connect(_update_grid_size)
	for spec: Dictionary in _fleet:
		var tile := CoachTile.new(spec)
		tile.pressed.connect(_select_from_mouse.bind(spec.id))
		_grid.add_child(tile)
		_index_by_id[spec.id] = _tiles.size()
		_tiles.append(tile)


func configure(mode: String, local_players: Array, gamepads: Array) -> void:
	_controls.mode = mode
	_local_players = local_players.duplicate()
	_mouse_player = _local_players.front() if not _local_players.is_empty() else 0
	_controls.set_gamepads(gamepads)


func set_gamepads(gamepads: Array) -> void:
	if _controls.set_gamepads(gamepads):
		for player: int in _player_panels.size():
			_update_player_panel(player)


func handle_input(event: InputEvent) -> bool:
	return _controls.handle(event, _local_players, _mouse_player)


func update_choices(unlocked: Array, players: Array) -> void:
	_unlocked = unlocked.duplicate()
	_players = players.duplicate(true)
	_refresh()


func _refresh() -> void:
	var choices: Array[String] = []
	for player: int in _player_panels.size():
		_update_player_panel(player)
		choices.append(_record(player).get("coach", ""))
	_fleet_summary.text = "%d bus disponibles sur %d" % [_unlocked.size(), _fleet.size()]
	for tile in _tiles:
		var id: String = tile.spec.id
		tile.refresh(choices, id not in _unlocked, _can_select(_mouse_player, id))


func _update_player_panel(player: int) -> void:
	var panel := _player_panels[player]
	var entry := _record(player)
	var id: String = entry.get("coach", "")
	var spec := _coach_spec(id)
	var local := player in _local_players
	var hint := _controls.hint(player) if local else ""
	panel.show_driver(entry, spec, hint, local, player == _mouse_player)
	var reserved := _partner_reserved(player, id)
	var needs_pads: bool = entry.get("confirmed", false) and not _controls.can_start()
	var enabled := not spec.is_empty() and not reserved and not needs_pads
	panel.show_action(entry, reserved, enabled)


func _coach_spec(id: String) -> Dictionary:
	return _fleet[_index_by_id[id]] if _index_by_id.has(id) else {}


func _record(player: int) -> Dictionary:
	return _players[player] if player >= 0 and player < _players.size() else {}


func _partner_reserved(player: int, id: String) -> bool:
	var partner := _record(1 - player)
	return partner.get("confirmed", false) and partner.get("coach", "") == id


func _set_mouse_player(player: int) -> void:
	if player in _local_players and player != _mouse_player:
		_mouse_player = player
		_refresh()


func _can_select(player: int, id: String) -> bool:
	return player in _local_players and id in _unlocked and not _partner_reserved(player, id) \
		and not _record(player).get("ready", false)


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
		if _controls.can_start():
			ready_changed.emit(player, not entry.get("ready", false))
	else:
		coach_confirmed.emit(player)


func arrange(window_width: float) -> void:
	_window_width = window_width
	_update_grid_size()


func _update_grid_size() -> void:
	var width := _window_width
	_grid.columns = 6 if width >= 1360.0 else (5 if width >= 880.0 else 4)
	var gap := 8 if width < 880.0 else 12
	_grid.add_theme_constant_override("h_separation", gap)
	_grid.add_theme_constant_override("v_separation", gap)
	var rows := ceili(float(_tiles.size()) / _grid.columns)
	var row_height := floorf((_scroll.size.y - (rows - 1) * gap) / maxf(1, rows))
	for tile in _tiles:
		tile.custom_minimum_size.y = clampf(row_height, 78, 126)


func _toggle_guidance(player: int) -> void:
	if player in _local_players:
		_player_panels[player].toggle_guidance()


func _move_cursor(player: int, direction: Vector2i) -> void:
	var id: String = _record(player).get("coach", "")
	var index: int = _index_by_id.get(id, -1)
	var offset := direction.x + direction.y * _grid.columns
	# Une rangée de silhouettes peut être entièrement verrouillée.
	# Dans ce cas, continuer dans le même sens jusqu’à la prochaine case jouable.
	var fallback := signi(offset)
	var start := index + offset if index >= 0 else (0 if fallback > 0 else _fleet.size() - 1)
	for step: int in _fleet.size():
		var candidate := posmod(start + fallback * step, _fleet.size())
		if _can_select(player, _fleet[candidate].id):
			_select(player, _fleet[candidate].id)
			_scroll.ensure_control_visible(_tiles[candidate])
			return
