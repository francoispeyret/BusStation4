extends "res://ui/garage_panel.gd"
## Deux doubles pages. Le bilan et les commandes restent fixes au-dessus du pli.
const Career := preload("res://arcade/career.gd")
const CareerUI := preload("res://ui/career_ui.gd")
const BookLeaf := preload("res://ui/book_leaf.gd")
const BAR := Rect2(198, 43, 188, 9)
const PAPER := Color("fffbed")

var progress_summary: Label
var _achieved: Label
var _earned: Label
var arrows: Array[BaseButton] = []
var page := 0
var _completed := {}
var _records := {}
var _collections := {}
var _giants := 0
var _leaves: Array[Control] = []
var _turn: Tween
var instant := false:
	set(value):
		instant = value
		if value:
			_finish_turn()
var _bosses := CareerUI.boss_catalogue()


func _ready() -> void:
	_setup_frame("Objectifs", "Fermer les objectifs")
	_header.size.x = 185
	_header.add_theme_font_size_override("font_size", 37)
	progress_summary = _label(self, Rect2(388, 0, 86, 56), 25, TEAL, true)
	_achieved = _label(self, Rect2(191, 2, 202, 34), 19, INK, true)
	_earned = _label(self, Rect2(690, 0, 302, 56), 20, INK, true)
	for i in 2:
		var button := BaseButton.new()
		button.position = Vector2(478 + i * 148, 6)
		button.size = Vector2(56, 44)
		button.accessibility_name = "Page précédente" if i == 0 else "Page suivante"
		button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		button.focus_mode = FOCUS_ALL
		button.pressed.connect(turn.bind(-1 if i == 0 else 1))
		for event: Signal in [button.mouse_entered, button.mouse_exited, button.focus_entered, button.focus_exited]:
			event.connect(queue_redraw)
		arrows.append(button)
		add_child(button)
	visibility_changed.connect(_finish_turn)


func open(completed: Dictionary, records: Dictionary, giants: int, reduced: bool, collections: Dictionary) -> void:
	_collections = collections
	_completed = completed
	_records = records
	_giants = giants
	instant = reduced
	var count := completed.size()
	var total := Career.ids().size()
	progress_summary.text = "%d %%" % roundi(100.0 * count / total)
	_achieved.text = "%d objectifs sur %d" % [count, total]
	_earned.text = "%d / %d points de talent" % [mini(count, Career.max_points()), Career.max_points()]
	_fill(0)
	show()
	_close.grab_focus()


func _finish_turn() -> void:
	if _turn:
		_turn.custom_step(1.0)


func turn(step: int) -> void:
	if _turn or page + step not in [0, 1]:
		return
	_fill(page + step)
	arrows[0 if step > 0 else 1].grab_focus()


func _input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_pressed():
		var step := BookLeaf.direction(event)
		if step != 0:
			get_viewport().set_input_as_handled()
			turn(step)


func _fill(destination: int) -> void:
	var animate := visible and destination != page and not instant and not _leaves.is_empty()
	var old := _leaves
	_leaves = []
	page = destination
	accessibility_name = "Objectifs de carrière · %s · Page %d sur 2" % [_achieved.text, page + 1]
	for i in 2:
		arrows[i].disabled = i == page
		var leaf := Control.new()
		leaf.size = Vector2(580, 438)
		leaf.position = Vector2(i * 580, 72)
		BookLeaf.configure(leaf, i == 1)
		var rows := _rows(page, i)
		var description := PackedStringArray()
		for row: Dictionary in rows:
			var state := ""
			if row.has("id"):
				state = " · accompli" if _completed.has(row.id) else " · à faire"
			description.append(row.title + state + " " + row.get("note", ""))
		leaf.accessibility_name = "\n".join(description)
		leaf.set_meta("rows", rows)
		leaf.draw.connect(_draw_leaf.bind(leaf, i))
		add_child(leaf)
		move_child(leaf, 0)
		_leaves.append(leaf)
	if animate:
		_turn = BookLeaf.flip(old, _leaves, page == 0)
		_turn.tween_callback(func(): _turn = null)
	else:
		for leaf in old:
			leaf.hide()
			leaf.queue_free()
	queue_redraw()


func _rows(index: int, side: int) -> Array:
	var rows := []
	if index == 0 and side == 0:
		for family: String in ["tickets", "passengers", "score"]:
			var y: int = {"tickets": 32, "passengers": 116, "score": 200}[family]
			rows.append({"title": CareerUI.TITLES[family], "y": y})
			for i in Career.TARGETS[family].size():
				var mark: int = Career.TARGETS[family][i]
				var x: int = 22 + i * 104
				var line := y + 34
				if family == "score":
					x = 22 + (i % 2) * 262
					line = y + 39 + floori(i / 2.0) * 42
				rows.append({"id": Career.key(family, mark), "title": CareerUI.format_stat(mark), "x": x, "y": line})
	elif index == 0:
		rows.append({"title": "Boss vaincus", "y": 32})
		for id in _bosses:
			rows.append({"id": id, "title": _bosses[id][0], "note": _bosses[id][1], "y": 32 + 38 * rows.size()})
		rows.append({"title": "Géants", "y": 198})
		rows.append({"id": "giant", "title": "S’arrêter 1 s devant un géant", "y": 236})
		rows.append({"id": "all_giants", "title": "Voir tous les géants", "y": 274,
			"note": "%d / %d" % [Career.Giants.ALL.size() if _completed.has("all_giants") else _giants, Career.Giants.ALL.size()]})
		rows.append({"title": "Défi ULTRA", "y": 330})
		rows.append({"title": "Bats les 3 boss dans la même course.", "hint": true, "y": 368})
		rows.append({"title": "Tour 8 · À droite pour défier l’Alien à 100 %.", "hint": true, "y": 404})
	elif side == 0:
		rows.append({"title": "Pouvoirs", "y": 25})
		for i in Career.TARGETS.figures.size():
			var mark: int = Career.TARGETS.figures[i]
			rows.append(_goal("figures", "Effectuer %d figures en un même vol" % mark, 63 + 45 * i, mark))
		rows.append(_goal("airstyle", "Gagner %d pouvoirs en AIRSTYLE" % Career.TARGETS.airstyle[0], 153))
		rows.append(_goal("epic", "Gagner un ULTRA en AIRSTYLE", 198))
		for id in Career.COLLECTIONS:
			var progress: Vector2i = _collections.get(id, Vector2i(0, CareerUI.Run.AIRSTYLE_REWARDS[Career.COLLECTIONS[id]].size()))
			var current := progress.y if _completed.has(id) else progress.x
			rows.append({"id": id, "title": "Débloquer tous les ULTRA" if id == "all_epic" else "Débloquer tous les pouvoirs rares",
				"note": "%d / %d" % [current, progress.y], "y": 18 + 45 * rows.size(),
				"progress": float(current) / progress.y})
		rows.append({"title": "Danger", "y": 342})
		rows.append(_goal("collisions", "%d collisions en une course" % Career.TARGETS.collisions[0], 375))
		rows.append(_goal("speeding", "%d excès de vitesse cumulés" % Career.TARGETS.speeding[0], 414))
	else:
		var best: int = _records.get("distance", 0)
		rows.append({"title": "Distance en une course", "y": 25})
		for i in Career.TARGETS.distance.size():
			var mark: int = Career.TARGETS.distance[i]
			var row := _goal("distance", CareerUI.km(mark), 63 + 45 * floori(i / 2.0), mark)
			if _completed.has(row.id):
				best = maxi(best, mark)
			row.x = 39 + 271 * (i % 2)
			row.width = 251
			rows.append(row)
		rows[0].note = "Record · " + CareerUI.km(best)
		rows.append({"title": "Véhicules percutés", "note": "En une course", "y": 210})
		for i in Career.TARGETS.vehicles.size():
			var mark: int = Career.TARGETS.vehicles[i]
			rows.append(_goal("vehicles", "Percuter %d véhicules" % mark, 243 + 45 * i, mark))
		rows.append({"title": "Longueur d’un saut", "note": "Relances comprises", "y": 342})
		for i in Career.TARGETS.jump.size():
			var mark: int = Career.TARGETS.jump[i]
			rows.append(_goal("jump", "Sauter sur %d m" % mark, 375 + 39 * i, mark))
	return rows


func _goal(family: String, title: String, y: int, mark := 0) -> Dictionary:
	if mark == 0:
		mark = Career.TARGETS[family][0]
	var id := Career.key(family, mark)
	var current := mark if _completed.has(id) else mini(mark, _records.get(family, 0))
	var note := "%d / %d" % [current, mark]
	if family == "distance":
		note = "%d %%" % floori(100.0 * current / mark)
	elif family == "jump":
		note += " m"
	return {"id": id, "title": title, "y": y, "note": note, "progress": float(current) / mark}


func _draw_leaf(leaf: Control, side: int) -> void:
	# Les glyphes partagent le repère du papier pour pivoter autour du même axe.
	# Les coins du dossier en relief restent au-dessus de la feuille.
	var cut := 22
	var w := leaf.size.x
	var h := leaf.size.y
	leaf.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0),
		Vector2(w, h - cut), Vector2(w - cut if side else w, h),
		Vector2(0 if side else cut, h), Vector2(0, h - cut)]), PAPER)
	for i in 26:
		leaf.draw_rect(Rect2(i if side else 579 - i, 0, 1, 438), Color("8e642a", .12 * (1.0 - i / 26.0)))
	var left := 39 if side else 18
	for row: Dictionary in leaf.get_meta("rows"):
		var y: int = row.y
		var x: int = row.get("x", left)
		var end: int = x + row.get("width", 522)
		if row.get("hint", false):
			leaf.draw_string(Pixel.font(600), Vector2(x, y + 8), row.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, TEAL)
			continue
		var heading := not row.has("id")
		var done := not heading and _completed.has(row.id)
		var ink := TEAL if done else INK
		if heading and y > 45:
			leaf.draw_rect(Rect2(left, y - 25, 522, 2), RULE)
		if not heading:
			var center := Vector2(x + 10, y)
			leaf.draw_circle(center, 9, ink, done, -1 if done else 1.5, true)
			if done:
				leaf.draw_polyline(PackedVector2Array([center + Vector2(-5, 0), center + Vector2(-1, 4),
					center + Vector2(6, -4)]), PAPER, 2, true)
			x += 30
		var font := Pixel.font(700 if heading else 600)
		leaf.draw_string(font, Vector2(x, y + 8), row.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 26 if heading else 22, ink)
		if row.has("note"):
			leaf.draw_string(Pixel.font(600), Vector2(left, y + 7), row.note, HORIZONTAL_ALIGNMENT_RIGHT, end - left, 19, TEAL if done else MUTED)
		if row.has("progress"):
			var bar := Rect2(x, y + 16, end - x, 6)
			leaf.draw_style_box(Page.box(Color(TEAL, .15), 5), bar)
			if row.progress > 0.0:
				bar.size.x = maxf(8, bar.size.x * row.progress)
				leaf.draw_style_box(Page.box(TEAL, 5), bar)


func _draw() -> void:
	BookLeaf.draw_arrows(self, arrows)
	draw_string(Pixel.font(700), Vector2(534, 36), "%d / 2" % (page + 1), HORIZONTAL_ALIGNMENT_CENTER, 92, 23, INK)
	draw_style_box(Page.box(Color(INK, .18), 5), BAR)
	if not _completed.is_empty():
		draw_style_box(Page.box(TEAL, 5), Rect2(BAR.position, Vector2(BAR.size.x * _completed.size() / Career.ids().size(), BAR.size.y)))
