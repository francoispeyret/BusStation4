extends "res://ui/garage_panel.gd"
## Vue d’ensemble en lecture seule. Les paliers et les réussites viennent du jeu.

const Career := preload("res://arcade/career.gd")
const CareerUI := preload("res://ui/career_ui.gd")
const Card := preload("res://ui/career_card.gd")
const Talents := preload("res://ui/talent_tree.gd")
const ROUTE := preload("res://ui/icons/route.svg")
const EXTENT := Vector2(944, 564)
const TALL := Vector2(714, 778)
const LINE := Color("364660")
const TRACK := Color("40536d")
const RING := Color("8fa2be")

var entries: Dictionary[String, Label] = {}
var progress_summary: Label
var _headings := {}
var _groups := {}
var _tallies := {}
var _notes := {}
var _portrait := false
var _bar: Rect2
var _rule: Label
var _achieved: Label
var _remaining: Label
var _earned: Label
var _completed := {}
var _star := Talents.icon(Talents.STAR_ICON)


func _ready() -> void:
	_setup_frame(EXTENT, "Fermer les objectifs")
	_text("CARRIÈRE SOLO", Rect2(104, 16, 200, 22), 14, GOLD, true)
	_text("Objectifs", Rect2(28, 35, 205, 43), 31, PALE, true)
	progress_summary = _text("", Rect2(0, 19, 138, 50), 36, MINT, true)
	progress_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_achieved = _text("", Rect2(0, 19, 165, 30), 17, PALE, true)
	_remaining = _text("", Rect2(0, 19, 129, 30), 17, COOL)
	_remaining.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	_series("tickets", "Collecte", "tickets")
	_series("passengers", "Embarquement", "passagers")
	_series("score", "Score", "points")
	_heading("boss", "Boss vaincus")
	var bosses := CareerUI.boss_catalogue()
	for id in bosses:
		_entry("boss", id, bosses[id][0], bosses[id][1])
	_heading("giant", "Arrêt spécial")
	_entry("giant", "giant", "S’arrêter %d s devant un géant" % Career.STOP_SECONDS)

	_earned = _text("", Rect2(62, 0, 348, 30), 16, GOLD, true)
	_rule = _text("Chaque palier franchi compte.", Rect2(0, 0, 272, 30), 16, COOL)
	_rule.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _text(text: String, rect: Rect2, px: int, color: Color, bold := false) -> Label:
	var label := _label(self, rect, px, color, bold)
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label


func _heading(kind: String, title: String) -> void:
	_groups[kind] = []
	_headings[kind] = _text(title, Rect2(0, 0, 0, 30), 18, PALE, true)
	var count := _text("", Rect2(0, 0, 50, 30), 15, COOL)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tallies[kind] = count


func _series(kind: String, title: String, unit: String) -> void:
	_heading(kind, title)
	for mark: int in Career.TARGETS[kind]:
		_entry(kind, Career.key(kind, mark), CareerUI.format_stat(mark) + " " + unit)


func _entry(kind: String, id: String, title: String, detail := "") -> void:
	var label := _text(title, Rect2(0, 0, 0, 30), 18, PALE)
	label.name = id
	entries[id] = label
	_groups[kind].append(id)
	if not detail.is_empty():
		var note := _text(detail, Rect2(0, 0, 100, 30), 14, COOL)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_notes[id] = note


func _place(kind: String, at: Vector2, width: float, spacing := 33) -> void:
	_headings[kind].position = at + Vector2(36, 0)
	_tallies[kind].position = at + Vector2(width - 50, 0)
	var ids: Array = _groups[kind]
	var split := ceili(ids.size() * 0.5)
	for i in ids.size():
		var id: String = ids[i]
		var row := i
		var x := at.x
		if _portrait and kind == "score" and i >= split:
			x = 355
			row -= split
		var y := at.y + 38 + row * spacing
		entries[id].position = Vector2(x + 32, y)
		if _notes.has(id):
			_notes[id].position = Vector2(x + width - 100, y)


func arrange(area: Vector2) -> void:
	var available := area - Vector2(48, 48)
	# En fenêtre haute, les dix scores passent sous les autres objectifs, sur deux colonnes.
	_portrait = available.aspect() < TALL.y / EXTENT.y
	size = TALL if _portrait else EXTENT
	var right := 355 if _portrait else 585
	_place("tickets", Vector2(30, 106), 275 if _portrait else 232)
	_place("passengers", Vector2(30, 283), 275 if _portrait else 232)
	_place("boss", Vector2(right, 106), 329)
	_place("giant", Vector2(right, 415), 329)
	if _portrait:
		_place("score", Vector2(30, 513), size.x - 60, 32)
	else:
		_place("score", Vector2(309, 106), 228, 35)

	_close.position.x = size.x - 62
	_bar = Rect2(345, 56, 281, 11) if _portrait else Rect2(408, 56, 440, 11)
	progress_summary.position.x = _bar.position.x - progress_summary.size.x - (12 if _portrait else 22)
	progress_summary.add_theme_font_size_override("font_size", 29 if _portrait else 36)
	_achieved.position.x = _bar.position.x
	_remaining.position.x = _bar.end.x - _remaining.size.x
	_earned.position.y = size.y - 48
	_rule.position = Vector2(size.x - 30 - _rule.size.x, size.y - 48)
	scale = Vector2.ONE * minf(available.x / size.x, available.y / size.y)
	position = ((area - size * scale) * 0.5).round()
	# Comme dans le menu, répercuter la nouvelle échelle sur les polices des enfants.
	oversampling_with_scale = OVERSAMPLING_WITH_SCALE_DISABLED
	oversampling_with_scale = OVERSAMPLING_WITH_SCALE_ENABLED
	queue_redraw()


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
		_tallies[kind].text = "%d / %d" % [done, _groups[kind].size()]
		count += done

	var total := entries.size()
	progress_summary.text = "%d %%" % roundi(100.0 * count / total)
	_achieved.text = "%d / %d accomplis" % [count, total]
	_remaining.text = "%d à faire" % (total - count) if count < total else "Terminé !"
	_earned.text = "%d / %d points de talent gagnés" % [mini(count, Career.MAX_POINTS), Career.MAX_POINTS]
	accessibility_name = "Objectifs de carrière · %s · %s" % [progress_summary.text, _achieved.text]
	show()
	_close.grab_focus()
	queue_redraw()


func _draw() -> void:
	draw_texture(ROUTE, Vector2(30, 16))
	for y in [90, size.y - 59]:
		draw_line(Vector2(30, y), Vector2(size.x - 30, y), LINE)
	if _portrait:
		draw_line(Vector2(30, 501), Vector2(size.x - 30, 501), LINE)
		draw_line(Vector2(330, 112), Vector2(330, 482), LINE)
	else:
		for x in [285, 561]:
			draw_line(Vector2(x, 112), Vector2(x, 482), LINE)
	draw_texture_rect(_star, Rect2(29, size.y - 45, 23, 23), false, GOLD)
	var filled := 0
	for kind in _headings:
		Card.draw_icon(self, kind, false, _headings[kind].position + Vector2(-24, 15))
	for id in entries:
		var center := entries[id].position + Vector2(-20, 15)
		if _completed.has(id):
			filled += 1
			draw_circle(center, 10, MINT, true, -1.0, true)
			draw_polyline(PackedVector2Array([center + Vector2(-5, 0), center + Vector2(-1, 4),
				center + Vector2(5, -4)]), Color("10192b"), 2.2, true)
		else:
			draw_circle(center, 8.5, RING, false, 1.8, true)
	# Un segment par réussite, y compris les quatre objectifs bonus.
	var step := (_bar.size.x + 3.0) / entries.size()
	var on := plate(MINT, 3)
	var off := plate(TRACK, 3)
	for i in entries.size():
		var segment := Rect2(_bar.position + Vector2(i * step, 0), Vector2(step - 3, _bar.size.y))
		draw_style_box(on if i < filled else off, segment)
