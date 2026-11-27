extends Control
## Chiffres de l'arcade : mesure toutes les 160 ms, défilement vertical sur 135 ms.

@export var suffix := ""
@export var minimum_digits := 1
const INTERVAL := 0.16
const ROLL := 0.135
var _value := -1
var _last := -1.0
var _elapsed := ROLL
var _from := ""
var _to := "0"
var _up := true

func _ready() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE

func update_value(number: int, clock: float, animate: bool) -> void:
	var reset := clock < _last or not animate or _value < 0
	if reset or clock - _last >= INTERVAL:
		var next := _format(number)
		_last = clock
		if reset or _to != next:
			_from = next if reset else _to
			_to = next
			_up = number >= _value
			_value = number
			update_minimum_size()
		else:
			_from = _to
	_elapsed = ROLL if reset or _from == _to else clampf(clock - _last, 0, ROLL)
	if _elapsed >= ROLL:
		_from = _to
	queue_redraw()

func _format(number: int) -> String:
	var digits := str(number).pad_zeros(minimum_digits)
	var k := digits.length() - 3
	while k > 0:
		digits = digits.insert(k, " ")
		k -= 3
	return digits

func _get_minimum_size() -> Vector2:
	var font := get_theme_font("font", "Dial")
	var px := get_theme_font_size("font_size", "Dial")
	var label := _to if _to.length() >= _from.length() else _from
	var width := font.get_string_size(suffix, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var digits := label.replace(" ", "").length()
	width += digits * font.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	width += (label.length() - digits) * font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	return Vector2(ceilf(width) + 3, ceilf(font.get_height(px)) + 1)

func _draw() -> void:
	var font := get_theme_font("font", "Dial")
	var px := get_theme_font_size("font_size", "Dial")
	var ink := get_theme_color("font_color", "Label")
	var baseline := (size.y - font.get_height(px)) * 0.5 + font.get_ascent(px)
	var digit_width := font.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := 0.0
	var offset := _from.length() - _to.length()
	var t := smoothstep(0, 1, _elapsed / ROLL) * (1.0 if _up else -1.0)
	for i in _to.length():
		var glyph := _to[i]
		var old := _from[i + offset] if i + offset >= 0 and i + offset < _from.length() else ""
		if old != glyph and _elapsed < ROLL and glyph != " ":
			draw_string(font, Vector2(x, baseline - t * size.y), old, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
			draw_string(font, Vector2(x, baseline + ((1.0 if _up else -1.0) - t) * size.y), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
		else:
			draw_string(font, Vector2(x, baseline), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
		x += digit_width if glyph != " " else font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, Vector2(x, baseline), suffix, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
