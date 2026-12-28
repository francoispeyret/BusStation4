extends Control
## Carte de progression dans l’espace libre de la pause et du bilan solo.

const MenuLayout := preload("res://ui/menu_layout.gd")
const Pixel := preload("res://ui/pixel.gd")
var DISPLAY := Pixel.font(700)
var BODY := Pixel.font(500)
const ICONS := {
	"figures": preload("res://ui/icons/express-power.svg"),
	"jump": preload("res://ui/icons/express-power.svg"),
	"distance": preload("res://ui/icons/express-gauge.svg"),
	"airstyle": preload("res://ui/icons/express-power.svg"),
	"epic": preload("res://ui/icons/express-trophy.svg"),
	"passengers": preload("res://ui/icons/express-duo.svg"),
	"score": preload("res://ui/icons/express-trophy.svg"),
	"boss": preload("res://ui/icons/express-flag.svg"),
}
const INK := Pixel.PLUM
const IVORY := Pixel.PAPER
const MINT := Pixel.MINT
const GOLD := Pixel.GOLD
const MIST := Color("b9cecc")
const TRACK := Color("664666")
const WIDTH := 374.0
const ROW_HEIGHT := 66.0
const BAR_WIDTH := 284.0

var _heading := ""
var _stamp := ""
var _rows: Array = []
var _footer := ""


func _init() -> void:
	name = "CareerCard"
	oversampling_with_scale = OVERSAMPLING_WITH_SCALE_ENABLED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	hide()


func content(heading: String, count: int, total: int, rows: Array, footer: String) -> void:
	_heading = heading
	_stamp = "%d / %d" % [count, total]
	_rows = rows
	_footer = footer
	accessibility_name = "Carrière solo · %s · %s" % [heading, _stamp]
	var details := PackedStringArray()
	for row: Array in rows:
		details.append("%s · %s" % [row[1], row[2]])
	details.append(footer)
	accessibility_description = "\n".join(details)
	size = Vector2(WIDTH, 158.0 + ROW_HEIGHT * rows.size())
	queue_redraw()


func arrange(menu: MenuLayout) -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var screen := get_parent_area_size()
	# En portrait, le rail est agrandi et surplombe la carte.
	var edge := menu.board.get_rect().end * menu.scale
	var top := edge.y + 12.0 if menu.portrait else 24.0
	var bottom := screen.y - (12.0 if menu.portrait else 24.0)
	var width := screen.x - 48.0 - (0.0 if menu.portrait else edge.x)
	var factor := minf(width / size.x, (bottom - top) / size.y)
	scale = Vector2.ONE * clampf(factor, 0.01, menu.scale.x * 1.28)
	var extent := size * scale
	if menu.portrait:
		position = (Vector2(screen.x - extent.x, top + bottom - extent.y) * 0.5).round()
	else:
		var y := clampf((screen.y - extent.y) * 0.5, top, bottom - extent.y)
		position = Vector2(screen.x - extent.x - 54.0 * menu.scale.x, y).round()


func _box(rect: Rect2, color: Color, radius: int) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	draw_style_box(box, rect)


func _text(text: String, at: Vector2, px: int, color: Color, width: float, bold := false, right := false) -> void:
	var font := DISPLAY if bold else BODY
	var length := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	while length > width and px > 11:
		px -= 1
		length = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if right:
		at.x -= length
	draw_string(font, at.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


static func draw_icon(canvas: CanvasItem, kind: String, done: bool, at: Vector2) -> void:
	canvas.draw_set_transform(at)
	if done:
		canvas.draw_circle(Vector2.ZERO, 14, MINT, true, -1, true)
		canvas.draw_polyline(PackedVector2Array([Vector2(-7, 0), Vector2(-2, 5), Vector2(7, -6)]), INK, 2.7, true)
	elif kind in ["collisions", "vehicles", "speeding"]:
		canvas.draw_polyline(PackedVector2Array([Vector2(0, -13), Vector2(14, 11), Vector2(-14, 11), Vector2(0, -13)]), GOLD, 2, true)
		canvas.draw_line(Vector2(0, -5), Vector2(0, 3), GOLD, 2)
		canvas.draw_circle(Vector2(0, 7), 1.5, GOLD)
	elif kind == "tickets":
		canvas.draw_set_transform(at, -0.16)
		var ticket := StyleBoxFlat.new()
		ticket.bg_color = GOLD
		ticket.set_corner_radius_all(2)
		canvas.draw_style_box(ticket, Rect2(-13, -8, 26, 16))
		for edge in [-13, 13]:
			canvas.draw_circle(Vector2(edge, 0), 2.6, INK, true, -1, true)
		canvas.draw_dashed_line(Vector2(5, -8), Vector2(5, 8), INK, 1.3, 2.0)
	elif kind == "giant":
		var path := PackedVector2Array([
			Vector2(-12, 10), Vector2(-11, 3), Vector2(-6, 1), Vector2(-9, -7), Vector2(-4, -12),
			Vector2(6, -12), Vector2(10, -6), Vector2(10, -1), Vector2(7, -1), Vector2(5, 3),
			Vector2(12, 5), Vector2(13, 10), Vector2(-12, 10),
		])
		canvas.draw_polyline(path, GOLD, 2, true)
		canvas.draw_line(Vector2(-4, -5), Vector2(-1, -5), GOLD, 2)
		canvas.draw_line(Vector2(3, -5), Vector2(6, -5), GOLD, 2)
	elif kind in ICONS:
		canvas.draw_texture_rect(ICONS[kind], Rect2(-13, -13, 26, 26), false)
	canvas.draw_set_transform(Vector2.ZERO)


func _row(y: float, data: Array) -> void:
	var title: String = data[1]
	var detail: String = data[2]
	var progress: float = data[3]
	var done: bool = data[4]
	draw_icon(self, data[0], done, Vector2(37, y + 32))
	if progress < 0.0 or done:
		_text(title, Vector2(66, y + 27), 17, IVORY, BAR_WIDTH, true)
		_text(detail, Vector2(66, y + 49), 15, MINT if done else MIST, BAR_WIDTH)
		return

	# Les scores à plusieurs millions passent à la ligne au-dessus de la jauge.
	var length := BODY.get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	var bar_y := y + 37.0
	if length > 110:
		_text(title, Vector2(66, y + 20), 16, IVORY, BAR_WIDTH, true)
		_text(detail, Vector2(66, y + 39), 15, MINT, BAR_WIDTH)
		bar_y = y + 46.0
	else:
		_text(title, Vector2(66, y + 25), 16, IVORY, BAR_WIDTH - length - 11.0, true)
		_text(detail, Vector2(350, y + 25), 15, MINT, 110, false, true)
	_box(Rect2(66, bar_y, BAR_WIDTH, 7), TRACK, 4)
	if progress > 0.0:
		_box(Rect2(66, bar_y, clampf(BAR_WIDTH * progress, 7.0, BAR_WIDTH), 7), MINT, 4)


func _draw() -> void:
	draw_style_box(Pixel.box("panel"), Rect2(Vector2.ZERO, size))
	_text("CARRIÈRE SOLO", Vector2(24, 33), 13, GOLD, 242, true)
	_text(_heading, Vector2(23, 69), 29, IVORY, 235, true)
	_box(Rect2(268, 30, 83, 37), Color("47314a"), 10)
	_text(_stamp, Vector2(339, 55), 16, MINT, 60, true, true)
	draw_line(Vector2(24, 88), Vector2(350, 88), TRACK, 1)
	var y := 90.0
	for row: Array in _rows:
		_row(y, row)
		y += ROW_HEIGHT

	draw_dashed_line(Vector2(15, y + 3), Vector2(359, y + 3), Color("668286"), 1.35, 5.0)
	for x in [0.0, WIDTH]:
		draw_circle(Vector2(x, y + 3), 6, Color("07161c"), true, -1, true)
	draw_circle(Vector2(37, y + 34), 13, GOLD, true, -1, true)
	draw_line(Vector2(37, y + 27), Vector2(37, y + 41), INK, 3)
	draw_line(Vector2(30, y + 34), Vector2(44, y + 34), INK, 3)
	_text(_footer, Vector2(62, y + 40), 16, GOLD, 292, true)
