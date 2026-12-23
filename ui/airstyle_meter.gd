extends Control
## Les écarts suivent les paliers de la course, y compris les talents de carrière.

const Run := preload("res://arcade/run.gd")
const WIDTH := 158.0
const HEIGHT := 31.0
const INK := Color("#10202af2")
const PALETTE := [Color("#daecff"), Color("#66ffd6"), Color("#ffda75"), Color("#ff86d9"), Color("#ffb425")]

var _label := Label.new()
var _count := -1
var _pulse_at := 0.0
var _accent: Color = PALETTE[0]
var _small := 3
var _big := 4


func _init() -> void:
	name = "Airstyle"
	custom_minimum_size = Vector2(WIDTH, HEIGHT)
	size_flags_horizontal = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE
	_label.theme_type_variation = &"LapNumber"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 15)
	_label.size = Vector2(WIDTH, HEIGHT - 6.0)
	_label.pivot_offset = _label.size * 0.5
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
	if state.airstyle_count != _count or small != _small or big != _big:
		_count = state.airstyle_count
		_small = small
		_big = big
		_pulse_at = state.time
		var rank := int(_count >= _small) + int(_count >= _big) + int(_count >= 6) + int(_count >= 8)
		_accent = PALETTE[rank]
		_label.text = "AIRSTYLE ×%d" % _count
		_label.add_theme_color_override("font_color", _accent)
		queue_redraw()
	var pulse := 0.0 if reduced_motion or _count < 1 else 1.0 - smoothstep(0.0, 0.20, state.time - _pulse_at)
	_label.scale = Vector2.ONE * (1.0 + 0.14 * pulse)


func _draw() -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(12, 0), Vector2(WIDTH, 0),
		Vector2(WIDTH - 12, HEIGHT), Vector2(0, HEIGHT)]), INK)
	for i in 8:
		var x := 9.0 + i * 15.5 + 4.0 * (int(i >= _small) + int(i >= _big) + int(i >= 6))
		var tint := _accent if _count > i else Color("#52616e")
		draw_colored_polygon(PackedVector2Array([Vector2(x + 2, 23), Vector2(x + 15, 23),
			Vector2(x + 13, 28), Vector2(x, 28)]), tint)
