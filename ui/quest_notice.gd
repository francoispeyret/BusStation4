extends Control
## Les tickets défilent au rythme de la conduite. Une pause fige aussi la file.

const DISPLAY := preload("res://assets/archivo-black.woff2")
const RUBIK := preload("res://assets/rubik.woff2")
const INK := Color("11262d")
const GOLD := Color("ffcb73")
const MINT := Color("78dfbd")
const IVORY := Color("fff6df")
const WIDTH := 348.0
const TEXT_X := 85.0
const TEXT_WIDTH := WIDTH - TEXT_X - 14.0
const ENTER := 0.25
const HOLD := 2.6
const EXIT := 0.32
const DURATION := ENTER + HOLD + EXIT

var _queue: Array[Dictionary] = []
var _elapsed := 0.0
var _paper := StyleBoxFlat.new()
var _title: Label
var _reward: Label


func _init() -> void:
	name = "QuestNotice"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	hide()
	_paper.bg_color = INK
	_paper.set_corner_radius_all(14)
	_paper.set_border_width_all(1)
	_paper.border_color = Color("c49f65")
	_paper.shadow_size = 9
	_paper.shadow_offset = Vector2(0, 3)
	_paper.shadow_color = Color("06141b75")
	_label(10, DISPLAY, 13, MINT).text = "QUÊTE ACCOMPLIE"
	_title = _label(32, DISPLAY, 19, IVORY)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.max_lines_visible = 2
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_reward = _label(62, RUBIK, 18, GOLD)


func _label(y: float, font: Font, px: int, color: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.focus_mode = Control.FOCUS_NONE
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.position = Vector2(TEXT_X, y)
	label.size = Vector2(TEXT_WIDTH, 22)
	add_child(label)
	return label


func push(title: String, point: bool) -> void:
	_queue.append({"title": title, "point": point})
	if _queue.size() == 1:
		modulate.a = 0.0
		_show_first()


func _show_first() -> void:
	var entry := _queue[0]
	_title.text = entry.title
	var width := DISPLAY.get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	_title.size.y = 50 if width > TEXT_WIDTH else 25
	_reward.position.y = _title.position.y + _title.size.y + 3
	_reward.text = "+1 point de talent" if entry.point else "Défi bonus"
	accessibility_name = "Quête accomplie · %s · %s" % [_title.text, _reward.text]
	size = Vector2(WIDTH, _reward.position.y + 35)
	queue_redraw()
	show()


func clear_all() -> void:
	_queue.clear()
	_elapsed = 0.0
	hide()


func advance(delta: float, reduced: bool, bottom: float) -> void:
	if _queue.is_empty():
		return
	_elapsed += maxf(0.0, delta)
	while _elapsed >= DURATION:
		_elapsed -= DURATION
		_queue.pop_front()
		if _queue.is_empty():
			clear_all()
			return
		_show_first()
	show()
	var enter := smoothstep(0.0, ENTER, _elapsed)
	var leave := smoothstep(ENTER + HOLD, DURATION, _elapsed)
	modulate.a = 1.0 if reduced else enter * (1.0 - leave)
	var slide := 0.0 if reduced else 22.0 * (1.0 - enter) + 22.0 * leave
	var area := get_parent_area_size()
	scale = Vector2.ONE * minf(1.0, maxf(1.0, area.x - 44.0) / WIDTH)
	position = (area - size * scale - Vector2(22.0 - slide, bottom)).round()


func _draw() -> void:
	draw_style_box(_paper, Rect2(Vector2.ZERO, size))
	# Ligne de prédécoupe et coupon poinçonné, incliné comme sur le logo.
	draw_dashed_line(Vector2(70, 9), Vector2(70, size.y - 9), Color("73908d"), 1.5, 4.0)
	draw_set_transform(Vector2(36, size.y * 0.5), -0.15)
	draw_rect(Rect2(-23, -15, 46, 30), GOLD)
	for side in [-1, 1]:
		draw_circle(Vector2(side * 23, 0), 4, INK, true, -1.0, true)
	draw_dashed_line(Vector2(12, -14), Vector2(12, 14), INK, 1.5, 3.0)
	draw_circle(Vector2(-4, 0), 11, INK, true, -1.0, true)
	draw_polyline(PackedVector2Array([Vector2(-10, 0), Vector2(-6, 4), Vector2(2, -4)]), MINT, 3.0, true)
