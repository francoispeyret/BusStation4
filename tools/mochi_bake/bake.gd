extends SceneTree
## Génère la banque stéréo Mochi sans synthèse pendant le chargement du jeu.
## godot --headless --script res://tools/mochi_bake/bake.gd

const RATE := 24000
const PITCH := [1.0, 1.125, 1.25, 1.5, 1.6875, 2.0, 2.25, 2.5, 2.8125, 3.0]


func _initialize() -> void:
	var bank := Resource.new()
	var normal: Array[AudioStreamWAV] = []
	var large: Array[AudioStreamWAV] = []
	var finish: Array[AudioStreamWAV] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 42341
	for index in PITCH.size():
		var pitch := 294.0 * pow(PITCH[index], 1.04)
		var rise := minf(index / 7.0, 1.0)
		# Crescendo de 0,7 dB par gain, plafonné pour les longues séries.
		var level := 0.140 * db_to_linear(0.7 * mini(index, 8))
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
		_wood(tail, rng, 0.0, pitch * 0.749, 0.53, -0.23, 0.93)
		_wood(tail, rng, 0.048, pitch * 0.5, 0.66, 0.17, 1.18)
		_mode(tail, 0.049, pitch * 1.502, 0.19, 0.16, 0.098, 0.003)
		finish.append(_pcm(tail, 0.225 + 0.080 * rise))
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
	var offset := roundi(at * RATE)
	var stereo := Vector2(sqrt(1.0 - pan), sqrt(1.0 + pan)) * volume
	var length := mini(data.size() - offset, roundi(5.6 * decay * RATE))
	for i in length:
		var t := float(i) / RATE
		var phase := TAU * f * (t + bend * glide * (1.0 - exp(-t / glide)))
		data[offset + i] += stereo * sin(phase) * smoothstep(0.0, attack, t) * exp(-t / decay)


static func _pcm(data: PackedVector2Array, level: float) -> AudioStreamWAV:
	# Caler l'énergie de l'attaque sur la référence Mochi, avant les réglages de volume.
	var energy := 0.0
	for i in RATE / 10:
		energy += data[i].length_squared()
	var scale := level / sqrt(energy / (RATE / 5.0))
	var pcm := PackedByteArray()
	pcm.resize(data.size() * 4)
	for i in data.size():
		var sample := data[i]
		# Reflets courts de la boîte de résonance vers l’autre canal.
		if i >= 580:
			sample += Vector2(data[i - 505].y, data[i - 580].x) * 0.056
		if i >= 1120:
			sample += Vector2(data[i - 1120].y, data[i - 950].x) * 0.039
		sample *= scale * smoothstep(0.0, 240.0, data.size() - i)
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
