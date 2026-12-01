extends Control

const Lives := preload("res://ui/lives.gd")
const CoopMenu := preload("res://ui/coop_menu.gd")

var _scores: Array[Label] = []
var _effects: Array[Label] = []
var _lives: Array[Lives] = []


func _ready() -> void:
	for player in 2:
		var panel := _add_panel($DriverStats)
		panel.custom_minimum_size.x = 168.0
		var column := VBoxContainer.new()
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_theme_constant_override("separation", 3)
		panel.add_child(column)
		var name_label := _add_label(column, 17)
		name_label.text = "Joueur %d" % (player + 1)
		name_label.add_theme_color_override("font_color", CoopMenu.PLAYER_COLORS[player])
		_scores.append(_add_label(column, 15))
		var effect := _add_label(column, 14)
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		effect.custom_minimum_size.x = 150.0
		effect.hide()
		_effects.append(effect)
		var health_panel := _add_panel($Health/Players)
		health_panel.custom_minimum_size.x = 4.0 * Lives.SIZE + health_panel.get_theme_stylebox("panel").get_minimum_size().x
		var lives := Lives.new()
		lives.heart_color = CoopMenu.PLAYER_COLORS[player]
		lives.bumper_on_left = player == 0
		lives.custom_minimum_size = Vector2(4.0 * Lives.SIZE, Lives.SIZE)
		lives.mouse_filter = Control.MOUSE_FILTER_IGNORE
		health_panel.add_child(lives)
		_lives.append(lives)


func show_driver(player: int, state, score: String, status: String, delta: float, reduced_motion: bool) -> void:
	var combo: String = ("%.2f" % (state.combo_hundredths / 100.0)).replace(".", ",")
	_scores[player].text = "%s pts · ×%s" % [score, combo]
	_lives[player].update_lives(state.health, delta, not reduced_motion, state.bumper_health)
	_effects[player].text = "Course terminée" if state.finished and status.is_empty() else status
	_effects[player].visible = not _effects[player].text.is_empty()


func _add_panel(parent: Container) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"RunPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	return panel


func _add_label(column: VBoxContainer, font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	column.add_child(label)
	return label
