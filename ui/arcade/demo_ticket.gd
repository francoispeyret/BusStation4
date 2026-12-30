extends Control
## Deux billets ponctuent la course. Le premier sert de prise en main, le
## second propose de reprendre la conduite après le dernier combat.

signal chosen(continue_run: bool)

const Pixel := preload("res://ui/pixel.gd")
const Keyboard := preload("res://ui/keyboard_bindings.gd")
const Gamepad := preload("res://ui/gamepad_ui.gd")
const TITLE := preload("res://assets/busstation4-title.png")
const PAPER := Color("fff3d4")
const INK := Color("203844")
const TEAL := Color("00675f")
const GOLD := Color("ffbf30")
const SIZE := Vector2(920, 476)
const LEFT := 352.0
const X := 390.0
const W := 492.0
const STEAM_SEARCH := "https://store.steampowered.com/search/?term=Bus%20Station%204"

var primary: Button
var secondary: Button
var steam: Button
var guidance: Button
var _panel := Control.new()
var _keys: Array[Label] = []
var _hint: Label
var _victory := false
var _accept_after := 0
var _time := 0.0
var _reduced := false
var _terrain: Texture2D
var _pines: Texture2D
var _coach: Texture2D


func _ready() -> void:
	name = "DemoTicket"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dimmer := ColorRect.new()
	dimmer.color = Color("101829a8")
	dimmer.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(dimmer)
	dimmer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_panel.size = SIZE
	_panel.mouse_filter = MOUSE_FILTER_IGNORE
	_panel.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_panel)
	_terrain = load("res://assets/loading/mountains.png")
	_pines = load("res://assets/loading/pines.png")
	_coach = load("res://assets/loading/alpin.png")
	_panel.draw.connect(_illustrate)
	resized.connect(_fit)
	_fit()


func welcome(pad: Gamepad, guided: bool, reduced: bool) -> void:
	_label("Bienvenue à bord !", Rect2(X, 23, W, 54), 38, INK)
	_label("Bats les 3 boss en 9 tours, puis continue\naussi loin que tu peux !", Rect2(X, 83, W, 57), 22, INK, 600)
	var actions := ["Changer de voie", "Lancer un pouvoir", "S’arrêter au quai pour se soigner"]
	for i in actions.size():
		var y := 156 + i * 43
		var key := _label("", Rect2(X, y, 108, 34), 18, TEAL)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.add_theme_stylebox_override("normal", _box(Color("d4e6d3"), 8))
		_keys.append(key)
		_label(actions[i], Rect2(X + 125, y, W - 125, 34), 20, INK)
	update_keys(pad)
	guidance = _button("Guidance", "", Rect2(X, 297, W, 52), Color("e6e5cb"), TEAL, 19)
	guidance.toggle_mode = true
	guidance.set_pressed_no_signal(guided)
	guidance.toggled.connect(_guidance_changed)
	_guidance_changed(guided)
	_actions("Prendre le volant", "Menu", false)
	_open([primary, secondary, guidance], reduced)


func _guidance_changed(enabled: bool) -> void:
	guidance.text = "Guidage actif · Le bus suit les virages" if enabled else "Guidage coupé · Tu gères les virages"


func update_keys(pad: Gamepad) -> void:
	if _keys.is_empty():
		return
	var gamepad := not pad.confirm_glyph().is_empty()
	var left := Keyboard.names("drive_left_p2")[0]
	var right := Keyboard.names("drive_right_p2")[0]
	_keys[0].text = "Stick G" if gamepad else "%s    %s" % [left, right]
	_keys[1].text = pad.confirm_glyph() if gamepad else Keyboard.names("release_spell")[0]
	_keys[2].text = ("L2" if pad.playstation_active() else "LT") if gamepad else Keyboard.names("speed_down_p2")[0]
	for key in _keys:
		var px := 19
		while px > 12 and Pixel.font(700).get_string_size(key.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 102:
			px -= 1
		key.add_theme_font_size_override("font_size", px)


func victory(stats: String, reward: String, guest: bool, reduced: bool) -> void:
	_victory = true
	# Le bouton qui lance les pouvoirs valide aussi les menus. Ne pas sauter
	# la proposition si le joueur appuie encore pendant la fin du combat.
	_accept_after = Time.get_ticks_msec() + 350
	_label("Les 3 boss sont battus !", Rect2(X, 20, W, 53), 35, INK)
	_label(stats, Rect2(X, 75, W, 34), 21, TEAL)
	_label(reward, Rect2(X, 114, W, 34), 20, INK)
	_hint = _label("", Rect2(X, 149, W, 58), 20, INK, 600)
	_hint.text = "L’hôte choisit la suite de la course." if guest else "Continue avec ton score, ton combo et\ntous tes cœurs. La route est infinie !"
	_label("Envie de découvrir la suite ? Ajoute le jeu\nà ta liste de souhaits sur Steam.", Rect2(X, 226, W, 55), 19, TEAL)
	steam = _button("Steam", "Voir le jeu sur Steam" if app_id() else "Rechercher le jeu sur Steam",
		Rect2(X, 291, W, 47), Color("284f66"), Color.WHITE, 20)
	steam.tooltip_text = "Ouvrir Steam dans le navigateur"
	steam.pressed.connect(_open_steam)
	_actions("Continuer à l’infini", "Quitter" if guest else "Voir le bilan", guest)
	_open([secondary, steam] if guest else [primary, secondary, steam], reduced)
	if guest:
		# Attendre la décision de l’hôte sans présélectionner la sortie du salon.
		_hint.focus_mode = FOCUS_ALL
		_hint.focus_neighbor_top = _hint.get_path_to(steam)
		_hint.focus_neighbor_bottom = _hint.get_path_to(secondary)
		_hint.focus_next = _hint.get_path_to(steam)
		_hint.focus_previous = _hint.get_path_to(secondary)
		_hint.grab_focus()


func blocks_confirmation(event: InputEvent) -> bool:
	return Time.get_ticks_msec() < _accept_after and event.is_action("ui_accept")


func _actions(start: String, leave: String, guest: bool) -> void:
	primary = _button("Continue", start, Rect2(X, 380, 300, 65), GOLD, INK, 24)
	primary.pressed.connect(chosen.emit.bind(true))
	secondary = _button("Back", leave, Rect2(X + 316, 380, W - 316, 65), Color("ebddbf"), INK, 20)
	secondary.pressed.connect(chosen.emit.bind(false))
	if guest:
		primary.hide()
		secondary.text = "Quitter la session"
		secondary.position.x = X
		secondary.size.x = W


func _open(buttons: Array, reduced: bool) -> void:
	_reduced = reduced
	for i in buttons.size():
		var button: Button = buttons[i]
		var previous := button.get_path_to(buttons[i - 1])
		var next := button.get_path_to(buttons[(i + 1) % buttons.size()])
		button.focus_next = next
		button.focus_previous = previous
		button.focus_neighbor_right = next
		button.focus_neighbor_left = previous
		var other: Button = buttons.back()
		button.focus_neighbor_top = button.get_path_to(other if button != other else buttons[0])
		button.focus_neighbor_bottom = button.focus_neighbor_top
	buttons[0].grab_focus()
	_fit()
	_panel.queue_redraw()
	set_process(not reduced)


func _process(delta: float) -> void:
	_time += delta
	_fit()
	_panel.queue_redraw()
	if _time >= 1.15:
		set_process(false)


func _fit() -> void:
	var factor := minf(size.x / (SIZE.x + 82), size.y / (SIZE.y + 64))
	var ease_in := 1.0 if _reduced else smoothstep(0.0, 0.24, _time)
	_panel.position = ((size - SIZE * factor) / 2 + Vector2(0, 24 * (1.0 - ease_in) * factor)).round()
	_panel.scale = Vector2.ONE * factor
	_panel.modulate.a = ease_in


func _label(text: String, area: Rect2, px: int, color: Color, weight := 700) -> Label:
	var label := Label.new()
	label.position = area.position
	label.size = area.size
	label.mouse_filter = MOUSE_FILTER_IGNORE
	Pixel.label(label, px, weight, color)
	label.add_theme_font_size_override("font_size", px)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text = text
	_panel.add_child(label)
	return label


func _button(id: String, caption: String, rect: Rect2, fill: Color, ink: Color, px: int) -> Button:
	var button := Button.new()
	button.name = id
	button.text = caption
	button.position = rect.position
	button.size = rect.size
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font", Pixel.font(700))
	button.add_theme_font_size_override("font_size", px)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var color := fill
		if state.contains("hover"):
			color = fill.lightened(0.14)
		elif state == "pressed":
			color = fill.darkened(0.08)
		var style := _box(color, 13)
		style.border_width_bottom = 3
		style.border_color = color.darkened(0.22)
		button.add_theme_stylebox_override(state, style)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, ink)
	var focus := _box(Color.TRANSPARENT, 18)
	focus.set_border_width_all(3)
	focus.set_expand_margin_all(5)
	focus.border_color = TEAL
	button.add_theme_stylebox_override("focus", focus)
	_panel.add_child(button)
	return button


static func _box(color: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	return style


static func app_id() -> int:
	var id = ProjectSettings.get_setting("demo/full_game_app_id", 0)
	return id if id is int and id > 0 else 0


static func steam_url() -> String:
	return "https://store.steampowered.com/app/%d/" % app_id() if app_id() else STEAM_SEARCH


func _open_steam() -> void:
	# La boutique reste facultative et le joueur confirme lui-même son ajout.
	if OS.shell_open(steam_url()) != OK:
		_hint.text = "Ouverture impossible. Cherche « Bus Station 4 »\ndans la boutique Steam."
	elif primary.visible:
		primary.grab_focus()


func _illustrate() -> void:
	var paper := _box(PAPER, 24)
	paper.shadow_color = Color("0d0e1d62")
	paper.shadow_size = 18
	paper.shadow_offset = Vector2(0, 9)
	_panel.draw_style_box(paper, Rect2(Vector2.ZERO, SIZE))
	var sky := _box(Color("ffce81") if _victory else Color("83d3dc"), 24)
	sky.corner_radius_top_right = 0
	sky.corner_radius_bottom_right = 0
	_panel.draw_style_box(sky, Rect2(0, 0, LEFT, SIZE.y))
	_panel.draw_circle(Vector2(237, 191), 67, Color("fff1b7"), true, -1, true)
	_panel.draw_texture_rect(_terrain, Rect2(0, 91, LEFT, 212), false)
	_panel.draw_colored_polygon(PackedVector2Array([
		Vector2(0, 237), Vector2(70, 226), Vector2(175, 253), Vector2(261, 233),
		Vector2(LEFT, 242), Vector2(LEFT, 303), Vector2(0, 303)
	]), Color("548d83") if _victory else Color("4a9994"))
	_panel.draw_texture_rect(_pines, Rect2(0, 169, LEFT, 136), false)
	var road := _box(INK, 24)
	road.corner_radius_top_left = 0
	road.corner_radius_top_right = 0
	road.corner_radius_bottom_right = 0
	_panel.draw_style_box(road, Rect2(0, 301, LEFT, SIZE.y - 301))
	var travel := 1.0 if _reduced else smoothstep(0.15, 1.15, _time)
	var dx := -26.0 * (1.0 - travel)
	var y := 232.0 - sin(PI * travel) * 4.0
	for x in [104.5, 256.0]:
		var center := Vector2(x + dx, y + 100)
		_panel.draw_circle(center, 20, Color("101e2b"), true, -1, true)
		_panel.draw_circle(center, 12, PAPER, true, -1, true)
		_panel.draw_circle(center, 6, Color("cb432a"), true, -1, true)
	_panel.draw_texture_rect(_coach, Rect2(11 + dx, y, 330, 110), false)
	_panel.draw_texture_rect_region(TITLE, Rect2(26, 34, 300, 75), Rect2(8, 102, 2160, 540))
	_panel.draw_dashed_line(Vector2(18, 357), Vector2(LEFT - 18, 357), Color("ffca6d"), 4, 17)
	var caption := "LIGNE 04    /    VICTOIRE" if _victory else "LIGNE 04    /    DÉMO"
	_panel.draw_string(Pixel.font(700), Vector2(0, 421), caption, HORIZONTAL_ALIGNMENT_CENTER, LEFT, 20, PAPER)
	_panel.draw_dashed_line(Vector2(LEFT, 10), Vector2(LEFT, SIZE.y - 10), Color("b49167"), 2, 6)
	for edge in [0.0, SIZE.y]:
		_panel.draw_circle(Vector2(LEFT, edge), 10, Color("1d2b37"), true, -1, true)
