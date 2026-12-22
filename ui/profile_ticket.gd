extends Button
## Un billet par emplacement, avec accès à la modification des profils existants.

const Portrait := preload("res://ui/driver_portrait.gd")
const DISPLAY := preload("res://assets/archivo-black.woff2")
const INK := Color("10252c")
const PAPER := Color("fff1d8")
const COLORS := [Color("ffbf55"), Color("73dfbd"), Color("ff896c")]

var slot: int
var edit := Button.new()
var _title: String
var _portrait := Portrait.new()


func _init(index: int) -> void:
	slot = index
	name = "Slot%d" % (index + 1)
	custom_minimum_size = Vector2(250, 286)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	_portrait.position = Vector2(45, 50)
	_portrait.size = Vector2(160, 160)
	_portrait.accent = COLORS[index]
	add_child(_portrait)
	edit.name = "Edit"
	edit.theme_type_variation = &"MenuSound"
	edit.icon = preload("res://ui/icons/edit-profile.svg")
	edit.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	edit.position = Vector2(196, 10)
	edit.size = Vector2(44, 38)
	add_child(edit)


func _ready() -> void:
	focus_neighbor_top = get_path_to(edit)
	edit.focus_neighbor_bottom = edit.get_path_to(self)


func display(profile: Dictionary, portrait: AtlasTexture, legacy: bool) -> void:
	disabled = profile.has("invalid")
	_portrait.add_badge = profile.is_empty()
	_portrait.portrait = portrait
	_portrait.visible = not disabled
	edit.visible = profile.has("name")
	_title = profile.get("name", "Reprendre" if legacy else "Créer un profil")
	if disabled:
		_title = "Profil illisible"
	accessibility_name = "Profil %d · %s" % [slot + 1, _title]
	edit.accessibility_name = "Modifier le profil de %s" % _title
	edit.tooltip_text = edit.accessibility_name
	queue_redraw()


func _draw() -> void:
	var active := not disabled and (has_focus() or is_hovered())
	var accent: Color = COLORS[slot] if not disabled else Color("85979a")
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(16)
	box.bg_color = Color("143542") if active else Color("102b38")
	box.border_color = accent if active else Color("36555c")
	box.set_border_width_all(3 if active else 1)
	box.shadow_color = Color("03152299")
	box.shadow_size = 12
	box.shadow_offset = Vector2(0, 5)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	box.shadow_size = 0
	box.bg_color = accent if active else PAPER
	box.set_border_width_all(0)
	box.corner_radius_top_left = 0
	box.corner_radius_top_right = 0
	var split := size.y - 62
	draw_style_box(box, Rect2(0, split, size.x, size.y - split))
	draw_string(DISPLAY, Vector2(0, 35), "PROFIL  %02d" % (slot + 1), HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, accent)
	if disabled:
		draw_string(DISPLAY, Vector2(0, 145), "?", HORIZONTAL_ALIGNMENT_CENTER, size.x, 58, accent)
	for x in [0.0, size.x]:
		draw_circle(Vector2(x, split), 9, INK, true, -1.0, true)
	draw_dashed_line(Vector2(15, split + 2), Vector2(size.x - 15, split + 2), Color("866c48"), 1.5, 6)
	var font_size := 21
	while font_size > 12 and DISPLAY.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > size.x - 20:
		font_size -= 1
	draw_string(DISPLAY, Vector2(10, split + 31 + font_size * 0.36), _title, HORIZONTAL_ALIGNMENT_CENTER,
		size.x - 20, font_size, INK)
