extends VBoxContainer
## Chaque ligne, vignette comprise, est un seul bouton de chargement.

signal load_requested(id: String)

const CoopSession := preload("res://arcade/coop_session.gd")

@onready var rows: VBoxContainer = $Scroll/Inset/Rows


func _ready() -> void:
	hidden.connect(_clear_rows)


func _clear_rows() -> void:
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()


func prepare(entries: Array, coop: bool) -> Button:
	_clear_rows()
	$Scroll.scroll_vertical = 0
	$Notice.visible = entries.is_empty()
	if entries.is_empty():
		var mode := "en coop locale" if coop else "solo"
		$Notice.text = "Aucune sauvegarde %s. En course, ouvre le menu de pause et choisis « Sauvegarder la course »." % mode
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
	var progress := "Tour %d   ·   Difficulté %d %%" % [entry.lap, entry.difficulty]
	var title: String
	var lines := PackedStringArray()
	if entry.has("players"):
		title = "Coop · Clavier" if entry.mode == CoopSession.KEYBOARD else "Coop · Manettes"
		progress += "   ·   " + duration
		for i in 2:
			var player: Dictionary = entry.players[i]
			lines.append("J%d · %s · %d pts · %d m" % [i + 1, player.coach, player.score, floori(player.distance)])
	else:
		title = entry.coach
		lines.append("%s   ·   %d points   ·   %d m" % [duration, entry.score, floori(entry.distance)])
	var course_seed := "Graine %d" % entry.seed
	var row := Button.new()
	row.theme_type_variation = &"ExpressCoop"
	row.accessibility_name = "Charger %s, %s. %s. %s. %s." % [title, entry.date, progress, ". ".join(lines), course_seed]
	row.pressed.connect(load_requested.emit.bind(entry.id))
	rows.add_child(row)

	var content := HBoxContainer.new()
	content.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	content.add_theme_constant_override("separation", 18)
	row.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	var preview := TextureRect.new()
	preview.name = "Preview"
	preview.custom_minimum_size = Vector2(192, 108)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if entry.preview != null:
		preview.texture = ImageTexture.create_from_image(entry.preview)
	else:
		preview.texture = preload("res://ui/icons/express-save.svg")
		preview.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	content.add_child(preview)

	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	details.add_theme_constant_override("separation", 6)
	content.add_child(details)
	var heading := HBoxContainer.new()
	details.add_child(heading)
	var coach := _label(heading, title, 18)
	coach.theme_type_variation = &"MenuTitle"
	coach.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(heading, entry.date, 15).theme_type_variation = &"KeyHint"
	_label(details, progress, 16).add_theme_color_override("font_color", Color("ffca6c"))
	for line in lines:
		_label(details, line, 16 if entry.has("players") else 17)
	var footer := HBoxContainer.new()
	details.add_child(footer)
	var seed_label := _label(footer, course_seed, 15)
	seed_label.theme_type_variation = &"KeyHint"
	seed_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(footer, "Charger  ›", 16).add_theme_color_override("font_color", Color("85e0b6"))
	row.custom_minimum_size.y = content.get_combined_minimum_size().y + 24


func _label(parent: Container, value: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label
