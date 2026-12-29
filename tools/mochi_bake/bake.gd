extends SceneTree
## Génère la banque stéréo Mochi sans synthèse pendant le chargement du jeu.
## godot --headless --script res://tools/mochi_bake/bake.gd

const RATE := 24000
# Première octave en ré majeur, puis par demi-tons pour prolonger les séries rapides.
const SEMITONES := [
	0, 2, 4, 5, 7, 9, 11, 12,
	13, 14, 15, 16, 17, 18, 19, 20,
	21, 22, 23, 24, 25, 26, 27, 28,
]


func _initialize() -> void:
	var bank := Resource.new()
	var normal: Array[AudioStreamWAV] = []
	var large: Array[AudioStreamWAV] = []
	var finish: Array[AudioStreamWAV] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 42341
	for index in SEMITONES.size():
		var pitch := 294.0 * pow(2.0, SEMITONES[index] / 12.0)
		var rise := float(index) / (SEMITONES.size() - 1)
		var level := 0.140 * db_to_linear(5.6 * rise)
		for big in [false, true]:
			var data := PackedVector2Array()
			data.resize(RATE / 2)
			var delay := (0.120 if big else 0.112) - 0.044 * rise
			_wood(data, rng, 0.0, pitch, 1.0, -0.085, 1.075 if big else 0.99)
			_wood(data, rng, delay, pitch * 1.485, 0.32 + 0.17 * rise, 0.37, 0.68)
			if big:
				_wood(data, rng, delay * 1.62, pitch * 2.0, 0.17, -0.41, 0.56)
				large.append(_pcm(data, level))
			else:
				normal.append(_pcm(data, level))
		var tail := PackedVector2Array()
		tail.resize(RATE / 2)
		# Arpège majeur ascendant (4:5:6), avec la note du dernier gain au milieu.
		_wood(tail, rng, 0.0, pitch * 0.8, 0.80, -0.23, 0.70)
		_wood(tail, rng, 0.090, pitch, 0.86, 0.23, 0.72)
		_wood(tail, rng, 0.190, pitch * 1.2, 1.0, 0.0, 1.04)
		finish.append(_pcm(tail, 0.132 + 0.046 * rise))
	bank.set_meta(&"normal", normal)
	bank.set_meta(&"large", large)
	bank.set_meta(&"finish", finish)
	var error := ResourceSaver.save(bank, "res://audio/mochi.res", ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		printerr(error_string(error))
	quit(error)


static func _wood(data: PackedVector2Array, rng: RandomNumberGenerator, at: float,
		f: float, volume: float, pan: float, life: float) -> void:
	# La lame résonne au-dessus de la caisse. Le maillet ajoute un souffle très bref.
	_mode(data, at, f, volume, pan, 0.072 * life, 0.0017, 0.084, 0.0056)
	_mode(data, at, f * 1.992, 0.35 * volume, -pan, 0.052 * life, 0.0019, 0.045)
	_mode(data, at, f * 3.961, 0.38 * volume, pan, 0.023 * life, 0.0013, 0.058, 0.004)
	_mode(data, at + 0.0003, f * 6.112, 0.105 * volume, -pan, 0.011, 0.0008, 0.053)
	_mode(data, at, f * 1.426, 0.164 * volume, 0.14, 0.012, 0.0013, 0.03)
	_mode(data, at, 131.0 + f * 0.08, volume * 0.46, 0.0, 0.039 * life, 0.0035, 0.24, 0.011)
	var offset := roundi(at * RATE)
	var low := 0.0
	var high := 0.0
	for i in roundi(0.054 * RATE):
		high = lerpf(high, rng.randf_range(-1.0, 1.0), 0.61)
		low = lerpf(low, high, 0.105)
		var t := float(i) / RATE
		data[offset + i] += Vector2.ONE * (high - low) * volume * 0.46 * smoothstep(0.0, 0.001, t) * exp(-t / 0.009)


static func _mode(data: PackedVector2Array, at: float, f: float, volume: float, pan: float,
		decay: float, attack: float, bend := 0.0, glide := 0.008) -> void:
	# Écarter les harmoniques qui dépasseraient la fréquence de Nyquist à l’attaque.
	if f * (1.0 + bend) >= RATE * 0.5:
		return
	var offset := roundi(at * RATE)
	var stereo := Vector2(sqrt(1.0 - pan), sqrt(1.0 + pan)) * volume
	var length := mini(data.size() - offset, roundi(5.6 * decay * RATE))
	for i in length:
		var t := float(i) / RATE
		var phase := TAU * f * (t + bend * glide * (1.0 - exp(-t / glide)))
		data[offset + i] += stereo * sin(phase) * smoothstep(0.0, attack, t) * exp(-t / decay)


static func _pcm(data: PackedVector2Array, level: float) -> AudioStreamWAV:
	# Ajouter les reflets avant de mesurer l’attaque. Parcourir à rebours pour
	# que chaque reflet ne reprenne que le son direct de l’autre canal.
	for i in range(data.size() - 1, 579, -1):
		data[i] += Vector2(data[i - 505].y, data[i - 580].x) * 0.056
		if i >= 1120:
			data[i] += Vector2(data[i - 1120].y, data[i - 950].x) * 0.039
	var energy := 0.0
	for i in RATE / 10:
		energy += data[i].length_squared()
	var scale := level / sqrt(energy / (RATE / 5.0))
	var pcm := PackedByteArray()
	pcm.resize(data.size() * 4)
	for i in data.size():
		var sample := data[i] * scale * smoothstep(0.0, 240.0, data.size() - i)
		pcm.encode_s16(i * 4, roundi(_soft(sample.x) * 32767))
		pcm.encode_s16(i * 4 + 2, roundi(_soft(sample.y) * 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = true
	wav.mix_rate = RATE
	wav.data = pcm
	return wav


static func _soft(x: float) -> float:
	return x if absf(x) < 0.45 else signf(x) * (0.45 + 0.30 * tanh((absf(x) - 0.45) / 0.30))
