extends RefCounted

const Chimes := preload("res://audio/arcade_chimes.gd")
const Gwen := preload("res://arcade/bosses/gwen.gd")
const RATE := Chimes.SAMPLE_RATE


static func build() -> Dictionary:
	var cry := Chimes._render([[1780, 920, 0.28, 0.0, 0.34, false],
		[2670, 1830, 0.19, 0.012, 0.16, false], [1160, 730, 0.13, 0.18, 0.11, true]])
	var metal := Chimes._render([[428, 152, 0.21, 0.0, 0.34, true],
		[1930, 1290, 0.13, 0.0, 0.30, false], [3170, 2740, 0.17, 0.007, 0.15, false]])
	return {
		"gwen_dialogue_voice": Chimes._render([[278, 223, 0.085, 0.0, 0.27, true],
			[810, 669, 0.048, 0.006, 0.14, true], [1150, 1003, 0.043, 0.007, 0.06, false]]),
		"gwen_eagle_hit": cry,
		"spell_gwen_eagle": Chimes._render([[1600, 3200, 0.49, 0.0, 0.13, false],
			[2850, 1780, 0.66, 0.16, 0.22, false], [425, 1110, 0.37, 0.20, 0.07, true]]),
		"gwen_cutting": _rattle(Gwen.CUT_SECONDS, 178, 246, 0.24, false),
		"gwen_tree_fall": _rattle(0.55, 119, 41, 0.34, true),
		"gwen_sweep_warning": Chimes._render([[554, 554, 0.14, 0.0, 0.16, true],
			[554, 554, 0.14, 0.29, 0.18, true], [831, 831, 0.23, 0.58, 0.19, true]]),
		"gwen_sweep": Chimes._render([[478, 141, 0.50, 0.0, 0.16, true],
			[1210, 630, 0.43, 0.07, 0.09, false]]),
		"gwen_saw_contact": metal,
		"gwen_saw_blocked": metal,
		"spell_saw_impact": metal,
		"spell_saw_ricochet": Chimes._render([[2250, 1240, 0.08, 0.0, 0.24, false],
			[690, 402, 0.10, 0.0, 0.19, true]]),
		"spell_gwen_saw": Chimes._render([[432, 740, 0.32, 0.0, 0.19, true],
			[1520, 705, 0.37, 0.11, 0.11, false]]),
		"gwen_crash": _rattle(0.98, 141, 32, 0.63, true),
	}


static func _rattle(duration: float, start_pitch: float, end_pitch: float, gain: float, burst: bool) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(roundi(duration * RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 63206
	var phase := 0.0
	var grit := 0.0
	for index in samples.size():
		var t := float(index) / RATE
		var progress := t / duration
		var pitch := lerpf(start_pitch, end_pitch, progress) + 22.0 * sin(TAU * t * 9.0)
		phase = fposmod(phase + pitch / RATE, 1.0)
		if index % 5 == 0:
			grit = 1.0 if rng.randi() % 2 == 0 else -1.0
		var buzz := 1.0 if phase < 0.30 else -0.43
		var pulse := 0.77 + 0.23 * sin(TAU * 37.0 * t)
		var release := 1.0 - smoothstep(0.68, 1.0, progress)
		if burst:
			release *= exp(-4.3 * progress) + 0.37 * exp(-absf(progress - 0.34) * 23.0)
		var envelope := smoothstep(0.0, 0.006, t) * release
		samples[index] = gain * envelope * (pulse * buzz + 0.46 * grit)
	return Chimes._pcm(samples)
