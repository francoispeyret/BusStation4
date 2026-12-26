extends Panel
## Cadre et commandes communes aux fenêtres du Garage.

signal dismissed

const Pixel := preload("res://ui/pixel.gd")
const Page := preload("res://ui/arcade/extra_pages.gd")
const INK := Page.INK
const TEAL := Page.TEAL
const MUTED := Color("75505a")
const RULE := Color(TEAL, .34)
const EXTENT := Vector2(1160, 510)

var _close: Button
var _header: Label


func _label(parent: Control, rect: Rect2, font_size: int, tint := INK, heavy := false) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Page.label(label, font_size, 700 if heavy else 600, tint)
	parent.add_child(label)
	return label


func _fit(label: Label, width: int, px: int) -> void:
	var face := label.get_theme_font("font")
	while px > 13 and face.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	label.add_theme_font_size_override("font_size", px)
	label.size.x = width


func _setup_frame(title: String, close_text: String) -> void:
	size = EXTENT
	oversampling_with_scale = OVERSAMPLING_WITH_SCALE_ENABLED
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_header = _label(self, Rect2(0, 0, 550, 56), 42, INK, true)
	_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_header.text = title
	_close = Button.new()
	_close.name = "Close"
	_close.text = "Retour"
	_close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close.accessibility_name = close_text
	_close.position = Vector2(1000, 2)
	_close.size = Vector2(160, 52)
	Page.button(_close)
	_close.pressed.connect(dismissed.emit)
	add_child(_close)
	draw.connect(func(): draw_rect(Rect2(0, 69, EXTENT.x, 3), RULE))
