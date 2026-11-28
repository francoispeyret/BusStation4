extends RefCounted
## Transcription des oscillateurs Web Audio d’arcade dans des échantillons PCM natifs.

const SAMPLE_RATE := 24000
const ATTACK := 0.012
const QUIET := 0.0001

static func build() -> Dictionary:
	var impact := _render([[165, 46, 0.18, 0.0, 0.22, true]])
	return {
		"cone": impact,
		"barrier": impact,
		"bus_hit": impact,
		"car_hit": _render([[180, 52, 0.22, 0.0, 0.24, true], [710, 235, 0.16, 0.035, 0.12, true]]),
		"bus_crash": _render([[220, 38, 0.42, 0.0, 0.35, true], [303, 66, 0.34, 0.025, 0.22, true],
			[335, 1210, 0.59, 0.10, 0.14, false], [1160, 260, 0.72, 0.78, 0.11, false]]),
		"pothole": _render([[132, 46, 0.18, 0.0, 0.22, true]]),
		"oil": _render([[340, 100, 0.36, 0.0, 0.07, true]]),
		"spin": _render([[659, 988, 0.15, 0.0, 0.095, false], [988, 1319, 0.19, 0.095, 0.085, false]]),
		"boost": _chord([392, 494, 659]),
		"repair": _chord([523, 659, 784]),
		"lap": _chord([523, 659, 784, 1047]),
		"ticket": _chord([784, 1175]),
		"shield": _chord([330, 523, 698]),
		"shock_absorber": _chord([494, 392, 330]),
		"snowflake": _render([[980, 410, 0.46, 0.0, 0.15, false], [120, 58, 0.46, 0.0, 0.14, true]]),
		"ghost": _render([[325, 660, 0.37, 0.0, 0.12, false], [530, 270, 0.38, 0.13, 0.10, false]]),
		"bumper": _chord([330, 440, 660]),
		"radar_clear": _chord([523, 784]),
		"speeding": _render([[440, 330, 0.16, 0.0, 0.16, true], [330, 165, 0.24, 0.10, 0.18, true]]),
		"rockfall": _render([[118, 42, 0.31, 0.0, 0.30, true], [191, 78, 0.18, 0.025, 0.13, true]]),
		"boss_started": _render([[220, 208, 0.26, 0.0, 0.14, true], [329, 311, 0.26, 0.0, 0.08, true],
			[220, 196, 0.36, 0.23, 0.15, true], [329, 294, 0.36, 0.23, 0.08, true]]),
		"boss_attack": _render([[440, 171, 0.22, 0.0, 0.11, true]]),
		"boss_player_hit": _render([[205, 68, 0.20, 0.0, 0.2, true], [474, 158, 0.17, 0.017, 0.08, false]]),
		"boss_bicycle": _render([[1240, 1132, 0.20, 0.0, 0.08, false], [1861, 1746, 0.16, 0.012, 0.04, false]]),
		"boss_hit": _render([[199, 74, 0.20, 0.0, 0.21, true], [523, 261, 0.19, 0.018, 0.09, true]]),
		"boss_defeated": _chord([392, 523, 659, 784, 1047]),
	}

static func _chord(pitches: Array) -> AudioStreamWAV:
	var notes := []
	for i in pitches.size():
		notes.append([pitches[i], pitches[i], 0.22, i * 0.075, 0.105, false])
	return _render(notes)

static func _render(notes: Array) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	for note: Array in notes:
		var count := roundi(float(note[2]) * SAMPLE_RATE)
		var start := roundi(float(note[3]) * SAMPLE_RATE)
		if start + count > samples.size():
			samples.resize(start + count)
		var phase := 0.0
		var frequency: float = note[0]
		var pitch_step := pow(float(note[1]) / frequency, 1.0 / count)
		var attack_count := roundi(ATTACK * SAMPLE_RATE)
		var attack_step := pow(float(note[4]) / QUIET, 1.0 / attack_count)
		var decay_step := pow(QUIET / float(note[4]), 1.0 / (count - attack_count))
		var amplitude := QUIET
		for i in count:
			var wave := sin(phase)
			if note[5]:
				wave = (2.0 / PI) * asin(wave)
			samples[start + i] += amplitude * wave
			phase += TAU * frequency / SAMPLE_RATE
			frequency *= pitch_step
			amplitude *= attack_step if i < attack_count else decay_step
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in samples.size():
		pcm.encode_s16(i * 2, roundi(clampf(samples[i], -1, 1) * 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = pcm
	return stream
