extends Button
## Un billet par emplacement, avec accès à la modification des profils existants.

const Pixel := preload("res://ui/pixel.gd")
const COLORS := [Pixel.GOLD, Pixel.MINT, Pixel.BLUE]
const PORTRAIT := Rect2(62, 61, 172, 172)

var slot: int
var edit := Button.new()
var _title: String
var _title_size: int
var _portrait: AtlasTexture


func _init(index: int) -> void:
	slot = index
	name = "Slot%d" % (index + 1)
	custom_minimum_size = Vector2(296, 305)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	edit.name = "Edit"
	edit.theme_type_variation = &"MenuSound"
	edit.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	edit.position = Vector2(239, 11)
	edit.size = Vector2(42, 42)
	edit.icon = preload("res://ui/icons/edit-profile.svg")
	edit.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Pixel.button(edit, "dark")
	add_child(edit)


func _ready() -> void:
	add_theme_font_override("font", Pixel.button_font(self))
	focus_neighbor_top = get_path_to(edit)
	edit.focus_neighbor_bottom = edit.get_path_to(self)


func display(profile: Dictionary, portrait: AtlasTexture, legacy: bool) -> void:
	disabled = profile.has("invalid")
	_portrait = portrait if profile.has("name") else null
	edit.visible = _portrait != null
	_title = profile.get("name", "Reprendre" if legacy else "Créer un profil")
	if disabled:
		_title = "Profil illisible"
	# La place nécessaire au nom reste fixe pendant l’animation de graisse.
	_title_size = 28 if edit.visible else 23
	var bold := Pixel.font(700)
	while _title_size > 12 and bold.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, _title_size).x > 270:
		_title_size -= 1
	accessibility_name = "Profil %d · %s" % [slot + 1, _title]
	edit.accessibility_name = "Modifier le profil de %s" % _title
	edit.tooltip_text = edit.accessibility_name
	queue_redraw()


func _draw() -> void:
	var active := not disabled and (has_focus() or is_hovered())
	var ink := Pixel.INK if active else Pixel.PAPER
	var face := get_theme_font("font")
	draw_style_box(Pixel.box("gold" if active else "dark"), Rect2(Vector2.ZERO, size))
	draw_string(face, Vector2(0, 39), "Profil %02d" % (slot + 1), HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, ink)
	draw_style_box(Pixel.box("panel"), PORTRAIT)
	if disabled:
		draw_string(face, Vector2(0, 165), "?", HORIZONTAL_ALIGNMENT_CENTER, size.x, 50, Pixel.MUTED)
	elif edit.visible:
		draw_texture_rect(_portrait, PORTRAIT.grow(-6), false)
	else:
		var center := PORTRAIT.get_center()
		for axis in [Vector2.RIGHT, Vector2.DOWN]:
			draw_line(center - axis * 30, center + axis * 30, COLORS[slot], 8, true)
			for side in [-1, 1]:
				draw_circle(center + axis * 30 * side, 4, COLORS[slot], true, -1, true)
	draw_string(face, Vector2(13, 267 + _title_size * 0.34), _title, HORIZONTAL_ALIGNMENT_CENTER, 270, _title_size, ink)
