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
const Pixel := preload("res://ui/pixel.gd")
const MENU_THEME := preload("res://ui/menu_theme.tres")
const MODES := {
	"local_keyboard": ["Clavier partagé", "Un clavier pour deux.", "clavier"],
	"local_gamepads": ["Deux manettes", "Une manette par pilote.", "manettes"],
	"lan_host": ["Héberger", "Crée un salon sur le réseau.", "heberger"],
	"lan_join": ["Rejoindre", "Entre l’adresse de l’hôte.", "rejoindre"],
}

var _title: Label
var _status: Label
var _content := Control.new()
var _modes_page := Control.new()
var _mode_buttons: Array[Button] = []
var _join_page: JoinPage
var _catalogue: Catalogue
var _tint := ColorRect.new()


func _ready() -> void:
	name = "CoopMenu"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = MENU_THEME
	Pixel.install(theme)
	# L’ombre reste derrière les onglets, placés sur le même CanvasLayer.
	_tint.z_index = -1
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_tint)
	_content.oversampling_with_scale = OVERSAMPLING_WITH_SCALE_ENABLED
	_content.size = Vector2(1172, 585)
	add_child(_content)
	_title = Style.label("", 45, Pixel.PAPER, 700, 8)
	_content.add_child(_title)
	var back := Button.new()
	back.name = "RetourCoop"
	back.text = "Retour"
	back.position = Vector2(1012, 0)
	back.size = Vector2(160, 52)
	Pixel.button(back)
	back.pressed.connect(back_requested.emit)
	_content.add_child(back)
	_build_modes()

	_join_page = JoinPage.new()
	_join_page.position = Vector2(0, 60)
	_join_page.size = Vector2(1172, 500)
	_join_page.join_requested.connect(join_requested.emit)
	_join_page.warning_changed.connect(set_status)
	_content.add_child(_join_page)
	_status = Style.label("", 22, Pixel.GOLD, 600, 6)
	_status.position = Vector2(0, 558)
	_status.size = Vector2(1172, 36)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(_status)
	resized.connect(_arrange)
	_arrange()
	hide()


func _arrange() -> void:
	var factor := minf(size.x / 1280, size.y / 720)
	_content.scale = Vector2.ONE * factor
	_content.position = ((size - Vector2(1280, 720) * factor) / 2 + Vector2(54, 113) * factor).round()


func show_modes() -> void:
	_show_page(_modes_page, "Jouer en coop", 0.36)
	_mode_buttons[0].grab_focus()


func show_join() -> void:
	_show_page(_join_page, "Rejoindre une partie LAN", 0.40)
	_join_page.focus_address()


func show_catalogue(mode: String, local_players: Array, unlocked: Array, players: Array,
		gamepads := [], profile_name := "") -> void:
	if not _catalogue:
		_catalogue = Catalogue.new()
		_catalogue.position = Vector2(0, 68)
		_catalogue.size = Vector2(1172, 500)
		_catalogue.coach_selected.connect(coach_selected.emit)
		_catalogue.coach_confirmed.connect(coach_confirmed.emit)
		_catalogue.guidance_changed.connect(guidance_changed.emit)
		_catalogue.ready_changed.connect(ready_changed.emit)
		_content.add_child(_catalogue)
	_catalogue.configure(mode, local_players, gamepads, profile_name)
	var title: String = {"lan_host": "Héberger en LAN", "lan_join": "Salon LAN"}.get(mode, MODES[mode][0])
	_show_page(_catalogue, title, 0.44)
	update_catalogue(unlocked, players)


func set_gamepads(gamepads: Array) -> void:
	if _catalogue:
		_catalogue.set_gamepads(gamepads)


func update_catalogue(unlocked: Array, players: Array) -> void:
	if _catalogue:
		_catalogue.update_choices(unlocked, players)


func set_host(ips: PackedStringArray, port: int) -> void:
	if _catalogue:
		_catalogue.set_host(ips, port)


func set_status(text: String) -> void:
	_status.text = text
	_status.visible = not text.is_empty()
	if _catalogue and _catalogue.visible:
		_catalogue.size.y = 459 if _status.visible else 500


func _show_page(page: Control, heading: String, shade: float) -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if focus:
		focus.release_focus()
	for view: Control in [_modes_page, _join_page, _catalogue]:
		if view:
			view.visible = view == page
	_tint.color = Color(Pixel.PLUM, shade)
	_title.text = heading
	set_status("")
	show()


func _build_modes() -> void:
	_modes_page.name = "ModesCoop"
	_modes_page.position = Vector2(0, 65)
	_modes_page.size = Vector2(1172, 500)
	_content.add_child(_modes_page)
	for group in 2:
		var column := group * 854
		var title := Style.label("Sur le même écran" if group == 0 else "En réseau local",
			30, Style.PLAYER_COLORS[group], 700)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.position = Vector2(column, 0)
		title.size = Vector2(318, 40)
		_modes_page.add_child(title)
		for index in 2:
			var mode: String = MODES.keys()[group * 2 + index]
			var info: Array = MODES[mode]
			var button := Button.new()
			button.name = mode
			button.accessibility_name = info[0]
			button.tooltip_text = info[1]
			button.position = Vector2(column, 48 + index * 237)
			button.size = Vector2(318, 181)
			button.pressed.connect(mode_requested.emit.bind(mode))
			Pixel.button(button)
			button.focus_entered.connect(_focus_mode.bind(button, true))
			button.focus_exited.connect(_focus_mode.bind(button, false))
			_modes_page.add_child(button)
			_mode_buttons.append(button)
			var art := TextureRect.new()
			art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			art.mouse_filter = Control.MOUSE_FILTER_IGNORE
			art.texture = load("res://assets/coop/%s.webp" % info[2])
			art.position = Vector2(9, 9)
			art.size = Vector2(300, 126)
			button.add_child(art)
			var label := Style.label(info[0], 27, Pixel.INK, 600, 0)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.position = Vector2(0, 135)
			label.size = Vector2(318, 38)
			button.add_child(label)
			Pixel.button_label(button, label)
			var description := Style.label(info[1], 22, Pixel.PAPER, 500)
			description.position = button.position + Vector2(0, 186)
			description.size = Vector2(318, 34)
			description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_modes_page.add_child(description)


func _focus_mode(button: Button, active: bool) -> void:
	Pixel.button(button, "gold" if active else "cream")
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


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
