extends Control

signal selected(slot: int)

const Pixel := preload("res://ui/pixel.gd")
const Folder := preload("res://ui/cockpit/folder.gd")
const Page := preload("res://ui/arcade/extra_pages.gd")
const Profiles := preload("res://ui/player_profiles.gd")
const GamepadUI := preload("res://ui/gamepad_ui.gd")
const Ticket := preload("res://ui/profile_ticket.gd")
const Portrait := preload("res://ui/driver_portrait.gd")
const LEGACY := "Le profil 01 conserve ta progression et tes sauvegardes actuelles."
const SIGN_OUT := preload("res://ui/icons/sign-out.svg")
const SELECTED := preload("res://ui/icons/guidance-check-on.svg")

var _folder := Folder.new()
var _profiles: Profiles
var _editing := -1
var _existing := false
var _avatars := ButtonGroup.new()


func _ready() -> void:
	Pixel.install(theme)
	var content := $Center/Content
	content.add_child(_folder)
	content.move_child(_folder, %Form.get_index())
	_folder.arrange(content.size, false)
	Page.label(%Form.get_node("Title"), 43, 700)
	Page.label(%Form.get_node("Hint"), 21)
	for label in ["NameLabel", "AvatarLabel"]:
		Page.label(%Form.get_node(label), 27, 700, Page.TEAL)
	Pixel.label(%Feedback, 22, 600, Pixel.GOLD)
	Page.button(%Create, true, 26)
	Pixel.button(%Quit, "dark")
	Page.button(%Cancel)
	%Cancel.icon = preload("res://ui/icons/previous.svg")
	%PlayerName.add_theme_color_override("font_color", Page.INK)
	%PlayerName.add_theme_color_override("caret_color", Page.INK)
	%PlayerName.add_theme_color_override("clear_button_color", Pixel.INK)
	%PlayerName.add_theme_font_override("font", Pixel.font())
	%PlayerName.add_theme_stylebox_override("normal", Pixel.box("cream"))
	%PlayerName.add_theme_stylebox_override("focus", Pixel.box("focus"))
	resized.connect(_fit)
	_fit()
	for slot in Profiles.COUNT:
		var ticket := Ticket.new(slot)
		ticket.pressed.connect(_choose.bind(slot))
		ticket.edit.pressed.connect(_edit.bind(slot))
		%Slots.add_child(ticket)
	for index in Profiles.AVATAR_COUNT:
		_add_avatar(index)
	_link_avatars()
	%PlayerName.max_length = Profiles.MAX_NAME
	_avatars.pressed.connect(_preview)
	%PlayerName.text_submitted.connect(func(_value): _save())
	%Cancel.pressed.connect(_cancel)
	%Create.pressed.connect(_save)
	%Quit.pressed.connect(get_tree().quit)


func _fit() -> void:
	var content := $Center/Content as Control
	content.scale = Vector2.ONE * Pixel.fit(size, content.size)
	content.position = ((size - content.size * content.scale) / 2.0).round()


func _add_avatar(index: int) -> void:
	var button := Button.new()
	button.name = "Avatar%d" % (index + 1)
	button.custom_minimum_size = Vector2(102, 98)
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
	Page.button(button)
	for state in ["pressed", "hover_pressed"]:
		button.get_theme_stylebox(state).bg_color = Page.GOLD
	button.draw.connect(_mark_selected.bind(button))
	%Avatars.add_child(button)


func _mark_selected(button: Button) -> void:
	if button.button_pressed:
		button.draw_texture(SELECTED, button.size - SELECTED.get_size() - Vector2(5, 5))


func _link_avatars() -> void:
	# La croix doit suivre les rangées même pendant la rotation du papier.
	var grid: GridContainer = %Avatars
	var columns := grid.columns
	var portraits := grid.get_children()
	for i in portraits.size():
		var button: Button = portraits[i]
		if i % columns > 0:
			button.focus_neighbor_left = button.get_path_to(portraits[i - 1])
		if (i + 1) % columns != 0:
			button.focus_neighbor_right = button.get_path_to(portraits[i + 1])
		if i >= columns:
			button.focus_neighbor_top = button.get_path_to(portraits[i - columns])
		var down: Control = portraits[i + columns] if i + columns < portraits.size() else %Create
		button.focus_neighbor_bottom = button.get_path_to(down)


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
	Pixel.label(%Heading, 59, 700)
	%Heading.show()
	%Feedback.show()
	%Heading.text = "Qui prend le volant ?"
	%Feedback.text = LEGACY if legacy else ""
	$Center/Content/Logo.show()
	%Slots.show()
	%Form.hide()
	_folder.present(null, Pixel.ButtonWeight.reduced_motion)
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
	%Heading.hide()
	%Feedback.hide()
	%Form.get_node("Title").text = ("Modifier le profil %02d" if _existing else "Créer le profil %02d") % (slot + 1)
	%Create.text = "Enregistrer" if _existing else "Créer le profil"
	show_edit_hint("")
	$Center/Content/Logo.hide()
	%Slots.hide()
	%Quit.hide()
	%Form.show()
	_folder.present(%Form, Pixel.ButtonWeight.reduced_motion)
	var avatar: Button = %Avatars.get_child(profile.get("avatar", slot))
	avatar.button_pressed = true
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
		%Form.get_node("Hint").text = _profiles.feedback
		%PlayerName.grab_focus()
	elif _existing:
		_show_slots(_editing)
	else:
		_folder.present(null, true)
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
	%Form.get_node("Hint").text = LEGACY if hint.is_empty() and _editing == 0 and _profiles.has_legacy_progress() else hint


func show_error() -> void:
	_show_slots()
	%Feedback.text = "Impossible d’ouvrir ce profil. Choisis un autre emplacement."


func configure_menu(menu: MenuButton, profile: Dictionary) -> void:
	menu.icon = %Avatars.get_child(profile.avatar).icon
	menu.accessibility_name = "%s · Se déconnecter" % profile.name
	menu.tooltip_text = "Profil"
	var popup := menu.get_popup()
	popup.clear()
	popup.add_icon_item(SIGN_OUT, "Se déconnecter")
