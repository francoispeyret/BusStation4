extends Control

signal selected(slot: int)

const Profiles := preload("res://ui/player_profiles.gd")
const GamepadUI := preload("res://ui/gamepad_ui.gd")
const Ticket := preload("res://ui/profile_ticket.gd")
const PORTRAITS := preload("res://ui/boss_dialogue.gd").PORTRAITS
# L’ordre des avatars est enregistré dans les fiches des joueurs.
const AVATARS := ["nyc_taxi", "gwen", "alien", "surfer", "snowplow", "jackie_tuning", "mechanical_spider", "michu"]
const NAMES := ["Taxi", "Gwen", "Alien", "Brice", "Chasse-neige", "Jacky", "Araignée mécanique", "Michu"]
const LEGACY := "Le profil 01 conserve ta progression et tes sauvegardes actuelles."

var _profiles: Profiles
var _editing := -1
var _avatars := ButtonGroup.new()


func _ready() -> void:
	for slot in Profiles.COUNT:
		var ticket := Ticket.new(slot)
		ticket.pressed.connect(_choose.bind(slot))
		%Slots.add_child(ticket)
	for index in Profiles.AVATAR_COUNT:
		var button := Button.new()
		button.name = "Avatar%d" % (index + 1)
		button.custom_minimum_size = Vector2(88, 88)
		button.icon = PORTRAITS[AVATARS[index]]
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.accessibility_name = NAMES[index]
		button.tooltip_text = NAMES[index]
		button.toggle_mode = true
		button.button_group = _avatars
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		button.theme_type_variation = &"MenuTile"
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			var style := StyleBoxFlat.new()
			style.set_corner_radius_all(8)
			style.set_content_margin_all(6)
			style.bg_color = Color("467076") if state == "hover" else Color("203e47")
			if "pressed" in state:
				style.bg_color = Color("ffce73")
			button.add_theme_stylebox_override(state, style)
		%Avatars.add_child(button)
	%PlayerName.max_length = Profiles.MAX_NAME
	_avatars.pressed.connect(func(avatar: Button):
		%PlayerName.focus_neighbor_bottom = %PlayerName.get_path_to(avatar))
	%PlayerName.text_submitted.connect(func(_value): _create())
	%Cancel.pressed.connect(_cancel)
	%Create.pressed.connect(_create)
	%Quit.pressed.connect(get_tree().quit)
	resized.connect(_arrange)
	_arrange()


func _arrange() -> void:
	$Center/Content/Logo.custom_minimum_size.y = 80 if size.y < 720 else 112
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("0c242d"))
	# Les lignes du réseau prolongent celles de l’affiche de chargement.
	for corner: Vector2 in [Vector2.ZERO, size]:
		var sign_axis := 1.0 if corner == Vector2.ZERO else -1.0
		for i in 2:
			var start := corner + Vector2(0, 130 + i * 14) * sign_axis
			var points := PackedVector2Array([start, start + Vector2(105 + i * 6, 0) * sign_axis,
				start + Vector2(260 + i * 6, -155) * sign_axis])
			draw_polyline(points, Color("1c4149"), 3, true)
			draw_circle(points[1], 6, Color("31636a"), true, -1, true)


func open(profiles: Profiles, create_slot := -1) -> void:
	_profiles = profiles
	show()
	if create_slot >= 0:
		_choose(create_slot)
	else:
		_show_slots()


func _show_slots(focus_slot := 0) -> void:
	_editing = -1
	var legacy := _profiles.has_legacy_progress()
	%Heading.text = "Qui prend le volant ?"
	%Feedback.text = LEGACY if legacy else ""
	%Slots.show()
	%Form.hide()
	%Cancel.hide()
	%Create.hide()
	%Quit.show()
	var focus: Button = %Quit
	for i in Profiles.COUNT:
		var profile := _profiles.get_profile(i)
		var ticket: Ticket = %Slots.get_child(i)
		ticket.display(profile, PORTRAITS[AVATARS[profile.get("avatar", i)]], legacy and i == 0)
		if not ticket.disabled and (i == focus_slot or focus == %Quit):
			focus = ticket
	focus.grab_focus()


func _choose(slot: int) -> void:
	if not _profiles.get_profile(slot).is_empty():
		selected.emit(slot)
		return
	_editing = slot
	%Heading.text = "Créer le profil %02d" % (slot + 1)
	show_edit_hint("")
	%Slots.hide()
	%Quit.hide()
	%Form.show()
	%Cancel.show()
	%Create.show()
	%Avatars.get_child(slot).button_pressed = true
	%PlayerName.text = "Joueur %d" % (slot + 1)
	%PlayerName.grab_focus()
	%PlayerName.select_all()


func _create() -> void:
	if _editing < 0:
		return
	var avatar := _avatars.get_pressed_button().get_index()
	if not _profiles.create(_editing, %PlayerName.text, avatar):
		%Feedback.text = _profiles.feedback
		%PlayerName.grab_focus()
		return
	selected.emit(_editing)


func _cancel() -> void:
	_show_slots(_editing)


func handle_input(event: InputEvent, pad: GamepadUI) -> bool:
	if _editing < 0:
		return false
	if pad.handle_text(event, %PlayerName, _avatars.get_pressed_button()):
		return true
	if event.is_action_pressed("ui_cancel"):
		_cancel()
		return true
	return false


func show_edit_hint(hint: String) -> void:
	%Feedback.text = LEGACY if hint.is_empty() and _editing == 0 and _profiles.has_legacy_progress() else hint


func show_error() -> void:
	_show_slots()
	%Feedback.text = "Impossible d’ouvrir ce profil. Choisis un autre emplacement."


func configure_menu(menu: MenuButton, active: int) -> void:
	var profile := _profiles.get_profile(active)
	menu.icon = PORTRAITS[AVATARS[profile.avatar]]
	menu.text = profile.name
	menu.accessibility_name = "%s · Changer de profil" % profile.name
	menu.tooltip_text = menu.accessibility_name
	var popup := menu.get_popup()
	popup.clear()
	popup.add_separator("Changer de profil")
	for i in Profiles.COUNT:
		if i == active:
			continue
		var other := _profiles.get_profile(i)
		if other.has("name"):
			popup.add_icon_item(PORTRAITS[AVATARS[other.avatar]], "%02d · %s" % [i + 1, other.name], i)
			popup.set_item_icon_max_width(popup.item_count - 1, 32)
		elif other.is_empty():
			var legacy := i == 0 and _profiles.has_legacy_progress()
			popup.add_item("Reprendre le profil 01" if legacy else "Créer le profil %02d" % (i + 1), i)
		else:
			popup.add_item("Profil %02d illisible" % (i + 1), i)
			popup.set_item_disabled(popup.item_count - 1, true)
	popup.add_separator()
	popup.add_item("Se déconnecter", Profiles.COUNT)
