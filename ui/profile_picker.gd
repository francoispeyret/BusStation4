extends Control

signal selected(slot: int)

const Profiles := preload("res://ui/player_profiles.gd")
const GamepadUI := preload("res://ui/gamepad_ui.gd")
const Ticket := preload("res://ui/profile_ticket.gd")
const Portrait := preload("res://ui/driver_portrait.gd")
const LEGACY := "Le profil 01 conserve ta progression et tes sauvegardes actuelles."
const SIGN_OUT := preload("res://ui/icons/sign-out.svg")

var _profiles: Profiles
var _editing := -1
var _existing := false
var _avatars := ButtonGroup.new()


func _ready() -> void:
	for slot in Profiles.COUNT:
		var ticket := Ticket.new(slot)
		ticket.pressed.connect(_choose.bind(slot))
		ticket.edit.pressed.connect(_edit.bind(slot))
		%Slots.add_child(ticket)
	for index in Profiles.AVATAR_COUNT:
		_add_avatar(index)
	%PlayerName.max_length = Profiles.MAX_NAME
	_avatars.pressed.connect(_preview)
	%PlayerName.text_submitted.connect(func(_value): _save())
	%Cancel.pressed.connect(_cancel)
	%Create.pressed.connect(_save)
	%Quit.pressed.connect(get_tree().quit)


func _add_avatar(index: int) -> void:
	var button := Button.new()
	button.name = "Avatar%d" % (index + 1)
	button.custom_minimum_size = Vector2(90, 90)
	button.icon = Portrait.texture(index)
	button.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.accessibility_name = Portrait.NAMES[index]
	button.tooltip_text = Portrait.NAMES[index]
	button.toggle_mode = true
	button.button_group = _avatars
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.theme_type_variation = &"MenuTile"
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(8)
		style.set_content_margin_all(5)
		style.bg_color = Color("467076") if state == "hover" else Color("203e47")
		if "pressed" in state:
			style.bg_color = Color("ffce73")
		button.add_theme_stylebox_override(state, style)
	button.draw.connect(_mark_selected.bind(button))
	%Avatars.add_child(button)


func _mark_selected(button: Button) -> void:
	if not button.button_pressed:
		return
	var center := button.size - Vector2(9, 9)
	button.draw_circle(center, 11, Color("ffce73"), true, -1, true)
	button.draw_polyline(PackedVector2Array([center + Vector2(-5, 0), center + Vector2(-1, 4),
		center + Vector2(5, -4)]), Ticket.INK, 2.5, true)


func _preview(avatar: Button) -> void:
	%Preview.portrait = avatar.icon
	%PlayerName.focus_neighbor_bottom = %PlayerName.get_path_to(avatar)


func open(profiles: Profiles) -> void:
	_profiles = profiles
	show()
	_show_slots()


func _show_slots(focus_slot := 0) -> void:
	_editing = -1
	var legacy := _profiles.has_legacy_progress()
	%Heading.text = "Qui prend le volant ?"
	%Feedback.text = LEGACY if legacy else ""
	$Center/Content/Logo.show()
	%Slots.show()
	%Form.hide()
	%Cancel.hide()
	%Create.hide()
	%Quit.show()
	var focus: Button = %Quit
	for i in Profiles.COUNT:
		var profile := _profiles.get_profile(i)
		var ticket: Ticket = %Slots.get_child(i)
		var avatar: Button = %Avatars.get_child(profile.get("avatar", i))
		ticket.display(profile, avatar.icon, legacy and i == 0)
		if not ticket.disabled and (i == focus_slot or focus == %Quit):
			focus = ticket
	# La croix directionnelle passe d’un billet à l’autre. Haut rejoint le crayon.
	for ticket: Ticket in %Slots.get_children():
		ticket.focus_neighbor_left = _neighbor(ticket, -1)
		ticket.focus_neighbor_right = _neighbor(ticket, 1)
	focus.grab_focus()


func _neighbor(ticket: Ticket, step: int) -> NodePath:
	var index := ticket.slot + step
	while index >= 0 and index < Profiles.COUNT:
		var other: Ticket = %Slots.get_child(index)
		if not other.disabled:
			return ticket.get_path_to(other)
		index += step
	return NodePath(".")


func _choose(slot: int) -> void:
	if _profiles.get_profile(slot).is_empty():
		_show_form(slot, {})
	else:
		selected.emit(slot)


func _edit(slot: int) -> void:
	var profile := _profiles.get_profile(slot)
	if profile.has("name"):
		_show_form(slot, profile)
	else:
		show_error()


func _show_form(slot: int, profile: Dictionary) -> void:
	_editing = slot
	_existing = not profile.is_empty()
	%Heading.text = ("Modifier le profil %02d" if _existing else "Créer le profil %02d") % (slot + 1)
	%Create.text = "Enregistrer" if _existing else "Créer le profil"
	show_edit_hint("")
	$Center/Content/Logo.hide()
	%Slots.hide()
	%Quit.hide()
	%Form.show()
	%Cancel.show()
	%Create.show()
	var avatar: Button = %Avatars.get_child(profile.get("avatar", slot))
	avatar.button_pressed = true
	%Preview.accent = Ticket.COLORS[slot]
	_preview(avatar)
	%PlayerName.select_all_on_focus = not _existing
	%PlayerName.text = profile.get("name", "Joueur %d" % (slot + 1))
	%PlayerName.grab_focus()
	if _existing:
		%PlayerName.caret_column = %PlayerName.text.length()
	else:
		%PlayerName.select_all()


func _save() -> void:
	if _editing < 0:
		return
	var avatar := _avatars.get_pressed_button().get_index()
	var player_name: String = %PlayerName.text
	var saved := _profiles.update(_editing, player_name, avatar) if _existing else \
		_profiles.create(_editing, player_name, avatar)
	if not saved:
		%Feedback.text = _profiles.feedback
		%PlayerName.grab_focus()
	elif _existing:
		_show_slots(_editing)
	else:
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
	menu.icon = %Avatars.get_child(profile.avatar).icon
	menu.text = profile.name
	menu.accessibility_name = "%s · Se déconnecter" % profile.name
	menu.tooltip_text = menu.accessibility_name
	var popup := menu.get_popup()
	popup.clear()
	popup.add_icon_item(SIGN_OUT, "Se déconnecter")
