extends Panel
## Cadre et commandes communes aux fenêtres du Garage.

signal dismissed

const Pixel := preload("res://ui/pixel.gd")
const GOLD := Pixel.GOLD
const PALE := Pixel.PAPER
const COOL := Pixel.MUTED
const MINT := Pixel.MINT

var _close: Button


func _label(parent: Control, rect: Rect2, font_size: int, tint: Color, heavy := false, outline := 7) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Pixel.label(label, font_size, 700 if heavy else 500, tint, outline)
	parent.add_child(label)
	return label


func _fit(label: Label, width: int, px: int) -> void:
	var face := label.get_theme_font("font")
	while px > 13 and face.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	label.add_theme_font_size_override("font_size", px)
	label.size.x = width


func _setup_frame(extent: Vector2, close_text: String) -> void:
	size = extent
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_close = Button.new()
	_close.name = "Close"
	_close.text = "Retour"
	_close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close.accessibility_name = close_text
	_close.position = Vector2(1012, 0)
	_close.size = Vector2(160, 52)
	Pixel.button(_close, "cream", 24)
	_close.pressed.connect(dismissed.emit)
	add_child(_close)
