extends HBoxContainer

const Lives := preload("res://ui/lives.gd")
const CoopMenu := preload("res://ui/coop_menu.gd")

var _scores: Array[Label] = []
var _effects: Array[Label] = []
var _lives: Array[Lives] = []


func _ready() -> void:
	for player in 2:
		var panel := PanelContainer.new()
		panel.theme_type_variation = &"RunPanel"
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.custom_minimum_size.x = 168.0
		add_child(panel)
		var column := VBoxContainer.new()
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_theme_constant_override("separation", 3)
		panel.add_child(column)
		var name_label := _add_label(column, 17)
		name_label.text = "Joueur %d" % (player + 1)
		name_label.add_theme_color_override("font_color", CoopMenu.PLAYER_COLORS[player])
		_scores.append(_add_label(column, 15))
		var lives := Lives.new()
		lives.custom_minimum_size = Vector2(111, 32)
		lives.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		lives.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(lives)
		_lives.append(lives)
		var effect := _add_label(column, 14)
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		effect.custom_minimum_size.x = 150.0
		effect.hide()
		_effects.append(effect)


func show_driver(player: int, state, score: String, status: String, delta: float, reduced_motion: bool) -> void:
	var combo: String = ("%.2f" % (state.combo_hundredths / 100.0)).replace(".", ",")
	_scores[player].text = "%s pts · ×%s" % [score, combo]
	_lives[player].update_lives(state.health, delta, not reduced_motion, state.bumper_health)
	_effects[player].text = "Course terminée" if state.finished and status.is_empty() else status
	_effects[player].visible = not _effects[player].text.is_empty()


func _add_label(column: VBoxContainer, font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	column.add_child(label)
	return label
