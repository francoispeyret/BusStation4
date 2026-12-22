extends Button
## Un billet par emplacement. Le portrait suggéré reste modifiable à la création.

const DISPLAY := preload("res://assets/archivo-black.woff2")
const INK := Color("10252c")
const PAPER := Color("fff1d8")
const COLORS := [Color("ffbe53"), Color("73dfbd"), Color("ff8668")]

var slot: int
var _title: String
var _portrait: Texture2D
var _empty: bool


func _init(index: int) -> void:
	slot = index
	name = "Slot%d" % (index + 1)
	custom_minimum_size = Vector2(240, 250)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())


func display(profile: Dictionary, portrait: Texture2D, legacy: bool) -> void:
	disabled = profile.has("invalid")
	_empty = profile.is_empty()
	_portrait = portrait
	_title = profile.get("name", "Reprendre" if legacy else "Créer un profil")
	if disabled:
		_title = "Profil illisible"
	accessibility_name = "Profil %d · %s" % [slot + 1, _title]
	tooltip_text = accessibility_name if not _empty else ""
	queue_redraw()


func _draw() -> void:
	var active := not disabled and (has_focus() or is_hovered())
	var accent: Color = COLORS[slot] if not disabled else Color("85979a")
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(15)
	box.bg_color = accent if active else PAPER
	if active:
		box.border_color = accent
		box.set_border_width_all(2)
		box.draw_center = false
		draw_style_box(box, Rect2(Vector2.ZERO, size).grow(6))
		box.draw_center = true
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	box.bg_color = Color("193740")
	box.border_color = accent if active else Color("36555c")
	box.set_border_width_all(2)
	box.corner_radius_bottom_left = 0
	box.corner_radius_bottom_right = 0
	var split := size.y - 62
	draw_style_box(box, Rect2(0, 0, size.x, split))
	draw_string(DISPLAY, Vector2(0, 29), "PROFIL  %02d" % (slot + 1), HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, accent)
	var center := Vector2(size.x * 0.5, (split + 34) * 0.5)
	var radius := 61.0
	draw_circle(center, radius + 4, accent, true, -1.0, true)
	# Le portrait est découpé en disque, y compris pour les sources non transparentes.
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 64:
		var direction := Vector2.from_angle(i * TAU / 64)
		points.append(center + direction * radius)
		uv.append((Vector2.ONE + direction) * 0.5)
	draw_polygon(points, PackedColorArray([Color.WHITE]), uv, _portrait)
	if _empty:
		var badge := center + Vector2(46, 41)
		draw_circle(badge, 21, box.bg_color, true, -1, true)
		draw_circle(badge, 17, accent, true, -1, true)
		for axis in [Vector2.RIGHT, Vector2.DOWN]:
			draw_line(badge - axis * 8, badge + axis * 8, INK, 3.0, true)
	for x in [0.0, size.x]:
		draw_circle(Vector2(x, split), 9, Color("0c242d"), true, -1.0, true)
	draw_dashed_line(Vector2(15, split), Vector2(size.x - 15, split), Color("866c48"), 1.5, 6)
	var font_size := 19
	while font_size > 12 and DISPLAY.get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > size.x - 16:
		font_size -= 1
	draw_string(DISPLAY, Vector2(8, split + 31 + font_size * 0.36), _title, HORIZONTAL_ALIGNMENT_CENTER,
		size.x - 16, font_size, INK)
