extends "res://ui/pixel_draw.gd"
## Le multiplicateur reste aligné à droite. Seul le gain temporaire se déplace.

const GAIN_DURATION := 0.60
var _hundredths := 100
var _gain_text := ""
var _gain_started_at := 0.0
var _gain_progress := 0.0
var _reduced_motion := false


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
		_gain_text = "+" + format_value(gain) if gain > 0 else ""
		_gain_started_at = run_time
		_hundredths = hundredths
	accessibility_name = "COMBO ×" + format_value(_hundredths)
	if not _gain_text.is_empty():
		_gain_progress = clampf((run_time - _gain_started_at) / GAIN_DURATION, 0.0, 1.0)
		if _gain_progress >= 1.0:
			_gain_text = ""
	queue_redraw()


func _draw() -> void:
	var right := size.x * 0.5
	txt(accessibility_name, right, 22, 33, 600, MINT, "r", 3.5)
	if not _gain_text.is_empty():
		var travel := 0.0 if _reduced_motion else smoothstep(0.0, 1.0, _gain_progress)
		txt(_gain_text, right - width(accessibility_name, 600, 33) - 20 - 24 * travel, 22 - travel * 14, 25, 600, GOLD, "r")


static func format_value(hundredths: int) -> String:
	return ("%.2f" % (hundredths / 100.0)).replace(".", ",")
