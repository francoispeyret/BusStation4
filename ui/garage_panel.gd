extends Panel
## Cadre et commandes communes aux fenêtres du Garage.

signal dismissed

const DISPLAY := preload("res://assets/archivo-black.woff2")
const GOLD := Color("ffbf52")
const PALE := Color("fffaef")
const COOL := Color("b8c5dd")
const MINT := Color("68ecc4")
const ORANGE := Color("ff722c")

var _close: Button


static func plate(color: Color, radius: int, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	if border.a > 0.0:
		box.set_border_width_all(2)
		box.border_color = border
	return box


# Le contour est dessiné à l’extérieur du bouton. Ajouter ce décalage
# au rayon du fond pour que les deux arcs partagent le même centre.
func _fit_focus(button: Button) -> void:
	var fill := button.get_theme_stylebox("normal") as StyleBoxFlat
	var ring: StyleBoxFlat = button.get_theme_stylebox("focus").duplicate()
	ring.set_corner_radius_all(fill.corner_radius_top_left + roundi(ring.expand_margin_left))
	button.add_theme_stylebox_override("focus", ring)


func _label(parent: Control, rect: Rect2, font_size: int, tint: Color, heavy := false) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", tint)
	if heavy:
		label.add_theme_font_override("font", DISPLAY)
	parent.add_child(label)
	return label


func _setup_frame(extent: Vector2, close_text: String) -> void:
	size = extent
	var panel := plate(Color("10192bfa"), 22, Color("43516a"))
	panel.shadow_color = Color("050c1b96")
	panel.shadow_size = 24
	add_theme_stylebox_override("panel", panel)
	_close = Button.new()
	_close.name = "Close"
	_close.text = "×"
	_close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close.accessibility_name = close_text
	_close.position = Vector2(size.x - 62, 18)
	_close.size = Vector2(42, 42)
	_close.add_theme_font_size_override("font_size", 26)
	_close.add_theme_stylebox_override("normal", plate(Color("29374e"), 21))
	_close.add_theme_stylebox_override("hover", plate(Color("405573"), 21))
	_close.add_theme_stylebox_override("pressed", plate(Color("1d2b41"), 21))
	_close.pressed.connect(dismissed.emit)
	add_child(_close)
	_fit_focus(_close)
