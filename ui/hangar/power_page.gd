extends Control
## Une face de la feuille. L’illustration et les textes tournent ensemble.
const Catalogue := preload("res://ui/hangar/power_catalogue.gd")
const Pixel := preload("res://ui/pixel.gd")
const Choice := preload("res://ui/hangar/choice.gd")
const ICONS := preload("res://ui/pickup_popup.gd").ICONS
const INK := Color("46233e")
const TEAL := Color("007979")
const PAPER := Color("fffbed")
const WIDTH := 660
const HEIGHT := 496

var right: bool
var entries: Array
var detail: String
var locked: Array
var hot := ""
var face := ShaderMaterial.new()


func _init(second: bool) -> void:
	right = second
	size = Vector2(WIDTH, HEIGHT)
	position = Vector2(836 if right else 176, 298)
	mouse_filter = MOUSE_FILTER_IGNORE
	face.shader = preload("res://ui/hangar/leaf.gdshader")
	face.set_shader_parameter("hinge", 0.0 if right else float(WIDTH))
	material = face


func center(i: int) -> Vector2:
	if entries.size() == 1:
		return size * .5
	return Vector2(186 + i % 2 * 288, 133 + floori(i / 2.0) * 230)


func _draw() -> void:
	var paper := Choice.frame(PAPER, Color.TRANSPARENT, 0, 0)
	if right:
		paper.corner_radius_bottom_right = 17
	else:
		paper.corner_radius_bottom_left = 17
	draw_style_box(paper, Rect2(Vector2.ZERO, size))
	for i in 26:
		draw_rect(Rect2(i if right else WIDTH - 1 - i, 0, 1, HEIGHT),
			Color("8e642a", .12 * (1.0 - i / 26.0)))
	if not detail.is_empty():
		if right:
			_description(Catalogue.CARDS[detail])
		else:
			_icon(detail, size * .5, 385, false)
		return
	for i in entries.size():
		var kind: String = entries[i]
		var closed := kind in locked
		var point := center(i)
		var extent := 201.0 if entries.size() == 1 else 140.0
		_icon(kind, point - Vector2(0, 14), extent * (1.07 if hot == kind and not closed else 1.0), closed)
		if closed:
			_padlock(point, hot == kind)
		var title: String = "Verrouillé" if closed else Catalogue.CARDS[kind][0]
		draw_string(Pixel.font(700), point + Vector2(-135, extent * .5 + 11), title,
			HORIZONTAL_ALIGNMENT_CENTER, 270, 22, INK)


func _icon(kind: String, point: Vector2, width: float, closed: bool) -> void:
	var rect := Rect2(point - Vector2.ONE * width * .5, Vector2.ONE * width)
	if not closed:
		draw_texture_rect(ICONS[kind], Rect2(rect.position + Vector2(0, 5), rect.size), false, Color("30143438"))
	draw_texture_rect(ICONS[kind], rect, false, Color(Color.WHITE, .28 if closed else 1.0))


func _padlock(point: Vector2, hovered: bool) -> void:
	var tint := Color("41243f") if hovered else Color("553d56")
	var arch := point - Vector2(0, 31)
	draw_arc(arch, 16, PI, TAU, 24, tint, 6, true)
	for x in [-16, 16]:
		draw_line(arch + Vector2(x, -1), arch + Vector2(x, 24), tint, 6, true)
	var body := Choice.frame(tint, Color.TRANSPARENT, 9, 0)
	body.shadow_color = Color("28132f55")
	body.shadow_size = 4
	body.shadow_offset = Vector2(0, 3)
	draw_style_box(body, Rect2(point - Vector2(28, 12), Vector2(56, 48)))
	draw_circle(point + Vector2(0, 12), 5.5, Color("ffdc7f") if hovered else PAPER, true, -1, true)


func _description(card: Array) -> void:
	var font := Pixel.font(700)
	var stats: Dictionary = card[2]
	var text_height := font.get_multiline_string_size(card[1], HORIZONTAL_ALIGNMENT_CENTER, 560, 25).y
	var y := (HEIGHT - (102 + text_height + stats.size() * 54)) * .5
	draw_string(font, Vector2(40, y + 38), card[0], HORIZONTAL_ALIGNMENT_CENTER, 580, 43, TEAL)
	draw_multiline_string(font, Vector2(50, y + 96), card[1], HORIZONTAL_ALIGNMENT_CENTER, 560, 25, -1, INK)
	y += 100 + text_height
	draw_style_box(Choice.frame(Color("ffefcf"), Color.TRANSPARENT, 16, 0),
		Rect2(50, y, 560, 16 + stats.size() * 54))
	y += 8
	for label: String in stats:
		draw_string(font, Vector2(74, y + 35), label, HORIZONTAL_ALIGNMENT_LEFT, 512, 23, INK)
		draw_string(font, Vector2(74, y + 35), stats[label], HORIZONTAL_ALIGNMENT_RIGHT, 512, 23, TEAL)
		y += 54
		if label != stats.keys().back():
			draw_line(Vector2(74, y), Vector2(586, y), Color("dcbf98"))
