extends VBoxContainer
## Chaque ligne, vignette comprise, est un seul bouton de chargement.

signal load_requested(id: String)

const Page := preload("res://ui/arcade/extra_pages.gd")
const Pixel := preload("res://ui/pixel.gd")
const CareerUI := preload("res://ui/career_ui.gd")
const CoopSession := preload("res://arcade/coop_session.gd")

@onready var rows: VBoxContainer = $Scroll/Inset/Rows


func _ready() -> void:
	hidden.connect(_clear_rows)
	Page.label($Notice, 27, 600)
	$Notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	$Notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rows.add_theme_constant_override("separation", 10)


func _clear_rows() -> void:
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()


func prepare(entries: Array, coop: bool) -> Button:
	_clear_rows()
	$Scroll.scroll_vertical = 0
	$Notice.visible = entries.is_empty()
	$Notice.size_flags_vertical = SIZE_EXPAND_FILL if entries.is_empty() else SIZE_SHRINK_BEGIN
	$Scroll.visible = not entries.is_empty()
	if entries.is_empty():
		var mode := "en coop locale" if coop else "solo"
		$Notice.text = "Aucune sauvegarde %s.\nEn course, ouvre le menu de pause et choisis « Sauvegarder la course »." % mode
		return null
	for entry: Dictionary in entries:
		_add_row(entry)
	return rows.get_child(0) as Button


func show_error(message: String) -> void:
	$Notice.text = message
	$Notice.show()


func _add_row(entry: Dictionary) -> void:
	var seconds := floori(entry.time)
	var duration := "%02d:%02d:%02d" % [floori(seconds / 3600.0), floori(seconds / 60.0) % 60, seconds % 60]
	var coop := entry.has("players")
	var title: String
	var lines := PackedStringArray()
	if coop:
		title = "Coop · Clavier" if entry.mode == CoopSession.KEYBOARD else "Coop · Manettes"
		for i in 2:
			var p: Dictionary = entry.players[i]
			lines.append("J%d · %s · %s pts · %s" % [i + 1, p.coach, CareerUI.format_stat(p.score), _distance(p.distance)])
	else:
		title = entry.coach
		lines.append("%s pts    ·    %s" % [CareerUI.format_stat(entry.score), _distance(entry.distance)])
	var route := "Infini · " if entry.get("endless", false) else ""
	var progress := "%sTour %d    ·    %d %%    ·    %s    ·    Graine %d" % [route, entry.lap, entry.difficulty, duration, entry.seed]
	var row := Button.new()
	row.custom_minimum_size.y = 156
	row.accessibility_name = "Charger %s, %s. %s. %s." % [title, entry.date, progress, ". ".join(lines)]
	row.pressed.connect(load_requested.emit.bind(entry.id))
	rows.add_child(row)
	var content := Control.new()
	content.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	row.add_child(content)
	var preview := TextureRect.new()
	preview.name = "Preview"
	preview.position = Vector2(18, 15)
	preview.size = Vector2(224, 126)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if entry.preview != null:
		preview.texture = ImageTexture.create_from_image(entry.preview)
	else:
		preview.texture = preload("res://ui/icons/express-save.svg")
		preview.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	content.add_child(preview)
	_label(content, title, Rect2(264, 10, 555, 42), 30, 700)
	_label(content, entry.date, Rect2(825, 10, 315, 42), 21, 500, HORIZONTAL_ALIGNMENT_RIGHT)
	_label(content, progress, Rect2(264, 48, 870, 34), 21, 500)
	if coop:
		for i in 2:
			var p: Dictionary = entry.players[i]
			var y := 84 + 28 * i
			_label(content, "J%d   %s" % [i + 1, p.coach], Rect2(264, y, 298, 28), 21)
			_label(content, "%s pts" % CareerUI.format_stat(p.score), Rect2(570, y, 175, 28), 21,
				600, HORIZONTAL_ALIGNMENT_RIGHT)
			_label(content, _distance(p.distance), Rect2(755, y, 170, 28), 21, 600, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		_label(content, lines[0], Rect2(264, 90, 660, 44), 29, 700)
	_label(content, "Charger  ›", Rect2(940, 90, 200, 44), 27, 700, HORIZONTAL_ALIGNMENT_RIGHT)
	for event in [row.focus_entered, row.focus_exited, row.mouse_entered, row.mouse_exited]:
		event.connect(_highlight.bind(row))
	row.resized.connect(_fit.bind(row))
	_fit(row)
	_highlight(row)


func _distance(metres: float) -> String:
	return ("%.2f km" % (metres / 1000)).replace(".", ",") if metres >= 1000 else "%d m" % floori(metres)


func _fit(row: Button) -> void:
	var content: Control = row.get_child(0)
	var factor := minf(1, row.size.x / 1172)
	content.scale = Vector2.ONE * factor
	content.position = ((row.size - Vector2(1172, 156) * factor) / 2).round()


func _highlight(row: Button) -> void:
	var active := row.has_focus() or row.is_hovered()
	Page.button(row, active)
	var content: Control = row.get_child(0)
	for child in content.get_children():
		if child is Label:
			var dim := child.get_index() in [2, 3]
			var tint := Page.INK
			if dim:
				tint = Color("683047")
			elif not active and child.get_index() == content.get_child_count() - 1:
				tint = Page.TEAL
			child.add_theme_color_override("font_color", tint)


func _label(parent: Control, value: String, rect: Rect2, height: int, weight := 600,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var label := Label.new()
	label.text = value
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	Pixel.label(label, height, weight)
	if weight == 700:
		Pixel.button_label(parent.get_parent(), label)
	height = Pixel.font_size(height)
	while height > 12 and Pixel.font(weight).get_string_size(value, align, -1, height).x > rect.size.x:
		height -= 1
	label.add_theme_font_size_override("font_size", height)
	parent.add_child(label)
