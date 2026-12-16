extends RefCounted

const Chimes := preload("res://audio/arcade_chimes.gd")
const Michu := preload("res://arcade/bosses/michu.gd")
const RATE := Chimes.SAMPLE_RATE


static func build() -> Dictionary:
	var siren := _siren()
	return {
		"michu_announced": Chimes._render([[870, 870, 0.19, 0.0, 0.16, true],
			[580, 580, 0.24, 0.12, 0.19, true], [870, 870, 0.34, 0.24, 0.18, true]]),
		"michu_at_limit": Chimes._render([[440, 392, 0.25, 0.0, 0.21, true],
			[392, 330, 0.22, 0.11, 0.18, true]]),
		"michu_boss_started": siren,
		"michu_grenade_started": siren,
		"michu_baton_started": siren,
		"michu_jet_started": _water(),
		"michu_stops_started": Chimes._render([[1240, 330, 0.24, 0.0, 0.23, true],
			[1390, 370, 0.24, 0.13, 0.23, true], [1560, 415, 0.24, 0.26, 0.23, true]]),
		"michu_strike": Chimes._render([[415, 53, 0.35, 0.0, 0.37, true],
			[122, 48, 0.28, 0.0, 0.40, true], [1280, 730, 0.12, 0.01, 0.19, false]]),
		"michu_boss_hit": Chimes._render([[196, 61, 0.43, 0.0, 0.48, true],
			[922, 419, 0.15, 0.0, 0.25, true], [442, 1790, 0.39, 0.11, 0.17, true]]),
	}


# Deux appels à deux tons. La hauteur glisse par paliers entre les notes.
static func _siren() -> AudioStreamWAV:
	const NOTE := 0.38
	const SECONDS := NOTE * 4.0
	var samples := PackedFloat32Array()
	samples.resize(roundi(SECONDS * RATE))
	var phase := 0.0
	for i in samples.size():
		var t := float(i) / RATE
		var onset := fmod(t, NOTE)
		var rise := snappedf(smoothstep(0.0, 0.042, onset), 0.125)
		var high := rise if floori(t / NOTE) % 2 == 0 else 1.0 - rise
		phase = fposmod(phase + lerpf(435.0, 580.0, high) / RATE, 1.0)
		var pulse := Chimes._pulse(phase, 0.36)
		var ring := sin(TAU * phase) + 0.12 * sin(TAU * phase * 2.0)
		var envelope := smoothstep(0.0, 0.022, t) * (1.0 - smoothstep(SECONDS - 0.20, SECONDS, t))
		samples[i] = envelope * (0.17 * pulse + 0.10 * ring)
	return Chimes._chip_pcm(samples)


static func _water() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(roundi(Michu.JET_SECONDS * RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4507
	var rumble := 0.0
	var spray := 0.0
	for i in samples.size():
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		rumble = lerpf(rumble, noise, 0.06)
		spray = lerpf(spray, noise, 0.49)
		var pressure := 0.79 + 0.12 * sin(TAU * t * 9.0) + 0.09 * sin(TAU * t * 22.0)
		var release := 1.0 - smoothstep(Michu.JET_SECONDS - 0.27, Michu.JET_SECONDS, t)
		samples[i] = smoothstep(0.0, 0.055, t) * release * pressure * (0.48 * rumble + 0.14 * spray)
	return Chimes._chip_pcm(samples)
