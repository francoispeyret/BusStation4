extends "res://ui/pixel_draw.gd"

const Prompt := preload("res://ui/arcade/driver_prompt.gd")
const Lives := preload("res://ui/lives.gd")
const Combo := preload("res://ui/combo.gd")
const AirstyleMeter := preload("res://ui/airstyle_meter.gd")
const COLORS := [GOLD, BLUE]

var _stops: Array[Prompt] = []
var _scores: Array[Label] = []
var _effects: Array[Label] = []
var _airstyle: Array[AirstyleMeter] = []
var _lives: Array[Lives] = []
var _combos: Array[Combo] = []


func _ready() -> void:
	for player in 2:
		var stop := Prompt.new()
		stop.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(stop)
		stop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_stops.append(stop)
		var meter := AirstyleMeter.new()
		add_child(meter)
		_airstyle.append(meter)
		var effect := _label(42, 500, PAPER)
		effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		effect.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		effect.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_effects.append(effect)
		var score := _label(94, 700, PAPER)
		score.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if player == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		score.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_scores.append(score)
		var combo := Combo.new()
		combo.mouse_filter = MOUSE_FILTER_IGNORE
		combo.show_gain = false
		combo.size = Vector2(460, 120)
		combo.scale = Vector2.ONE * 0.8
		add_child(combo)
		_combos.append(combo)
		var lives := Lives.new()
		lives.mouse_filter = MOUSE_FILTER_IGNORE
		lives.coop = true
		add_child(lives)
		_lives.append(lives)
	resized.connect(_layout)
	_layout()


func _layout() -> void:
	for i in 2:
		var center := size.x * 0.5 + (i * 2 - 1) * 389
		_lives[i].size = Vector2(346, 92)
		_lives[i].position = Vector2(center - 173, size.y - 162)
		_effects[i].size = Vector2(730, 170)
		# Laisser le cadran commun dégagé, même sur deux lignes.
		_effects[i].position = Vector2(center - 365 + (i * 2 - 1) * 170, size.y - 433)
		_scores[i].size = Vector2(1100, 126)
		_scores[i].position = Vector2(72 if i == 0 else size.x - 1172, 123)
		_combos[i].position = Vector2(64 if i == 0 else size.x - 432, 232)
		_airstyle[i].position = Vector2(72 if i == 0 else size.x - 704, 338)


func show_driver(player: int, state, score: String, status: String, delta: float, reduced_motion: bool,
		pulse := 0.0) -> void:
	_combos[player].set_multiplier(state.combo_hundredths, state.time, reduced_motion)
	var label := _scores[player]
	label.text = score + " pts"
	label.pivot_offset = label.size * Vector2(float(player), 0.5)
	label.scale = Vector2(1.0 + 0.093 * pulse, 1.0 + 0.136 * pulse)
	label.self_modulate = Color.WHITE.lerp(GOLD, 0.86 * pulse)
	_lives[player].refresh(state, delta, not reduced_motion)
	_airstyle[player].refresh(state, reduced_motion)
	_effects[player].text = "Course terminée" if state.finished and status.is_empty() else status
	_effects[player].visible = not _effects[player].text.is_empty()


func show_stop(state, status: String, mode: String, gamepad, road) -> void:
	var player: int = state.player_index
	var prompt := _stops[player]
	prompt.visible = status.begins_with("Arrêt à ")
	if prompt.visible:
		_effects[player].hide()
		prompt.refresh(state, status, mode, gamepad, road)


func _draw() -> void:
	for i in 2:
		var align := "l" if i == 0 else "r"
		var x := 36.0 if i == 0 else size.x * 0.5 - 36
		var driver := "J%d" % (i + 1)
		txt(driver, x, 44, 32, 700, COLORS[i], align)
		txt(driver, size.x * 0.25 + (i * 2 - 1) * 194.5, size.y * 0.5 - 108, 24, 700, COLORS[i], "c")


func _label(px: int, weight: int, color: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	Pixel.label(label, px, weight, color, roundi(px * 0.18))
	add_child(label)
	return label
