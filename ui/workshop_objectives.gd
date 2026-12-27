extends "res://ui/garage_panel.gd"
## Vue d’ensemble en lecture seule. Les paliers et les réussites viennent du jeu.

const Career := preload("res://arcade/career.gd")
const CareerUI := preload("res://ui/career_ui.gd")
const BAR := Rect2(248, 42, 212, 10)

var entries: Dictionary[String, Label] = {}
var progress_summary: Label
var _achieved: Label
var _earned: Label
var _completed := {}
var _groups := {}
var _tallies := {}


func _ready() -> void:
	_setup_frame("Objectifs", "Fermer les objectifs")
	_header.size.x = 225
	progress_summary = _label(self, Rect2(470, 0, 92, 56), 27, TEAL, true)
	_achieved = _label(self, Rect2(240, 2, 228, 34), 21, INK, true)
	_earned = _label(self, Rect2(600, 0, 378, 56), 22, INK, true)
	_series("tickets", "Tickets", 98)
	_series("passengers", "Passagers", 140)
	_series("score", "Points", 187)
	_heading("boss", "Boss vaincus", 613, 98)
	var bosses := CareerUI.boss_catalogue()
	var i := 0
	for id in bosses:
		var y := 138 + 32 * i
		_entry("boss", id, bosses[id][0], 613, y, 366, 21)
		var note := _text(bosses[id][1], 1014, y, 146, 19, MUTED)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		i += 1
	_heading("giant", "Géants", 613, 410)
	_entry("giant", "giant", "S’arrêter %d s devant un géant" % Career.STOP_SECONDS, 613, 446, 510, 21)
	_entry("giant", "all_giants", "Voir les %d géants" % Career.Giants.ALL.size(), 613, 481, 510, 21)
	_heading("danger", "Danger", 0, 410)
	_entry("danger", "collisions_100", "100 collisions en une course", 0, 446, 510, 21)
	_entry("danger", "speeding_100", "100 excès de vitesse cumulés", 0, 481, 510, 21)


func _text(text: String, x: int, y: int, width: int, px: int, color: Color) -> Label:
	var label := _label(self, Rect2(x, y - 15, width, 30), px, color)
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_fit(label, width, px)
	return label


func _heading(kind: String, title: String, x: int, y: int) -> void:
	_groups[kind] = []
	var heading := _text(title, x, y, 160, 24, INK)
	heading.add_theme_font_override("font", Pixel.font(700))
	if kind in ["score", "boss"]:
		var tally := _text("", x + 447, y, 100, 21, MUTED)
		tally.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_tallies[kind] = tally


func _series(kind: String, title: String, y: int) -> void:
	_heading(kind, title, 0, y)
	var marks: Array = Career.TARGETS[kind]
	for i in marks.size():
		var id := Career.key(kind, marks[i])
		var text := CareerUI.format_stat(marks[i])
		if kind == "score":
			_entry(kind, id, text, (i % 2) * 273, y + 36 + 32 * floori(i / 2.0), 216, 22)
		else:
			_entry(kind, id, text, 164 + i * 78, y, 46, 21)


func _entry(kind: String, id: String, title: String, x: int, y: int, width: int, px: int) -> void:
	var label := _text(title, x + 26, y, width, px, INK)
	label.name = id
	entries[id] = label
	_groups[kind].append(id)


func open(completed: Dictionary) -> void:
	_completed = completed
	var count := 0
	for kind in _groups:
		var done := 0
		for id in _groups[kind]:
			var label := entries[id]
			var earned := completed.has(id)
			label.add_theme_color_override("font_color", TEAL if earned else INK)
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
	draw_rect(Rect2(0, 163, 547, 2), RULE)
	draw_rect(Rect2(0, 383, 547, 2), RULE)
	draw_rect(Rect2(613, 383, 547, 2), RULE)
	var filled := 0
	for id in entries:
		var center := entries[id].position + Vector2(-17, 15)
		if _completed.has(id):
			filled += 1
			draw_circle(center, 9.0, TEAL, true, -1, true)
			draw_polyline(PackedVector2Array([
				center + Vector2(-4, 0), center + Vector2(-1, 3), center + Vector2(5, -4)
			]), Page.CREAM, 2, true)
		else:
			draw_circle(center, 8.0, MUTED, false, 1.5, true)
	draw_style_box(Page.box(Color(INK, .18), 5), BAR)
	if filled > 0:
		draw_style_box(Page.box(TEAL, 5), Rect2(BAR.position, Vector2(BAR.size.x * filled / entries.size(), BAR.size.y)))
