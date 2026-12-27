extends "res://ui/pixel_draw.gd"
## Les écarts suivent les paliers de la course, y compris les talents de carrière.

const Run := preload("res://arcade/run.gd")
const WIDTH := 632.0
const HEIGHT := 138.0
const PALETTE := [BLUE, Color("#66ffd6"), Color("#ffda75"), Color("#ff86d9"), Color("#ffb425")]

var _label := Label.new()
var _count := -1
var _pulse_at := 0.0
var _accent: Color = PALETTE[0]
var _small := 3
var _big := 4
var _ultra := 6


func _init() -> void:
	name = "Airstyle"
	custom_minimum_size = Vector2(WIDTH, HEIGHT)
	size_flags_horizontal = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE
	Pixel.label(_label, 78, 700, BLUE, 14)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = MOUSE_FILTER_IGNORE
	_label.size = Vector2(WIDTH, 96.0)
	_label.pivot_offset = Vector2(0, 48)
	add_child(_label)
	hide()


func refresh(state: Run, reduced_motion: bool) -> void:
	visible = state.phase in ["driving", "pulling_in", "boss_intro"] and state.jump_height > 0.0 and not state.alien_transport_active() \
		and (state.can_spin or state.spin_axis != Vector3.ZERO or state.airstyle_count > 0)
	if not visible:
		_count = -1
		return
	var small := Run.Talents.airstyle_small_threshold(state.talent_ranks)
	var big := Run.Talents.airstyle_big_threshold(state.talent_ranks)
	var ultra := Run.Talents.airstyle_ultra_threshold(state.talent_ranks)
	if state.airstyle_count != _count or small != _small or big != _big or ultra != _ultra:
		_count = state.airstyle_count
		_small = small
		_big = big
		_ultra = ultra
		_pulse_at = state.time
		var rank := int(_count >= _small) + int(_count >= _big) + int(_count >= _ultra) + int(_count >= 8)
		_accent = PALETTE[rank]
		_label.text = "AIRSTYLE ×%d" % _count
		_label.add_theme_color_override("font_color", _accent)
		queue_redraw()
	var pulse := 0.0 if reduced_motion or _count < 1 else 1.0 - smoothstep(0.0, 0.20, state.time - _pulse_at)
	_label.scale = Vector2.ONE * (1.0 + 0.14 * pulse)


func _draw() -> void:
	bar(0, 55, width(_label.text, 700, 39), 12, clampf(_count / 8.0, 0.0, 1.0), _accent, 8)
