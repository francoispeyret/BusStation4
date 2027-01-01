extends "res://ui/arcade/hud_draw.gd"
## Le multiplicateur reste aligné à droite. Seul le gain temporaire se déplace.

const GAIN_DURATION := 0.60
var show_gain := true
var _hundredths := 100
var _gain_text := ""
var _gain_started_at := 0.0
var _gain_progress := 0.0
var _reduced_motion := false
var _badge := StyleBoxFlat.new()


func _ready() -> void:
	_badge.bg_color = Color("6ef4a7")
	_badge.set_corner_radius_all(roundi(14 * UNIT))
	_badge.shadow_color = Color(SHADOW, 0.48)
	_badge.shadow_size = 5
	_badge.shadow_offset = Vector2(0, 4)
	_badge.anti_aliasing_size = 2.0


func snapshot() -> Dictionary:
	return {"gain": _gain_text, "start": _gain_started_at}


func restore(hundredths: int, run_time: float, reduced_motion: bool, data: Variant) -> void:
	# La reprise d'une partie ne constitue pas un gain.
	_hundredths = hundredths
	accessibility_name = ""
	_gain_text = ""
	if data is Dictionary and data.get("gain") is String and data.get("start") is float:
		_gain_text = data.gain
		_gain_started_at = data.start
	set_multiplier(hundredths, run_time, reduced_motion)
	queue_redraw()


func set_multiplier(hundredths: int, run_time: float, reduced_motion: bool) -> void:
	if hundredths == _hundredths and _gain_text.is_empty() and not accessibility_name.is_empty():
		return
	_reduced_motion = reduced_motion
	if hundredths != _hundredths:
		var gain := hundredths - _hundredths
		_gain_text = "+" + format_value(gain) if show_gain and gain > 0 else ""
		_gain_started_at = run_time
		_hundredths = hundredths
	accessibility_name = "COMBO ×" + format_value(_hundredths)
	if not _gain_text.is_empty():
		_gain_progress = clampf((run_time - _gain_started_at) / GAIN_DURATION, 0.0, 1.0)
		if _gain_progress >= 1.0:
			_gain_text = ""
	queue_redraw()


func _draw() -> void:
	var tilt := deg_to_rad(-5.0)
	var center := size * 0.5
	draw_set_transform_matrix(Transform2D(tilt, Vector2.ONE, deg_to_rad(11), center))
	draw_style_box(_badge, Rect2(Vector2(-105, -17) * UNIT, Vector2(210, 34) * UNIT))
	draw_set_transform(center, tilt)
	number("Combo ×" + format_value(_hundredths), Vector2(0, 8.5), 25, 187, Color("0e3334"), false)
	if not _gain_text.is_empty():
		var travel := 0.0 if _reduced_motion else smoothstep(0.0, 1.0, _gain_progress)
		draw_set_transform(center)
		number(_gain_text, Vector2(-154 - 22 * travel, 9 - 14 * travel), 23, 78, GOLD)


static func format_value(hundredths: int) -> String:
	return ("%.2f" % (hundredths / 100.0)).replace(".", ",")
