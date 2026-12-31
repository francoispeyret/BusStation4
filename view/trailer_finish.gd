extends TextureRect
## Les accents sont exprimés en images à 60 Hz sur l’horloge de la musique.

const Edit := preload("res://view/trailer_shots.gd")
const TITLE: int = Edit.SHOTS[-1].at
const WHALE: int = Edit.SHOTS[-2].at
const PICKUP := [633, 643, 663, 1283, 1293, 1303, 1313, 1322, 1332, 1342, 1352]
const DRUMS := [722, 882, 1042, 1083, 1123, 1163, 1203, 1243, 1402, 1482, 1562, 1642,
	1722, 1762, 1842, 1882, 2002, 2058, 2162, 2222, 2262, 2302, 2362, 2402, 2502, 2537, 2557]
const ACCENTS := [683, 1003, 1362, 1522, 1603, 1682, 1802, 1963, 2123, 2203, 2283, 2322, 2378, 2443, 2483]
const TRANSITIONS := [683, 1283, 1362, 1682, 1897, 1963, 2123, 2283, 2378, 2483, WHALE]

var _effect: ShaderMaterial
var _reduced: bool


func setup(reduced_motion: bool) -> void:
	_reduced = reduced_motion
	texture_filter = TEXTURE_FILTER_LINEAR
	_effect = ShaderMaterial.new()
	_effect.shader = preload("res://view/trailer_finish.gdshader")
	_effect.set_shader_parameter(&"ticket", preload("res://assets/busstation4-title.png"))
	_effect.set_shader_parameter(&"release_mark", preload("res://assets/trailer-release.svg"))
	material = _effect


func sample(frame: int, cut: int) -> void:
	if frame >= TITLE:
		_title(frame)
		return
	_effect.set_shader_parameter(&"title_time", -1.0)
	var fade := smoothstep(0.0, 34.0, frame) * (1.0 - smoothstep(TITLE - 40.0, TITLE - 2.0, frame))
	_effect.set_shader_parameter(&"fade", fade)
	_effect.set_shader_parameter(&"gain", 1.075 if frame >= WHALE else 1.018)
	if _reduced:
		return
	# Laisser l'interface nette pendant les trois passages joués.
	var playing := cut in [683, 1003, 1963]
	var pulse := _pulse(frame, PICKUP, 10.0)
	var kick := _pulse(frame, DRUMS, 14.0)
	var accent := _pulse(frame, ACCENTS, 20.0)
	var next := TRANSITIONS.bsearch(frame, false)
	var rush := _tail(TRANSITIONS[next] - frame, 12.0) if next < TRANSITIONS.size() else 0.0
	var push := 0.0 if playing else 0.02 * pulse + 0.012 * kick + 0.045 * accent + 0.046 * rush
	var shake := 0.0 if playing else accent + 0.31 * pulse
	var jitter := Vector2(sin(frame * 1.72) * 4.5, sin(frame * 1.13) * 5.2 - 1.5) * shake
	_effect.set_shader_parameter(&"zoom", 1.0 + push)
	_effect.set_shader_parameter(&"jitter", jitter)
	# Dans la traversée de la ville, étirer les façades en gardant la soucoupe lisible.
	var flight := 0.04 if cut == 1897 else 0.0
	_effect.set_shader_parameter(&"blur", push * 0.97 + flight)
	_effect.set_shader_parameter(&"glow", 4.6 * accent + 2.5 * pulse + 1.6 * kick)
	var flash := smoothstep(WHALE - 11.0, WHALE, frame) * (1.0 - smoothstep(WHALE, WHALE + 19.0, frame))
	_effect.set_shader_parameter(&"flare", Vector3(881.0, 604.0, 0.47 * flash))


static func _tail(age: int, duration: float) -> float:
	var remaining := maxf(0.0, 1.0 - age / duration)
	return remaining * remaining


static func _pulse(frame: int, beats: Array, duration: float) -> float:
	var last := beats.bsearch(frame, false) - 1
	return _tail(frame - beats[last], duration) if last >= 0 else 0.0


func _title(frame: int) -> void:
	var t := float(frame - TITLE) / Edit.FPS
	var fade := smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(Edit.FRAMES - 34.0, Edit.FRAMES - 2.0, frame))
	_effect.set_shader_parameter(&"title_time", 4.0 if _reduced else t)
	_effect.set_shader_parameter(&"fade", fade)
