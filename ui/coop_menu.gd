extends Control
## Écrans coop. La session valide les choix et décide du départ.

signal back_requested
signal mode_requested(mode: String)
signal join_requested(address: String)
signal coach_selected(player: int, id: String)
signal coach_confirmed(player: int)
signal guidance_changed(player: int, enabled: bool)
signal ready_changed(player: int, ready: bool)

const Style := preload("res://ui/coop/menu_style.gd")
const JoinPage := preload("res://ui/coop/join_page.gd")
const Catalogue := preload("res://ui/coop/catalogue.gd")
const PLAYER_COLORS := Style.PLAYER_COLORS
const MENU_THEME := preload("res://ui/menu_theme.tres")
const CHEVRON := preload("res://ui/icons/nav-next.svg")
const MODES := {
	"local_keyboard": ["Clavier local", "Un clavier pour les deux pilotes", "clavier"],
	"local_gamepads": ["Deux manettes locales", "Une manette par pilote", "manettes"],
	"lan_host": ["LAN · Héberger", "Ouvrir un salon sur le réseau local", "heberger"],
	"lan_join": ["LAN · Rejoindre", "Saisir l’adresse de l’hôte", "rejoindre"],
}

var _title: Label
var _status: Label
var _status_frame: PanelContainer
var _margin: MarginContainer
var _content: VBoxContainer
var _modes_page: VBoxContainer
var _modes: GridContainer
var _mode_art: Array[Control] = []
var _mode_descriptions: Array[Label] = []
var _mode_buttons: Array[Button] = []

var _join_page: JoinPage
var _catalogue: Catalogue


func _ready() -> void:
	name = "CoopMenu"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = MENU_THEME
	add_child(Style.make_backdrop())
	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_margin)
	_content = VBoxContainer.new()
	_margin.add_child(_content)
	_build_header()
	_build_modes()

	_join_page = JoinPage.new()
	_join_page.join_requested.connect(join_requested.emit)
	_join_page.warning_changed.connect(set_status)
	_content.add_child(_join_page)
	_status_frame = PanelContainer.new()
	var status_style := Style.box(Style.PANEL, PLAYER_COLORS[1], 10)
	status_style.set_border_width_all(0)
	status_style.border_width_left = 3
	_status_frame.add_theme_stylebox_override("panel", status_style)
	_content.add_child(_status_frame)
	_status = Style.label("", 15, Style.MUTED)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_frame.add_child(_status)
	resized.connect(_arrange)
	hide()


func show_modes() -> void:
	_show_page(_modes_page, "Mode coop")
	_mode_buttons[0].grab_focus()


func show_join() -> void:
	_show_page(_join_page, "Rejoindre une partie LAN")
	_join_page.focus_address()


func show_catalogue(mode: String, local_players: Array, unlocked: Array, players: Array, gamepads := []) -> void:
	if not _catalogue:
		_catalogue = Catalogue.new()
		_catalogue.coach_selected.connect(coach_selected.emit)
		_catalogue.coach_confirmed.connect(coach_confirmed.emit)
		_catalogue.guidance_changed.connect(guidance_changed.emit)
		_catalogue.ready_changed.connect(ready_changed.emit)
		_content.add_child(_catalogue)
		_content.move_child(_catalogue, _status_frame.get_index())
	_catalogue.configure(mode, local_players, gamepads)
	_show_page(_catalogue, "Choix des bus")
	update_catalogue(unlocked, players)


func set_gamepads(gamepads: Array) -> void:
	if _catalogue:
		_catalogue.set_gamepads(gamepads)


func update_catalogue(unlocked: Array, players: Array) -> void:
	if _catalogue:
		_catalogue.update_choices(unlocked, players)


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
	_title = Style.label("", 34)
	_title.theme_type_variation = &"MenuTitle"
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_title)
	var back := Button.new()
	back.name = "RetourCoop"
	back.text = "Retour"
	back.theme_type_variation = &"MenuBack"
	back.custom_minimum_size = Vector2(94, 38)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func(): back_requested.emit())
	header.add_child(back)
	var rule := ColorRect.new()
	rule.color = Style.EDGE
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
		frame.add_theme_stylebox_override("panel", Style.box(Style.PANEL, Style.EDGE, 10))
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
		Style.style_mode_button(choose, accent)
		card.add_child(choose)
		_mode_buttons.append(choose)
		var description := Style.label(info[1], 14, Style.MUTED)
		description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		card.add_child(description)
		_mode_descriptions.append(description)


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

	_join_page.arrange(size.x - 2.0 * margin_x)

	var status_height := 44.0 if _status_frame.visible else 0.0
	var available := size.y - 2 * margin_y - 54.0 - 2 * gap - status_height
	var card_width := (size.x - 2 * margin_x - gap) * 0.5
	var art_height := clampf(available * 0.5 - (62.0 if compact else 92.0),
		56.0, maxf(56.0, minf(224.0, card_width * 0.64)))
	for i in _mode_buttons.size():
		_mode_art[i].custom_minimum_size.y = art_height
		_mode_descriptions[i].visible = not compact
		_mode_buttons[i].add_theme_font_size_override("font_size", 15 if compact else 18)

	if _catalogue:
		_catalogue.arrange(size.x)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if _join_page.visible and event is InputEventJoypadButton and event.pressed:
		if _join_page.handle_shortcut(event):
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
		return

	if _catalogue and _catalogue.visible and _catalogue.handle_input(event):
		get_viewport().set_input_as_handled()
