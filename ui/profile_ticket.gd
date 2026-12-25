extends Button
## Un billet par emplacement, avec accès à la modification des profils existants.

const Pixel := preload("res://ui/pixel.gd")
const COLORS := [Pixel.GOLD, Pixel.MINT, Pixel.BLUE]
const PORTRAIT := Rect2(62, 61, 172, 172)

var slot: int
var edit := Button.new()
var _title: String
var _portrait: AtlasTexture


func _init(index: int) -> void:
	slot = index
	name = "Slot%d" % (index + 1)
	custom_minimum_size = Vector2(296, 305)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	texture_filter = TEXTURE_FILTER_NEAREST
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	edit.name = "Edit"
	edit.theme_type_variation = &"MenuSound"
	edit.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	edit.position = Vector2(237, 16)
	edit.size = Vector2(42, 42)
	Pixel.button(edit)
	edit.draw.connect(_pencil)
	add_child(edit)


func _ready() -> void:
	focus_neighbor_top = get_path_to(edit)
	edit.focus_neighbor_bottom = edit.get_path_to(self)


func display(profile: Dictionary, portrait: AtlasTexture, legacy: bool) -> void:
	disabled = profile.has("invalid")
	_portrait = portrait if profile.has("name") else null
	edit.visible = _portrait != null
	_title = profile.get("name", "Reprendre" if legacy else "Créer un profil")
	if disabled:
		_title = "Profil illisible"
	accessibility_name = "Profil %d · %s" % [slot + 1, _title]
	edit.accessibility_name = "Modifier le profil de %s" % _title
	edit.tooltip_text = edit.accessibility_name
	queue_redraw()


func _draw() -> void:
	var active := not disabled and (has_focus() or is_hovered())
	var ink := Pixel.INK if active else Pixel.PAPER
	draw_style_box(Pixel.box("gold" if active else "dark"), Rect2(Vector2.ZERO, size))
	draw_string(Pixel.font(), Vector2(0, 43), "PROFIL %02d" % (slot + 1), HORIZONTAL_ALIGNMENT_CENTER, size.x, 24, ink)
	draw_rect(PORTRAIT, Pixel.INK if edit.visible else Pixel.PLUM)
	if disabled:
		draw_string(Pixel.font(), Vector2(0, 165), "?", HORIZONTAL_ALIGNMENT_CENTER, size.x, 58, Pixel.MUTED)
	elif edit.visible:
		draw_texture_rect(_portrait, PORTRAIT.grow(-5), false)
	else:
		draw_rect(Rect2(141, 109, 14, 76), COLORS[slot])
		draw_rect(Rect2(110, 140, 76, 14), COLORS[slot])
	var height := 34 if edit.visible else 28
	var face := Pixel.font(700)
	while height > 12 and face.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x > 270:
		height -= 1
	draw_string(face, Vector2(13, 266 + height * 0.34), _title, HORIZONTAL_ALIGNMENT_CENTER, 270, height, ink)


func _pencil() -> void:
	for i in 10:
		var dot := Vector2(11 + i * 2, 27 - i * 2)
		edit.draw_rect(Rect2(dot, Vector2(6, 6)), Pixel.INK)
	for i in 9:
		var color := Pixel.GOLD if i < 6 else (Pixel.PAPER if i == 6 else Pixel.RED)
		edit.draw_rect(Rect2(13 + i * 2, 29 - i * 2, 4, 4), color)
	edit.draw_rect(Rect2(9, 31, 4, 4), Pixel.INK)
