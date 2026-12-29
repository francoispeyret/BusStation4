extends RefCounted
## Petits mécanismes du tableau de bord. Niveaux déjà réglés pour le bus Effets.

const RATE := 24000

var _data := PackedVector2Array()
var _rng := RandomNumberGenerator.new()


static func build() -> Dictionary[String, AudioStreamWAV]:
	var maker := new()
	maker._rng.seed = 7026
	var bank: Dictionary[String, AudioStreamWAV] = {}
	bank["ui_focus"] = maker._key(820, 0.044, 0.065)
	bank["ui_slider"] = maker._key(1250, 0.056, 0.052)
	bank["ui_confirm"] = maker._confirm()
	bank["ui_back"] = maker._back()
	bank["ui_tab"] = maker._leaf()
	bank["ui_toggle_on"] = maker._switch(true)
	bank["ui_toggle_off"] = maker._switch(false)
	bank["ui_left"] = maker._slide(-1)
	bank["ui_right"] = maker._slide(1)
	bank["ui_pause"] = maker._brake(false)
	bank["ui_resume"] = maker._brake(true)
	bank["quest_talent"] = maker._badge(true)
	bank["quest_bonus"] = maker._badge(false)
	return bank


func _begin(seconds: float) -> void:
	_data.resize(roundi(seconds * RATE))
	_data.fill(Vector2.ZERO)


func _key(freq: float, level: float, seconds: float) -> AudioStreamWAV:
	_begin(seconds)
	_tine(0.0, freq, level, 0.011)
	_tine(0.001, freq * 2.71, level * 0.44, 0.008, -0.46)
	_tine(0.005, freq * 1.53, level * 0.6, 0.013, 0.52)
	_felt(0.0, 0.018, level * 0.65, -0.32, 0.25)
	return _wav()


func _confirm() -> AudioStreamWAV:
	_begin(0.224)
	_tine(0.0, 470, 0.086, 0.022)
	_tine(0.002, 1560, 0.036, 0.015, -0.42)
	_felt(0.0, 0.026, 0.051, -0.27, 0.23)
	_tine(0.033, 710, 0.074, 0.039, 0.23)
	_tine(0.041, 2120, 0.021, 0.033, -0.57)
	return _wav()


func _back() -> AudioStreamWAV:
	_begin(0.188)
	_tine(0.0, 545, 0.064, 0.022, 0.30)
	_tine(0.032, 311, 0.104, 0.029, -0.15)
	_tine(0.038, 980, 0.033, 0.014, -0.57)
	_felt(0.0, 0.061, 0.073, 0.54, -0.55)
	return _wav()


func _leaf() -> AudioStreamWAV:
	_begin(0.203)
	_felt(0.0, 0.118, 0.114, -0.69, 0.65)
	_felt(0.015, 0.112, 0.056, 0.47, -0.34)
	_tine(0.0, 640, 0.052, 0.012, -0.30)
	_tine(0.062, 445, 0.091, 0.024, 0.24)
	_tine(0.066, 1420, 0.022, 0.021, 0.58)
	return _wav()


func _switch(enabled: bool) -> AudioStreamWAV:
	_begin(0.137)
	var freq := 1050.0 if enabled else 588.0
	_tine(0.0, 408, 0.058, 0.014)
	_felt(0.0, 0.026, 0.083, -0.41, 0.24)
	_tine(0.021, freq, 0.078, 0.021, 0.15)
	_tine(0.024, freq * 2.4, 0.029, 0.012, -0.45)
	_felt(0.022, 0.014, 0.088, 0.47, -0.19)
	return _wav()


func _slide(direction: int) -> AudioStreamWAV:
	_begin(0.297)
	# Le loquet reste au centre, le souffle suit le sens de défilement.
	_tine(0.0, 411, 0.078, 0.022)
	_tine(0.003, 924, 0.031, 0.015, -0.44 * direction)
	_felt(0.0, 0.206, 0.143, -0.86 * direction, 0.86 * direction)
	_felt(0.022, 0.181, 0.076, -0.58 * direction, 0.61 * direction)
	_tine(0.142, 290, 0.073, 0.029, 0.57 * direction)
	_tine(0.152, 816, 0.029, 0.017, 0.20 * direction)
	return _wav()


func _brake(resume: bool) -> AudioStreamWAV:
	_begin(0.278)
	_felt(0.002, 0.156, 0.090, 0.48, -0.35)
	_tine(0.0, 346 if resume else 692, 0.087, 0.032, -0.20)
	_tine(0.052, 692 if resume else 346, 0.090, 0.042, 0.20)
	_tine(0.060, 1730 if resume else 865, 0.026, 0.036, -0.46)
	return _wav()


func _badge(talent: bool) -> AudioStreamWAV:
	_begin(0.73 if talent else 0.57)
	# La coche arrive de la gauche. Seuls les reflets métalliques s’élargissent.
	_felt(0.0, 0.10, 0.115, -0.63, 0.14)
	_tine(0.0, 412, 0.117, 0.052, -0.18)
	_tine(0.021, 1236, 0.044, 0.054, -0.58)
	var freq := 1030.0 if talent else 824.0
	_tine(0.084, freq, 0.078, 0.100)
	_tine(0.090, freq * 2.01, 0.027, 0.070, 0.68)
	_tine(0.118, freq * 1.5, 0.046, 0.084, -0.62)
	if talent:
		_tine(0.175, 1648, 0.041, 0.115, 0.50)
		_tine(0.213, 2472, 0.018, 0.066, -0.68)
	return _wav()


# Vibration amortie d’une lamelle. La pression de l’attaque se relâche en 5 ms.
func _tine(start: float, hz: float, level: float, decay: float, pan := 0.0) -> void:
	var position := roundi(start * RATE)
	var gain := Vector2(sqrt(1.0 - pan), sqrt(1.0 + pan)) * level
	for i in mini(_data.size() - position, ceili(decay * 6.0 * RATE)):
		var t := float(i) / RATE
		var envelope := smoothstep(0.0, 0.0017, t) * exp(-t / decay)
		var phase := TAU * hz * (t + 0.00042 * (1.0 - exp(-t / 0.005)))
		_data[position + i] += gain * (envelope * sin(phase))


# Frottement filtré entre deux bandes, panoramique à puissance constante.
func _felt(start: float, duration: float, level: float, left: float, right: float) -> void:
	var position := roundi(start * RATE)
	var coarse := 0.0
	var fine := 0.0
	var count := roundi(duration * RATE)
	for i in count:
		var u := float(i) / count
		var pan := lerpf(left, right, smoothstep(0.0, 0.9, u))
		fine = lerpf(fine, _rng.randf_range(-1.0, 1.0), 0.39)
		coarse = lerpf(coarse, fine, 0.086)
		var envelope := smoothstep(0.0, 0.24, u) * (1.0 - smoothstep(0.24, 1.0, u))
		_data[position + i] += Vector2(sqrt(1.0 - pan), sqrt(1.0 + pan)) * (level * (fine - coarse) * envelope)


func _wav() -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(_data.size() * 4)
	for i in _data.size():
		var pair := _data[i] * (32767.0 * smoothstep(0.0, 0.009 * RATE, _data.size() - i))
		pcm.encode_s16(i * 4, roundi(pair.x))
		pcm.encode_s16(i * 4 + 2, roundi(pair.y))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = true
	wav.mix_rate = RATE
	wav.data = pcm
	return wav
