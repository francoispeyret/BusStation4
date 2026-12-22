extends TextureRect
## Les accents sont exprimés en images à 60 Hz sur l’horloge de la musique.

const Edit := preload("res://view/trailer_shots.gd")
const TITLE: int = Edit.SHOTS[-1].at
const WAKE := [123, 251, 667, 794, 939, 1066]
const DRUMS := [1211, 1347, 1482, 1550, 1618, 1686, 1754, 1890, 2026, 2102, 2162, 2221]
const OFFBEAT := [225, 497, 769, 1041, 1287, 1423, 1559, 1703, 1831, 1966, 2374, 2646, 2918, 3309]
const ACCENTS := [2298, 2434, 2570, 2841, 2978, 3113, 3249, 3385, 3521, 3657, 3793, 3878, 3903, 3929, 4064, 4200, 4336]
const JOLTS := [2298, 3385, 3521, 3657, 3759, 3793, 3878, 3903, 3929, 4064, 4127, 4200, 4336]
const RAPID := [3351, 3360, 3368, 3376, 4384, 4413, 4440, 4453, 4461]
const TRANSITIONS := [395, 667, 1211, 1754, 2298, 2434, 2570, 2978, 3385, 3521, 3657, 3793, 3929, 4200, 4336, TITLE]

var _effect: ShaderMaterial
var _reduced: bool


func setup(reduced_motion: bool) -> void:
	_reduced = reduced_motion
	texture_filter = TEXTURE_FILTER_LINEAR
	_effect = ShaderMaterial.new()
	_effect.shader = preload("res://view/trailer_finish.gdshader")
	_effect.set_shader_parameter(&"ticket", preload("res://assets/busstation4-title.png"))
	material = _effect


func show_source(source: SubViewport, effects := true) -> void:
	texture = source.get_texture()
	material = _effect if effects else null


func sample(frame: int, cut: int) -> void:
	if frame >= TITLE:
		_title(frame)
		return
	_effect.set_shader_parameter(&"title_time", -1.0)
	_effect.set_shader_parameter(&"fade", smoothstep(1.0, 54.0, frame))
	_effect.set_shader_parameter(&"gain", _gain(cut, frame - cut))
	if _reduced:
		return
	var wake := _pulse(frame, WAKE, 26.0)
	var drums := _pulse(frame, DRUMS, 20.0)
	var offbeat := _pulse(frame, OFFBEAT, 12.0)
	var accent := _pulse(frame, ACCENTS, 22.0)
	var rapid := _pulse(frame, RAPID, 10.0)
	var turbo := 1.0 if cut in [2298, 3929, 4200, 4251, 4302] else 0.0
	var next := TRANSITIONS.bsearch(frame, false)
	var rush := _tail(TRANSITIONS[next] - frame, 11.0)
	var zoom := 1.0 + _push(frame, cut) + 0.043 * wake + 0.026 * drums + 0.009 * offbeat \
		+ 0.056 * accent + 0.022 * rapid + 0.047 * rush + 0.007 * turbo
	var shake := _pulse(frame, JOLTS, 14.0) + rapid * 0.48
	var jitter := Vector2(sin(frame * 1.72) * 5.5, sin(frame * 1.13) * 6.8 - 1.5) * shake
	var blur := 0.025 * wake + 0.022 * drums + 0.052 * accent + 0.012 * offbeat \
		+ 0.069 * rush + 0.011 * turbo + 0.016 * rapid
	_effect.set_shader_parameter(&"zoom", zoom)
	_effect.set_shader_parameter(&"jitter", jitter if zoom > 1.00001 else Vector2.ZERO)
	_effect.set_shader_parameter(&"blur", blur)
	_effect.set_shader_parameter(&"glow", 4.2 * wake + 6.6 * accent + 3.1 * rapid + 1.65 * offbeat)
	_effect.set_shader_parameter(&"flare", _flare(frame))


static func _tail(age: int, duration: float) -> float:
	var remaining := maxf(0.0, 1.0 - age / duration)
	return remaining * remaining


static func _pulse(frame: int, beats: Array, duration: float) -> float:
	var last := beats.bsearch(frame, false) - 1
	return _tail(frame - beats[last], duration) if last >= 0 else 0.0


static func _push(frame: int, cut: int) -> float:
	var age := frame - cut
	match cut:
		123: return 0.017 * smoothstep(0.0, 125.0, age)
		2570: return 0.045 * smoothstep(2570.0, 2818.0, frame) * (1.0 - smoothstep(2841.0, 2928.0, frame))
		3385: return 0.067 * smoothstep(21.0, 123.0, age)
		3521: return 0.060 * smoothstep(3.0, 78.0, age)
		3793: return 0.054 * smoothstep(8.0, 100.0, age)
	return 0.0


func _gain(cut: int, age: int) -> float:
	match cut:
		4384, 2026: return 1.105
		2570, 4064: return 1.067
		2265: return 0.87
		3351: return 0.98
		3385, 3521, 3657, 3793:
			if not _reduced:
				return 1.018 * (1.0 - 0.14 * smoothstep(26.0, 45.0, age) * (1.0 - smoothstep(61.0, 83.0, age)))
	return 1.018


static func _flare(frame: int) -> Vector3:
	if frame >= 4461:
		var travel := smoothstep(4465.0, 4472.0, frame)
		return Vector3(1320.0 - 266.0 * travel * travel, 602.0 - 280.0 * smoothstep(4464.0, 4472.0, frame),
			0.84 * smoothstep(4461.0, 4473.0, frame))
	if frame >= 123 and frame < 139:
		return Vector3(920.0, 620.0, 0.36 * _tail(frame - 123, 16.0))
	if frame >= 114 and frame < 123:
		return Vector3(511.0, 580.0, 0.51 * smoothstep(114.0, 123.0, frame))
	return Vector3.ZERO


func _title(frame: int) -> void:
	var t := 4.0 if _reduced else float(frame - TITLE) / Edit.FPS
	var press := exp(-13.5 * t)
	var rebound := exp(-8.0 * t)
	var size_factor := 0.595 + 0.026 * exp(-0.5 * t) + 0.185 * press - 0.015 * rebound * sin(20.0 * t)
	var angle := -0.045 * exp(-9.0 * t) + 0.0045 * exp(-1.5 * t) * sin(8.4 * t)
	var y := 542.0 - 60.0 * press + 9.0 * rebound * sin(21.0 * t)
	var pose := Vector3(cos(angle) / size_factor, sin(angle) / size_factor, y)
	_effect.set_shader_parameter(&"title_time", t)
	_effect.set_shader_parameter(&"ticket_pose", pose)
	_effect.set_shader_parameter(&"fade", 1.0 - smoothstep(77.65, 78.84, float(frame) / Edit.FPS))
