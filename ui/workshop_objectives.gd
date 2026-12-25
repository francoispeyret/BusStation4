extends "res://ui/garage_panel.gd"
## Vue d’ensemble en lecture seule. Les paliers et les réussites viennent du jeu.

const Career := preload("res://arcade/career.gd")
const CareerUI := preload("res://ui/career_ui.gd")
const EXTENT := Vector2(1172, 568)
const CARD := Rect2(394, 6, 778, 554)
const BAR := Rect2(0, 453, 364, 18)

var entries: Dictionary[String, Label] = {}
var progress_summary: Label
var _achieved: Label
var _earned: Label
var _completed := {}
var _groups := {}
var _tallies := {}


func _ready() -> void:
	_setup_frame(EXTENT, "Fermer les objectifs")
	_close.position = Vector2(223, 3)
	_close.size = Vector2(137, 50)
	var title := _label(self, Rect2(0, 0, 196, 54), 40, PALE, true)
	title.text = "Objectifs"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	progress_summary = _label(self, Rect2(0, 362, 364, 78), 61, MINT, true, 10)
	_achieved = _label(self, Rect2(0, 480, 364, 44), 30, PALE, true)
	_earned = _label(self, Rect2(0, 522, 364, 38), 22, PALE)

	_series("tickets", "Tickets", 46)
	_series("passengers", "Passagers", 95)
	_series("score", "Points", 162)
	_heading("boss", "Boss vaincus", 299)
	var bosses := CareerUI.boss_catalogue()
	var i := 0
	for id in bosses:
		var x := 421 + floori(i / 4.0) * 373
		var y := 339 + 35 * (i % 4)
		_entry("boss", id, bosses[id][0], x, y, 229, 21)
		var note := _text(bosses[id][1], x + 256, y, 95, 19, COOL)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		i += 1
	_heading("giant", "Arrêt spécial", 516)
	_entry("giant", "giant", "S’arrêter %d s devant un géant" % Career.STOP_SECONDS, 625, 516, 480, 22)


func _text(text: String, x: int, y: int, width: int, px: int, color: Color) -> Label:
	var label := _label(self, Rect2(x, y - 15, width, 30), px, color, false, 0)
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_fit(label, width, px)
	return label


func _heading(kind: String, title: String, y: int) -> void:
	_groups[kind] = []
	var heading := _text(title, 421, y, 195, 25, GOLD)
	heading.add_theme_font_override("font", Pixel.font(600))
	if kind in ["score", "boss"]:
		var tally := _text("", 1045, y, 100, 21, COOL)
		tally.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_tallies[kind] = tally


func _series(kind: String, title: String, y: int) -> void:
	_heading(kind, title, y)
	var marks: Array = Career.TARGETS[kind]
	for i in marks.size():
		var id := Career.key(kind, marks[i])
		var text := CareerUI.format_stat(marks[i])
		if kind == "score":
			_entry(kind, id, text, 421 + (i % 5) * 145, y + 42 + 35 * floori(i / 5.0), 116, 20)
		else:
			_entry(kind, id, text, 625 + i * 114, y, 56, 22)


func _entry(kind: String, id: String, title: String, x: int, y: int, width: int, px: int) -> void:
	var label := _text(title, x + 26, y, width, px, PALE)
	label.name = id
	entries[id] = label
	_groups[kind].append(id)


func arrange(area: Vector2) -> void:
	var factor := minf(area.x / 1280.0, area.y / 720.0)
	scale = Vector2.ONE * factor
	position = ((area - EXTENT * factor) * 0.5 + Vector2(0, 37) * factor).round()
	oversampling_with_scale = OVERSAMPLING_WITH_SCALE_ENABLED


func _has_point(point: Vector2) -> bool:
	return CARD.has_point(point) or (Rect2(Vector2.ZERO, EXTENT).has_point(point) and (point.y < 60 or point.y >= 362))


func open(completed: Dictionary) -> void:
	_completed = completed
	var count := 0
	for kind in _groups:
		var done := 0
		for id in _groups[kind]:
			var label := entries[id]
			var earned := completed.has(id)
			label.add_theme_color_override("font_color", MINT if earned else PALE)
			label.accessibility_name = label.text + (" · accompli" if earned else " · à faire")
			done += int(earned)
		if _tallies.has(kind):
			_tallies[kind].text = "%d / %d" % [done, _groups[kind].size()]
		count += done

	var total := entries.size()
	progress_summary.text = "%d %%" % roundi(100.0 * count / total)
	_achieved.text = "%d objectifs sur %d" % [count, total]
	_earned.text = "%d / %d points de talent gagnés" % [mini(count, Career.MAX_POINTS), Career.MAX_POINTS]
	accessibility_name = "Objectifs de carrière · %s · %s" % [progress_summary.text, _achieved.text]
	show()
	_close.grab_focus()
	queue_redraw()


func _draw() -> void:
	draw_style_box(Pixel.box("panel"), CARD)
	for y in [130, 269, 475]:
		draw_rect(Rect2(421, y, 724, 2), Color(PALE, 0.24))
	var filled := 0
	for id in entries:
		var corner := entries[id].position + Vector2(-26, 7)
		var done := _completed.has(id)
		draw_rect(Rect2(corner, Vector2(17, 17)), MINT if done else COOL)
		if done:
			filled += 1
			for i in 3:
				draw_rect(Rect2(corner + Vector2(2 + i * 2, 7 + i * 2), Vector2(3, 3)), Pixel.INK)
			for i in 4:
				draw_rect(Rect2(corner + Vector2(6 + i * 2, 11 - i * 2), Vector2(3, 3)), Pixel.INK)
		else:
			draw_rect(Rect2(corner + Vector2(2, 2), Vector2(13, 13)), Pixel.PLUM)
	draw_rect(BAR.grow(3), Pixel.INK)
	var step := (BAR.size.x + 3.0) / entries.size()
	for i in entries.size():
		var segment := Rect2(BAR.position + Vector2(i * step, 0), Vector2(step - 3, BAR.size.y))
		draw_rect(segment, MINT if i < filled else Pixel.PLUM)
