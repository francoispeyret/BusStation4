extends Control

const Lives := preload("res://ui/lives.gd")
const CoopStyle := preload("res://ui/coop/menu_style.gd")
const AirstyleMeter := preload("res://ui/airstyle_meter.gd")
const HEART_ROW_SIZE := Vector2(3.0 * Lives.SIZE, Lives.SIZE)
const COLUMN_WIDTH := 169.0

var _scores: Array[Label] = []
var _effects: Array[Label] = []
var _airstyle: Array[AirstyleMeter] = []
var _lives: Array[Lives] = []


func _ready() -> void:
	for player in 2:
		var column := VBoxContainer.new()
		column.custom_minimum_size.x = COLUMN_WIDTH
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.size_flags_vertical = Control.SIZE_SHRINK_END
		column.add_theme_constant_override("separation", 4)
		$Players.add_child(column)
		var meter := AirstyleMeter.new()
		column.add_child(meter)
		_airstyle.append(meter)
		var effect := _add_label(column, 14)
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		effect.hide()
		_effects.append(effect)
		var score_label := _add_label(column, 16)
		score_label.add_theme_color_override("font_color", CoopStyle.PLAYER_COLORS[player])
		score_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_scores.append(score_label)
		# La rangée reste centrée sur ses trois cœurs. Le pare-choc peut s’étendre à droite.
		var heart_row := Control.new()
		heart_row.custom_minimum_size = HEART_ROW_SIZE
		heart_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		heart_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		column.add_child(heart_row)
		var lives := Lives.new()
		lives.heart_color = CoopStyle.PLAYER_COLORS[player]
		lives.custom_minimum_size = HEART_ROW_SIZE
		lives.mouse_filter = Control.MOUSE_FILTER_IGNORE
		heart_row.add_child(lives)
		lives.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_lives.append(lives)


func show_driver(player: int, state, score: String, status: String, delta: float, reduced_motion: bool) -> void:
	var combo: String = ("%.2f" % (state.combo_hundredths / 100.0)).replace(".", ",")
	_scores[player].text = "J%d · %s pts · ×%s" % [player + 1, score, combo]
	_lives[player].update_lives(state.health, delta, not reduced_motion, state.bumper_health)
	_airstyle[player].refresh(state, reduced_motion)
	_effects[player].text = "Course terminée" if state.finished and status.is_empty() else status
	_effects[player].visible = not _effects[player].text.is_empty()


func _add_label(column: VBoxContainer, font_size: int) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.09, 0.10, 0.95))
	label.add_theme_constant_override("outline_size", 4)
	column.add_child(label)
	return label
