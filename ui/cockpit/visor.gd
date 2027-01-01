extends Control
## Encre et commandes des deux feuilles du pare-soleil. Le papier est dans le modèle 3D.

signal close_requested
signal details_requested

const Options := preload("res://ui/cabinet_options.gd")
const Career := preload("res://arcade/career.gd")
const CareerUI := preload("res://ui/career_ui.gd")
const WorldScores := preload("res://online/world_scores.gd")
const Portrait := preload("res://ui/driver_portrait.gd")
const BossDialogue := preload("res://ui/boss_dialogue.gd")
const FONT := preload("res://assets/fonts/Quicksand-Bold.ttf")
const ICONS := preload("res://ui/cockpit/visor.svg")
const INK := Color("501f36")
const TEAL := Color("008a89")
const PAPER := Color("ffedc8")
const OCHRE := Color("965013")
const PER_PAGE := 6
const MEDALS := [Color("ffbf16"), Color("d4d9dd"), Color("ed9950")]
const PAINT := {
	"alpin": "df3531", "lagon": "04948c", "ecolier": "ffbe23", "nocturne": "5169c3",
	"imperiale": "ffa213", "belvedere": "0e6974", "lilas": "e58da8", "bivouac": "0e4f39",
	"solaire": "ffcd23", "mistral": "89a6ba", "bloc": "995932", "mue": "d37635",
	"dragon": "1cbe90", "licorne": "ff427b", "neon": "732aa2", "dragster": "e31131",
	"militaire": "657e2e", "crs": "27405b", "pompier": "f52f25",
}

var _close: Button
var _local: Button
var _global: Button
var _previous: Button
var _next: Button
var _details: Button
var _ranking := false
var _objectives: Array = []
var _completed := 0
var _footer := ""
var _page := 0
var _rows: Array = []
var _local_rows: Array = []
var _avatar: AtlasTexture
var _coach_name: Callable
var _notice := ""
# Lecture indépendante des requêtes par distance, chrono, etc. du classement détaillé.
var _world := WorldScores.new()


func _ready() -> void:
	hide()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_world)
	_world.scores_received.connect(_world_received)
	_close = _button("Close", "", Rect2(0, 0, 56, 56), close_requested.emit, "Replier la feuille")
	_close.draw.connect(_arrow.bind(_close, Vector2.UP))
	_local = _button("Local", "Local", Rect2(763, 61, 166, 57), _select.bind(false))
	_global = _button("World", "Mondial solo", Rect2(939, 61, 227, 57), _select.bind(true))
	_local.toggle_mode = true
	_global.toggle_mode = true
	_details = _button("Details", "Détails", Rect2(1045, 534, 151, 44), details_requested.emit)
	_details.add_theme_font_size_override("font_size", 25)
	_previous = _button("Previous", "", Rect2(524, 528, 62, 52), _turn.bind(-1), "Page précédente")
	_next = _button("Next", "", Rect2(714, 528, 62, 52), _turn.bind(1), "Page suivante")
	_previous.draw.connect(_arrow.bind(_previous, Vector2.LEFT))
	_next.draw.connect(_arrow.bind(_next, Vector2.RIGHT))


func _button(id: String, title: String, area: Rect2, action: Callable, hint := "") -> Button:
	var button := Button.new()
	button.name = id
	button.use_parent_material = true
	button.text = title
	button.accessibility_name = hint if title.is_empty() else title
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 29)
	button.add_theme_constant_override("outline_size", 0)
	button.add_theme_constant_override("shadow_outline_size", 0)
	var radius := 28 if title.is_empty() else 17
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var active: bool = "pressed" in state
		var face := TEAL if active else PAPER
		var style := _pill(face.lightened(0.13) if "hover" in state else face, radius)
		style.shadow_color = Color("65260666")
		style.shadow_offset = Vector2(0, 3)
		style.shadow_size = 4
		style.border_color = face.lightened(0.5)
		style.set_border_width_all(2)
		button.add_theme_stylebox_override(state, style)
		if state != "normal":
			button.add_theme_color_override("font_" + state + "_color", PAPER if active else INK)
	var ring := _pill(Color.TRANSPARENT, radius + 3)
	ring.border_color = INK
	ring.set_border_width_all(4)
	ring.set_expand_margin_all(3)
	button.add_theme_stylebox_override("focus", ring)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_focus_color", INK)
	button.position = area.position
	button.size = area.size
	button.pressed.connect(action)
	add_child(button)
	return button


func _arrow(button: Button, direction: Vector2) -> void:
	var center := button.size * 0.5
	var side := direction.orthogonal() * 11.0
	var root := center - direction * 5.0
	var points := PackedVector2Array([root - side, center + direction * 6.0, root + side])
	var color := PAPER if button.is_pressed() else INK
	button.draw_polyline(points, color, 6, true)
	for point in points:
		button.draw_circle(point, 3, color, true, -1, true)


func _open(ranking: bool) -> void:
	_ranking = ranking
	size = Vector2(1300, 610) if ranking else Vector2(740, 480)
	_close.position = Vector2(1199, 43) if ranking else Vector2(645, 26)
	for button in [_local, _global, _details, _previous, _next]:
		button.visible = ranking
	show()
	queue_redraw()


func focus_entry() -> void:
	(_local if _ranking else _close).grab_focus()


# Une direction ne doit pas sortir de la feuille vers les commandes du tableau de bord.
func _navigation(buttons: Array[Button]) -> void:
	for i in buttons.size():
		var button := buttons[i]
		var following := button.get_path_to(buttons[(i + 1) % buttons.size()])
		var previous := button.get_path_to(buttons[i - 1])
		button.focus_neighbor_right = following
		button.focus_neighbor_bottom = following
		button.focus_next = following
		button.focus_neighbor_left = previous
		button.focus_neighbor_top = previous
		button.focus_previous = previous


func open_objectives(options: Options) -> void:
	var completed := options.completed_quests
	var records := options.quest_bests
	_completed = completed.size()
	_objectives.clear()
	# La pochette résume trois séries et un défi. Le Garage affiche tout le tableau.
	for family in ["tickets", "passengers", "score"]:
		var target := Career.next_target(family, completed)
		var count: int = records.get(family, 0)
		# Avant l’enregistrement des records, seuls les paliers validés sont connus.
		for mark in Career.TARGETS[family]:
			if completed.has(Career.key(family, mark)):
				count = maxi(count, mark)
		if target == 0:
			target = Career.TARGETS[family].back()
		_objectives.append([family, CareerUI.TITLES[family], mini(count, target), target])
	var challenge := ["giant", "S’arrêter %d s devant un géant" % Career.STOP_SECONDS, int(completed.has("giant")), 1]
	var bosses := CareerUI.boss_catalogue()
	for id in bosses:
		if not completed.has(id):
			var title: String = bosses[id][0]
			if id == "boss_nyc_taxi":
				title = "le taxi new-yorkais"
			elif title.begins_with("Le ") or title.begins_with("L’"):
				title = "l" + title.substr(1)
			challenge = [id.trim_prefix("boss_"), "Battre " + title, 0, 1]
			break
	if challenge[0] == "giant" and completed.has("giant"):
		if not completed.has("all_giants"):
			challenge = ["giant", "Voir tous les géants", options.seen_giant_count, Career.Giants.ALL.size()]
		else:
			for family in ["collisions", "speeding", "figures", "airstyle", "epic", "distance", "vehicles", "jump"]:
				var goal := Career.next_target(family, completed)
				if goal > 0:
					var count := mini(records.get(family, 0), goal)
					challenge = ["danger", CareerUI.TITLES[family], count, goal]
					if family == "distance":
						challenge = ["danger", "Distance en km", floori(count / 1000.0), floori(goal / 1000.0)]
					elif family == "jump":
						challenge[1] = "Longueur d’un saut en m"
					break
			if challenge[0] == "giant":
				var collections := options.power_collections()
				for id in collections:
					if not completed.has(id):
						challenge = ["danger", CareerUI.TITLES[id], collections[id].x, collections[id].y]
						break
	_objectives.append(challenge)
	_footer = "Records solo • 1 point de talent par objectif (max. %d)" % Career.max_points()
	if _completed >= Career.max_points():
		_footer = "Records solo • %d points de talent gagnés" % Career.max_points()
	accessibility_name = "Objectifs • %d sur %d" % [_completed, Career.ids().size()]
	accessibility_description = ""
	for goal in _objectives:
		accessibility_description += "%s • %d sur %d\n" % [goal[1], goal[2], goal[3]]
	_open(false)
	_navigation([_close])


func open_scores(options: Options, coach_name: Callable, avatar := -1) -> void:
	_local_rows = options.local_scores()
	_coach_name = coach_name
	_avatar = Portrait.texture(avatar) if avatar >= 0 else null
	_open(true)
	_select(false)


func _select(world: bool) -> void:
	_local.set_pressed_no_signal(not world)
	_global.set_pressed_no_signal(world)
	accessibility_name = "Classement mondial solo sans reprise" if world else "Classement local sans reprise"
	_details.tooltip_text = "Voir les courses avec reprise et les autres classements"
	if world:
		_display([], "Chargement du classement mondial…")
		_world.fetch("score", false)
	else:
		_display(_local_rows, "Termine une course sans reprise et signe ton résultat.")


func _world_received(rows: Array, error: String, _version: String) -> void:
	if _ranking and _global.button_pressed:
		_display(rows, error if not error.is_empty() else "Aucun résultat publié pour le moment.")


func _display(rows: Array, message: String) -> void:
	_notice = message
	_rows = rows
	_page = 0
	_previous.visible = _rows.size() > PER_PAGE
	_next.visible = _previous.visible
	if _previous.visible:
		_navigation([_local, _global, _close, _previous, _next, _details])
	else:
		_navigation([_local, _global, _close, _details])
	_turn(0)


func _page_count() -> int:
	return maxi(1, ceili(float(_rows.size()) / PER_PAGE))


func _turn(offset: int) -> void:
	_page = posmod(_page + offset, _page_count())
	accessibility_description = _notice if _rows.is_empty() else ""
	for i in range(_page * PER_PAGE, mini((_page + 1) * PER_PAGE, _rows.size())):
		var row: Dictionary = _rows[i]
		accessibility_description += "%d. %s • %d points • %d m\n" % [i + 1, row.name, row.score, row.distance]
	queue_redraw()


func _draw() -> void:
	if _ranking:
		_draw_scores()
	else:
		_draw_objectives()


func _pill(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	return box


func _text(value: String, x: float, y: float, px: int, width: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	while px > 13 and FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	var baseline := y + 0.5 * (FONT.get_ascent(px) - FONT.get_descent(px))
	draw_string(FONT, Vector2(x, baseline).round(), value, align, width, px, INK)


# L’atlas vectoriel est découpé en cases de 100 unités, dont trois pour la frise.
func _icon(index: int, rect: Rect2, tint := Color.WHITE) -> void:
	var unit := ICONS.get_height()
	draw_texture_rect_region(ICONS, rect, Rect2(index * unit, 0, (3 if index == 5 else 1) * unit, unit), tint)


func _portrait(image: Texture2D, center: Vector2, radius: float) -> void:
	var points := PackedVector2Array()
	var uv := PackedVector2Array()
	var area := Rect2(Vector2.ZERO, Vector2.ONE)
	if image is AtlasTexture:
		var sheet: Vector2 = image.atlas.get_size()
		area = Rect2(image.region.position / sheet, image.region.size / sheet)
		image = image.atlas
	for i in 32:
		var offset := Vector2.from_angle(TAU * i / 32.0)
		points.append(center + offset * radius)
		uv.append(area.get_center() + 0.5 * area.size * offset)
	draw_circle(center, radius + 2.5, OCHRE, true, -1, true)
	draw_polygon(points, PackedColorArray([Color.WHITE]), uv, image)
	draw_circle(center, radius, PAPER, false, 1.8, true)


func _draw_objectives() -> void:
	_icon(0, Rect2(77, 3, 92, 83))
	_text("Objectifs", 182, 46, 56, 275)
	draw_set_transform(Vector2(554, 52), -0.10)
	draw_style_box(_pill(PAPER, 7), Rect2(-64, -28, 128, 56))
	draw_dashed_line(Vector2(-64, -28), Vector2(64, -28), OCHRE, 3, 5)
	draw_dashed_line(Vector2(-64, 28), Vector2(64, 28), OCHRE, 3, 5)
	draw_rect(Rect2(-58, -22, 116, 44), OCHRE, false, 2, true)
	_text("%d / %d" % [_completed, Career.ids().size()], -53, 0, 29, 106, HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2.ZERO)
	for line in [97, 423]:
		draw_line(Vector2(73, line), Vector2(690, line), OCHRE, 3, true)
	for i in _objectives.size():
		var row: Array = _objectives[i]
		var y := 130 + i * 79
		var icon := Rect2(78, y - 28, 99, 84)
		match row[0]:
			"tickets": _icon(1, icon)
			"passengers":
				_portrait(Portrait.texture(0), Vector2(106, y + 10), 30)
				_portrait(Portrait.texture(2), Vector2(148, y + 18), 27)
			"score": _icon(2, icon)
			"nyc_taxi": _icon(3, icon)
			"giant", "danger": _icon(0, icon)
			_: _portrait(BossDialogue.PORTRAITS[row[0]], Vector2(127, y + 12), 34)
		var value := "%s / %s" % [CareerUI.format_stat(row[2]), CareerUI.format_stat(row[3])]
		var width := minf(244, FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 29).x + 4)
		_text(row[1], 211, y, 29, 464 - width)
		_text(value, 688 - width, y, 29, width, HORIZONTAL_ALIGNMENT_RIGHT)
		var track := Rect2(211, y + 21, 477, 17)
		draw_style_box(_pill(Color("bd7624"), 9), track)
		track.position.y += 3
		track.size.y -= 3
		draw_style_box(_pill(Color("de9835"), 8), track)
		if row[2] > 0:
			track.size.x = maxf(4, track.size.x * float(row[2]) / row[3])
			draw_style_box(_pill(Color("006d73"), 8), track)
			track.position.y -= 2
			draw_style_box(_pill(TEAL, 8), track)
	_text(_footer, 71, 447, 22, 612, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_scores() -> void:
	_icon(4, Rect2(90, 37, 91, 94))
	_text("Classement", 199, 64, 54, 490)
	_text("Sans reprise", 201, 108, 25, 490)
	draw_line(Vector2(708, 118), Vector2(1182, 118), Color("9d67436e"), 3)
	for column in [["Rang", 131], ["Pilote", 307], ["Score", 570], ["Distance", 798], ["Bus", 1043]]:
		_text(column[0], column[1] - 95, 146, 30, 190, HORIZONTAL_ALIGNMENT_CENTER)
	for i in PER_PAGE + 1:
		if _rows.is_empty() and i * 2 == PER_PAGE:
			continue
		var y := 171 + i * 59
		draw_line(Vector2(70, y), Vector2(1234, y), TEAL if i == 0 else Color(TEAL, 0.55), 3 if i == 0 else 1.5)
	if _rows.is_empty():
		_text(_notice, 120, 346, 32, 1060, HORIZONTAL_ALIGNMENT_CENTER)
	for i in range(_page * PER_PAGE, mini((_page + 1) * PER_PAGE, _rows.size())):
		_draw_score(i, _rows[i], 201 + (i % PER_PAGE) * 59)
	_icon(5, Rect2(146, 517, 352, 80))
	_icon(5, Rect2(800, 517, 221, 80))
	_text("%d / %d" % [_page + 1, _page_count()], 584, 554, 29, 132, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_score(index: int, row: Dictionary, y: int) -> void:
	if _local.button_pressed and row.personal_best:
		draw_style_box(_pill(Color("ffc9439b"), 17), Rect2(69, y - 25, 1166, 50))
		if _avatar:
			_portrait(_avatar, Vector2(228, y), 26)
	if index < MEDALS.size():
		var medal: Color = MEDALS[index]
		draw_circle(Vector2(131, y + 2), 25, medal.darkened(0.55), true, -1, true)
		draw_circle(Vector2(131, y), 24, medal, true, -1, true)
		draw_circle(Vector2(131, y), 20, medal.lightened(0.6), false, 2, true)
	_text(str(index + 1), 93, y, 32, 76, HORIZONTAL_ALIGNMENT_CENTER)
	_text(row.name, 266, y, 34, 128)
	_text(CareerUI.format_stat(row.score), 454, y, 33, 232, HORIZONTAL_ALIGNMENT_CENTER)
	var km := ("%.1f" % (row.distance / 1000.0)).replace(".", ",") + " km"
	_text(km, 696, y, 32, 207, HORIZONTAL_ALIGNMENT_CENTER)
	if row.get("coach") in Options.Store.COACHES:
		var icon := Rect2(928, y - 33, 110, 67)
		_icon(8, icon, Color(PAINT.get(row.coach, "df3531")))
		_icon(9, icon)
		_text(_coach_name.call(row.coach), 1054, y, 30, 181)
	else:
		_text("—", 959, y, 31, 170, HORIZONTAL_ALIGNMENT_CENTER)
