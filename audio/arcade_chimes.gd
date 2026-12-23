extends RefCounted
## Transcription des oscillateurs Web Audio d’arcade dans des échantillons PCM natifs.

const Run := preload("res://arcade/run.gd")
const SAMPLE_RATE := 24000
const ATTACK := 0.012
const QUIET := 0.0001

static func build() -> Dictionary:
	var impact := _render([[165, 46, 0.18, 0.0, 0.22, true]])
	return {
		"cone": impact,
		"barrier": impact,
		"road_hazard_hit": impact,
		"delivery_box_hit": _render([[180, 90, 0.11, 0.0, 0.11, true]]),
		"bumper_contact": _coop_bus_collision(false),
		"bus_hit": impact,
		"truck_hit": impact,
		"coop_bus_contact": _coop_bus_collision(false),
		"coop_bus_impact": _coop_bus_collision(true),
		"car_hit": _render([[180, 52, 0.22, 0.0, 0.24, true], [710, 235, 0.16, 0.035, 0.12, true]]),
		"bus_crash": _render([[220, 38, 0.42, 0.0, 0.35, true], [303, 66, 0.34, 0.025, 0.22, true],
			[335, 1210, 0.59, 0.10, 0.14, false], [1160, 260, 0.72, 0.78, 0.11, false]]),
		"pothole": _render([[132, 46, 0.18, 0.0, 0.22, true]]),
		"oil": _render([[340, 100, 0.36, 0.0, 0.07, true]]),
		"spin": _render([[659, 988, 0.15, 0.0, 0.095, false], [988, 1319, 0.19, 0.095, 0.085, false]]),
		"airstyle_C": _chord([523, 784, 1047, 1319]),
		"airstyle_U": _chord([523, 784, 1047, 1319, 1568]),
		"airstyle_R": _chord([523, 784, 1047, 1319, 1568, 1976, 2093]),
		"airstyle_EPIC": _chord([392, 523, 784, 988, 1175, 1568, 1976, 2093, 2637, 3136]),
		"spell_ultra_eagle": _render([[1700, 175, 0.48, 0.0, 0.12, true], [180, 39, 0.74, 0.06, 0.27, true],
			[1260, 2600, 0.23, 0.14, 0.09, false], [2390, 940, 0.52, 0.26, 0.08, false]]),
		"spell_ultra_ram": _render([[330, 83, 0.32, 0, 0.2, true], [390, 98, 0.32, 0.12, 0.18, true],
			[444, 110, 0.36, 0.24, 0.18, true], [960, 120, 0.52, 0.32, 0.15, true]]),
		"spell_ultra_moth": _render([[196, 988, 0.64, 0, 0.12, false], [659, 130, 0.81, 0.12, 0.14, false],
			[523, 1047, 0.66, 0.22, 0.10, false]]),
		"spell_ultra_butterfly": _chord([659, 988, 1319, 1661, 1976, 2637, 1976, 2637]),
		"spell_ultra_turtle": _chord([196, 294, 392, 494, 587, 784, 988, 1175]),
		"spell_ultra_cat": _render([[610, 1010, 0.16, 0, 0.13, false], [1030, 540, 0.41, 0.13, 0.13, false],
			[1850, 1080, 0.30, 0.2, 0.048, true]]),
		"epic_paw": _render([[760, 160, 0.10, 0, 0.14, true], [200, 980, 0.13, 0.01, 0.10, false]]),
		"spell_ultra_rabbit": _chord([523, 784, 1047, 784, 1047, 1568, 2093]),
		"spell_ultra_fennec": _render([[96, 780, 0.49, 0, 0.15, true], [1010, 64, 0.65, 0.26, 0.17, true],
			[190, 41, 0.73, 0.28, 0.21, false]]),
		"spell_ultra_whale": _render([[118, 360, 0.62, 0, 0.2, false], [378, 164, 0.62, 0.46, 0.2, false],
			[800, 280, 0.74, 0.36, 0.09, true]]),
		"spell_giga_eagle": _chord([147, 220, 294, 440, 587, 880, 1175, 1760, 2349]),
		"epic_thunder": _render([[1600, 42, 0.18, 0, 0.17, true], [102, 27, 0.52, 0.02, 0.26, true],
			[440, 65, 0.19, 0.12, 0.07, true]]),
		"boost": _chord([392, 494, 659]),
		"repair": _chord([523, 659, 784]),
		"lap": _chord([523, 659, 784, 1047]),
		"toll_barrier": _render([[170, 72, 0.078, 0.0, 0.20, true],
			[126, 171, 0.54, 0.025, 0.15, true], [687, 465, 0.39, 0.085, 0.043, false],
			[290, 90, 0.082, 0.548, 0.125, true]]),
		"toll_easy": _chord([784, 659, 523]),
		"toll_hard": _chord([523, 784, 1047]),
		"ticket": _chord([784, 1175]),
		"shield": _chord([330, 523, 698]),
		"super_shield": _chord([392, 587, 784, 988, 1175]),
		"shield_block": _render([[1568, 784, 0.21, 0.0, 0.20, false], [1175, 1175, 0.27, 0.05, 0.13, false]]),
		"super_spring": _chord([659, 988, 1319, 1661]),
		"warp": _render([[1370, 88, 0.16, 0.0, 0.20, false], [97, 1420, 0.27, 0.10, 0.22, true],
			[1568, 2093, 0.19, 0.28, 0.13, false]]),
		"spell_jump": _render([[196, 988, 0.32, 0.0, 0.26, false], [92, 48, 0.16, 0.0, 0.17, true]]),
		"spell_double_jump": _render([[247, 1175, 0.30, 0.0, 0.25, false], [494, 1568, 0.25, 0.07, 0.13, false]]),
		"double_jump_again": _render([[392, 1568, 0.23, 0.0, 0.23, true], [784, 2093, 0.31, 0.08, 0.16, false]]),
		"spell_magnet": _magnet(false), "spell_super_magnet": _magnet(true),
		"spell_rocket": _render([[147, 55, 0.38, 0.0, 0.24, true], [196, 784, 0.40, 0.05, 0.17, true]]),
		"spell_bike": _render([[1661, 1661, 0.24, 0.0, 0.20, false], [2093, 2093, 0.30, 0.10, 0.18, false]]),
		"spell_super_bike": _render([[165, 659, 0.33, 0.0, 0.18, true], [1661, 1661, 0.20, 0.0, 0.22, false],
			[2093, 2093, 0.25, 0.07, 0.17, false], [2637, 2637, 0.25, 0.14, 0.11, false]]),
		"bike_land": _render([[190, 43, 0.25, 0.0, 0.29, true], [712, 190, 0.12, 0.015, 0.09, true]]),
		"bike_hit": _render([[715, 108, 0.14, 0.0, 0.18, true], [2470, 850, 0.11, 0.04, 0.12, false]]),
		"eagle_ignition": _render([[147, 37, 0.51, 0.0, 0.26, true], [220, 880, 0.30, 0.03, 0.14, true]]),
		"shock_absorber": _chord([494, 392, 330]),
		"spell_stored": _render([[615, 805, 0.095, 0.0, 0.23, true],
			[945, 1175, 0.195, 0.048, 0.27, false], [1890, 2350, 0.10, 0.048, 0.06, false]]),
		"pickup_popup": _render([[392, 1568, 0.145, 0.0, 0.23, true],
			[1047, 784, 0.15, 0.057, 0.25, false], [2094, 1568, 0.15, 0.057, 0.06, false],
			[784, 1175, 0.135, 0.128, 0.125, false]]),
		"spell_snowflake": _render([[980, 410, 0.46, 0.0, 0.15, false], [120, 58, 0.46, 0.0, 0.14, true]]),
		"spell_balloon": _render([[320, 700, 0.37, 0.0, 0.17, false], [660, 985, 0.22, 0.08, 0.09, false]]),
		"ghost": _render([[325, 660, 0.37, 0.0, 0.12, false], [530, 270, 0.38, 0.13, 0.10, false]]),
		"bumper": _chord([330, 440, 660]),
		"radar_clear": _chord([523, 784]),
		"speeding": _radar_shutter(),
		"rockfall": _render([[118, 42, 0.31, 0.0, 0.30, true], [191, 78, 0.18, 0.025, 0.13, true]]),
		"hypnosis": _render([[690, 330, 0.30, 0.0, 0.14, false], [330, 690, 0.34, 0.12, 0.12, false]]),
		"boss_drift": _tire_squeal(),
		"boss_dialogue_voice": _render([[155, 111, 0.085, 0.0, 0.31, true],
			[310, 199, 0.069, 0.0, 0.17, true], [620, 438, 0.039, 0.004, 0.09, false]]),
		"taxi_trunk_open": _render([[598, 282, 0.064, 0.0, 0.09, true], [143, 78, 0.13, 0.016, 0.15, false],
			[325, 748, 0.45, 0.055, 0.054, true]]),
		"taxi_trunk_close": _render([[119, 49, 0.18, 0.0, 0.20, false], [433, 192, 0.09, 0.0, 0.11, true],
			[821, 382, 0.06, 0.034, 0.058, true]]),
		"boss_attack": _render([[174, 54, 0.24, 0.0, 0.26, false], [632, 164, 0.17, 0.012, 0.13, true],
			[1230, 326, 0.09, 0.028, 0.052, true]]),
		"boss_player_hit": _render([[205, 68, 0.20, 0.0, 0.2, true], [474, 158, 0.17, 0.017, 0.08, false]]),
		"boss_bicycle": _render([[1240, 1132, 0.20, 0.0, 0.08, false], [1861, 1746, 0.16, 0.012, 0.04, false]]),
		"boss_hit": _render([[199, 74, 0.20, 0.0, 0.21, true], [523, 261, 0.19, 0.018, 0.09, true]]),
		"boss_defeated": _chord([392, 523, 659, 784, 1047]),
		"snowplow_dialogue_voice": _render([[243, 192, 0.089, 0.0, 0.24, true],
			[486, 407, 0.064, 0.0, 0.14, true], [972, 801, 0.045, 0.008, 0.06, false]]),
		"snowplow_snowball": _render([[410, 1120, 0.29, 0.0, 0.17, false],
			[229, 540, 0.37, 0.04, 0.15, true], [975, 240, 0.14, 0.20, 0.074, true]]),
		"snowplow_impact": _render([[136, 47, 0.30, 0.0, 0.36, true],
			[228, 68, 0.21, 0.012, 0.17, true], [802, 297, 0.19, 0.019, 0.09, false]]),
		"snowplow_ascension": _snowplow_ascension(),
		"surfer_dialogue_voice": _surfer_voice(),
		"surfer_ball_land": _surfer_ball_pop(),
		"spell_surfer_ball": _render([[180, 680, 0.16, 0.0, 0.21, true],
			[620, 1040, 0.18, 0.06, 0.11, false]]),
		"jackie_boss_started": _jackie_engine(false),
		"jackie_boss_drift": _jackie_skid(false),
		"jackie_boss_growl": _jackie_growl(),
		"jackie_dialogue_voice": _render([[238, 198, 0.081, 0.0, 0.24, true],
			[714, 603, 0.049, 0.003, 0.12, true], [1428, 1188, 0.043, 0.006, 0.06, false]]),
		"jackie_disco_drop": _render([[1568, 1175, 0.095, 0.0, 0.24, true],
			[1319, 1760, 0.11, 0.029, 0.16, true], [1976, 2349, 0.10, 0.060, 0.095, false]]),
		"jackie_attack_hypnosis": _render([[523, 784, 0.23, 0.0, 0.21, true],
			[1047, 784, 0.28, 0.035, 0.14, true], [1568, 1175, 0.24, 0.08, 0.08, false]]),
		"jackie_attack_hotdog": _render([[465, 126, 0.14, 0.0, 0.19, true],
			[155, 65, 0.12, 0.17, 0.12, true]]),
		"jackie_car_spin": _jackie_skid(true),
		"jackie_car_explosion": _jackie_explosion(),
		"jackie_boss_escape": _jackie_engine(true),
		"alien_dialogue_voice": _render([[219, 175, 0.090, 0.0, 0.21, true],
			[481, 549, 0.078, 0.0, 0.15, true], [605, 485, 0.059, 0.006, 0.06, false]]),
		"alien_boss_beam": _render([[844, 1169, 0.36, 0.0, 0.18, false],
			[188, 142, 0.53, 0.035, 0.19, true], [633, 398, 0.24, 0.13, 0.10, false]]),
		"alien_boss_hit": _render([[187, 56, 0.34, 0.0, 0.32, true],
			[1152, 548, 0.37, 0.011, 0.22, true], [749, 460, 0.42, 0.018, 0.17, false]]),
		"alien_bonus": _render([[227, 752, 0.67, 0.0, 0.21, true],
			[910, 1420, 0.49, 0.12, 0.12, false]]),
		"alien_bonus_drop": _render([[752, 227, 0.67, 0.0, 0.21, true],
			[1420, 910, 0.49, 0.12, 0.12, false]]),
		"spider_dialogue_voice": _render([[118, 83, 0.10, 0.0, 0.35, true],
			[354, 249, 0.085, 0.0, 0.19, true], [483, 390, 0.06, 0.004, 0.10, true]]),
		"spider_boss_hit": _render([[183, 65, 0.24, 0.0, 0.30, true],
			[977, 410, 0.16, 0.008, 0.20, true], [1321, 529, 0.21, 0.020, 0.08, false]]),
		"spider_stomp": _render([[146, 36, 0.35, 0.0, 0.30, true],
			[315, 74, 0.14, 0.012, 0.15, true]]),
		"spider_boss_collapse": _render([[143, 35, 0.47, 0.0, 0.38, true],
			[504, 187, 0.18, 0.09, 0.19, true], [379, 121, 0.28, 0.22, 0.24, true],
			[936, 250, 0.28, 0.31, 0.12, false], [158, 42, 0.27, 0.51, 0.30, true]]),
	}

static func _magnet(charged: bool) -> AudioStreamWAV:
	var tones := [[98, 588, 0.44, 0.0, 0.16, true], [784, 98, 0.53, 0.0, 0.12, false]]
	var delay := 0.0
	for note: int in [392, 587, 784, 988, 1175, 1568]:
		tones.append([note, note * 1.06, 0.16, delay, 0.15, false])
		delay += 0.072
	if charged:
		tones.append([220, 44, 0.35, delay, 0.26, true])
		tones.append([1568, 2350, 0.21, delay, 0.17, false])
	# Prolonger l’accord d’activation par des pulsations plus discrètes.
	var beat := Run.MAGNET_SECONDS / 10.0
	for i in range(2, 10):
		var note := 392 if i % 2 == 0 else 587
		tones.append([note, note * (2.0 if charged else 1.5), beat, i * beat, 0.065, false])
	return _render(tones)


static func _snowplow_ascension() -> AudioStreamWAV:
	const DURATION := 3.75
	var rng := RandomNumberGenerator.new()
	rng.seed = 32741
	var dry := PackedFloat32Array()
	dry.resize(roundi(DURATION * SAMPLE_RATE))
	# Un appel grave au décollage, suivi d'un cor plus ample pendant la montée.
	for call: Vector4 in [Vector4(0.0, 0.72, 82.4, 0.40), Vector4(0.78, 1.94, 110.0, 0.34)]:
		var start := roundi(call.x * SAMPLE_RATE)
		var duration := call.y
		var pitch := call.z
		var phase := 0.0
		var breath := 0.0
		for i in roundi(duration * SAMPLE_RATE):
			var t := float(i) / SAMPLE_RATE
			breath = lerpf(breath, rng.randf_range(-1.0, 1.0), 0.18)
			var bend := 1.0 - 0.075 * exp(-t / 0.07) - 0.045 * smoothstep(duration * 0.69, duration, t)
			var wobble := 0.85 * sin(TAU * 4.3 * t) + 1.4 * breath
			phase += TAU * (pitch * bend + wobble) / SAMPLE_RATE
			var attack := smoothstep(0.0, 0.09, t)
			var release := 1.0 - smoothstep(duration * 0.60, duration, t)
			var brass := 0.55 * sin(phase) + 0.30 * sin(2.0 * phase) + 0.23 * sin(3.0 * phase)
			var edge := 0.14 * sin(4.0 * phase) + 0.09 * sin(5.0 * phase) + 0.12 * breath
			dry[start + i] += call.w * attack * release * (brass + attack * edge)

	# Les toms accompagnent la montée et laissent les deux appels respirer.
	for hit: Vector3 in [Vector3(0.16, 86.0, 0.31), Vector3(0.55, 116.0, 0.22),
			Vector3(0.94, 75.0, 0.36), Vector3(1.38, 101.0, 0.24), Vector3(1.72, 70.0, 0.30)]:
		var start := roundi(hit.x * SAMPLE_RATE)
		for i in roundi(0.48 * SAMPLE_RATE):
			var t := float(i) / SAMPLE_RATE
			var phase := TAU * (hit.y * t + 0.95 * (1.0 - exp(-t / 0.024)))
			var body := (sin(phase) + 0.22 * sin(1.58 * phase)) * exp(-t / 0.105)
			var strike := rng.randf_range(-1.0, 1.0) * 0.25 * exp(-t / 0.021)
			var envelope := smoothstep(0.0, 0.006, t) * (1.0 - smoothstep(0.34, 0.48, t))
			dry[start + i] += hit.z * envelope * (body + strike)

	var samples := dry.duplicate()
	for echo: Vector2 in [Vector2(0.071, 0.24), Vector2(0.139, 0.19), Vector2(0.257, 0.14),
			Vector2(0.413, 0.10), Vector2(0.606, 0.07), Vector2(0.893, 0.04)]:
		var offset := roundi(echo.x * SAMPLE_RATE)
		for i in range(offset, samples.size()):
			samples[i] += echo.y * dry[i - offset]
	return _pcm(samples)


static func _surfer_voice() -> AudioStreamWAV:
	const DURATION := 0.082
	var samples := PackedFloat32Array()
	samples.resize(roundi(DURATION * SAMPLE_RATE))
	var phase := 0.0
	for i in samples.size():
		var t := float(i) / SAMPLE_RATE
		var lift := sin(PI * (t / DURATION))
		var pitch := lerpf(228.0, 172.0, t / DURATION) + 71.0 * lift
		phase = fposmod(phase + pitch / SAMPLE_RATE, 1.0)
		var duty := lerpf(0.18, 0.40, lift)
		var pulse := 1.0 - duty if phase < duty else -duty
		var formant := sin(TAU * phase * 3.0) * (1.0 - lift * 0.57)
		var envelope := smoothstep(0.0, 0.005, t) * (1.0 - smoothstep(0.037, DURATION, t))
		samples[i] = envelope * (0.55 * pulse + 0.11 * formant)
	return _pcm(samples)


static func _surfer_ball_pop() -> AudioStreamWAV:
	const DURATION := 0.105
	var rng := RandomNumberGenerator.new()
	rng.seed = 28160
	var samples := PackedFloat32Array()
	samples.resize(roundi(DURATION * SAMPLE_RATE))
	var phase := 0.0
	var noise := 0.0
	for i in samples.size():
		var t := float(i) / SAMPLE_RATE
		if i % 6 == 0:
			noise = 1.0 if (rng.randi() & 1) != 0 else -1.0
		var pitch := lerpf(118.0, 1140.0, exp(-t / 0.011))
		phase = fposmod(phase + pitch / SAMPLE_RATE, 1.0)
		var ring := 1.0 if phase < 0.25 else -1.0 / 3.0
		var crack := noise * (0.67 * exp(-t / 0.010) + 0.24 * exp(-absf(t - 0.012) / 0.004))
		var envelope := smoothstep(0.0, 0.0012, t) * (1.0 - smoothstep(0.058, DURATION, t))
		samples[i] = envelope * (crack + 0.33 * ring * exp(-t / 0.024))
	return _pcm(samples)


static func spider_sweep() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(SAMPLE_RATE / 2)
	for i in samples.size():
		var turn := TAU * float(i) / samples.size()
		var fundamental := sin(turn * 92.0 + 1.4 * sin(turn * 3.0))
		var buzz := (2.0 / PI) * asin(sin(turn * 173.0 + 2.1 * sin(turn * 5.0)))
		var whistle := sin(turn * 306.0 + 1.4 * sin(turn * 7.0))
		var pulse := 0.75 + 0.25 * cos(turn * 10.0)
		samples[i] = 0.22 * fundamental + pulse * (0.22 * buzz + 0.11 * whistle)
	var stream := _pcm(samples)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = samples.size()
	return stream

static func spider_charge(duration: float) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(roundi(duration * SAMPLE_RATE))
	var phase := 0.0
	for i in samples.size():
		var t := float(i) / SAMPLE_RATE
		var progress := t / duration
		var pitch := lerpf(105.0, 830.0, pow(progress, 1.65))
		phase += TAU * pitch / SAMPLE_RATE
		var tremolo := 0.73 + 0.27 * sin(TAU * (4.0 * t + 1.8 * t * t))
		var buzz := (2.0 / PI) * asin(sin(phase + 0.55 * sin(phase * 0.5)))
		var attack := smoothstep(0.0, 0.05, t)
		var release := 1.0 - smoothstep(duration - 0.012, duration, t)
		samples[i] = attack * release * tremolo * (0.16 + 0.39 * progress) * buzz
	return _pcm(samples)

static func alien_flight() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(SAMPLE_RATE * 2)
	# Les oscillateurs bouclent tous sur un nombre entier de cycles.
	for i in samples.size():
		var turn := TAU * float(i) / samples.size()
		var warble := 1.55 * sin(turn * 7.0) + 0.34 * sin(turn * 3.0)
		var pulse := 0.70 + 0.30 * cos(turn * 13.0 + 0.25 * sin(turn))
		var hum := 0.24 * sin(turn * 168.0 + 0.44 * sin(turn * 4.0))
		var whine := 0.23 * sin(turn * 546.0 + warble) + 0.10 * sin(turn * 938.0 + 1.55 * warble)
		var resonance := 0.10 * sin(turn * 251.0 + 0.56 * sin(turn * 5.0))
		samples[i] = hum + pulse * (resonance + whine)
	var stream := _pcm(samples)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = samples.size()
	return stream


static func _chord(pitches: Array) -> AudioStreamWAV:
	var notes := []
	for i in pitches.size():
		notes.append([pitches[i], pitches[i], 0.22, i * 0.075, 0.105, false])
	return _render(notes)


static func _jackie_engine(escaping: bool) -> AudioStreamWAV:
	var duration := 2.45 if escaping else 3.2
	var samples := PackedFloat32Array()
	samples.resize(roundi(duration * SAMPLE_RATE))
	var phase := 0.0
	var second_phase := 0.0
	for i in samples.size():
		var t := float(i) / SAMPLE_RATE
		var progress := t / duration
		var gear := fposmod(t / 0.78, 1.0)
		var pitch := 75.0 + 92.0 * progress + 72.0 * smoothstep(0.0, 0.96, gear)
		var gain := smoothstep(0.0, 0.78, progress) * (1.0 - smoothstep(0.92, 1.0, progress))
		if escaping:
			pitch *= lerpf(1.0, 0.73, smoothstep(0.28, 1.0, progress))
			gain = smoothstep(0.0, 0.12, progress) * (1.0 - smoothstep(0.29, 1.0, progress))
		phase = fposmod(phase + pitch / SAMPLE_RATE, 1.0)
		second_phase = fposmod(second_phase + pitch * 1.055 / SAMPLE_RATE, 1.0)
		var cylinders := 0.49 * _pulse(phase, 0.36) + 0.26 * _pulse(second_phase, 0.20)
		cylinders += 0.09 * _pulse(fposmod(phase * 3.0, 1.0), 0.22)
		var shift := 0.86 + 0.14 * smoothstep(0.0, 0.17, gear)
		samples[i] = gain * shift * cylinders
	return _chip_pcm(samples)


static func _jackie_skid(spinning: bool) -> AudioStreamWAV:
	var duration := 0.55 if spinning else 0.82
	var samples := PackedFloat32Array()
	samples.resize(roundi(duration * SAMPLE_RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 33531 if spinning else 8728
	var phase := 0.0
	var noise := 0.0
	for i in samples.size():
		var t := float(i) / SAMPLE_RATE
		if i % 4 == 0:
			noise = rng.randf_range(-1.0, 1.0)
		var pitch := lerpf(1560.0, 850.0, t / duration) + 190.0 * sin(TAU * t * (11.0 if spinning else 4.0))
		phase = fposmod(phase + pitch / SAMPLE_RATE, 1.0)
		var envelope := smoothstep(0.0, 0.026, t) * (1.0 - smoothstep(0.15, duration, t))
		samples[i] = envelope * (0.32 * noise + 0.39 * _pulse(phase, 0.19))
	return _chip_pcm(samples)


static func _jackie_growl() -> AudioStreamWAV:
	const DURATION := 0.57
	var samples := PackedFloat32Array()
	samples.resize(roundi(DURATION * SAMPLE_RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 61121
	var voice_phase := 0.0
	var noise := 0.0
	for i in samples.size():
		var t := float(i) / SAMPLE_RATE
		var rasp := sin(TAU * 29.0 * t) + 0.37 * sin(TAU * 51.0 * t)
		var onset := smoothstep(0.018, 0.23, t)
		var pitch := lerpf(184.0, 236.0, onset) - 48.0 * smoothstep(0.29, DURATION, t) + 7.0 * rasp
		voice_phase = fposmod(voice_phase + pitch / SAMPLE_RATE, 2.0)
		if i % 4 == 0:
			noise = rng.randf_range(-1.0, 1.0)
		var glottis := fposmod(voice_phase, 1.0)
		var ring := pow(1.0 - glottis, 3.0)
		var vowel := lerpf(2.4, 3.5, onset)
		var formants := sin(TAU * vowel * glottis) + 0.52 * sin(TAU * 6.1 * glottis)
		formants += 0.22 * sin(TAU * 11.4 * glottis)
		var voice := 0.41 * ring * formants + 0.11 * _pulse(voice_phase / 2.0, 0.32)
		var envelope := smoothstep(0.0, 0.045, t) * (1.0 - smoothstep(0.30, DURATION, t))
		samples[i] = envelope * (voice * (0.86 + 0.14 * rasp) + noise * lerpf(0.22, 0.08, onset))
	return _chip_pcm(samples)


static func _jackie_explosion() -> AudioStreamWAV:
	const DURATION := 0.48
	var samples := PackedFloat32Array()
	samples.resize(roundi(DURATION * SAMPLE_RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 56631
	var noise := 0.0
	for i in samples.size():
		var t := float(i) / SAMPLE_RATE
		if i % 6 == 0:
			noise = rng.randf_range(-1.0, 1.0)
		var phase := 48.0 * t + 6.2 * (1.0 - exp(-t * 15.0))
		var body := 0.38 * _pulse(fposmod(phase, 1.0), 0.42) * exp(-t * 9.0)
		var sparks := 0.49 * noise * exp(-t * 13.0)
		samples[i] = smoothstep(0.0, 0.003, t) * (1.0 - smoothstep(0.33, DURATION, t)) * (body + sparks)
	return _chip_pcm(samples)


static func _pulse(phase: float, duty: float) -> float:
	return 1.0 - duty if phase < duty else -duty


static func _chip_pcm(samples: PackedFloat32Array) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(samples.size())
	for i in samples.size():
		pcm.encode_s8(i, roundi(clampf(samples[i], -1, 1) * 127.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = pcm
	return stream


# Le son d’obturateur généré ici est dédié au domaine public sous CC0 1.0.
# https://creativecommons.org/publicdomain/zero/1.0/
static func _radar_shutter() -> AudioStreamWAV:
	const DURATION := 0.18
	var rng := RandomNumberGenerator.new()
	rng.seed = 9329
	var pcm := PackedByteArray()
	pcm.resize(roundi(DURATION * SAMPLE_RATE))
	var phase := 0.0
	for i in pcm.size():
		var t := float(i) / SAMPLE_RATE
		var pitch := lerpf(380.0, 1570.0, exp(-26.0 * t))
		phase = fposmod(phase + pitch / SAMPLE_RATE, 1.0)
		var pulse := 1.0 if phase < 0.25 else -1.0 / 3.0
		var click := 0.26 * exp(-t / 0.008) + 0.12 * exp(-absf(t - 0.028) / 0.004)
		var sample := click * rng.randf_range(-1.0, 1.0) + 0.45 * pulse * exp(-t / 0.034)
		var envelope := smoothstep(0.0, 0.0015, t) * (1.0 - smoothstep(0.13, DURATION, t))
		pcm.encode_s8(i, roundi(sample * envelope * 127.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = pcm
	return stream

static func _coop_bus_collision(hard: bool) -> AudioStreamWAV:
	var duration := 0.23 if hard else 0.10
	var body_pitch := 96.0 if hard else 168.0
	var body_gain := 0.43 if hard else 0.19
	var noise_gain := 0.26 if hard else 0.16
	var metal_decay := 27.0 if hard else 49.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 24881
	var samples := PackedFloat32Array()
	samples.resize(roundi(duration * SAMPLE_RATE))
	var low_noise := 0.0
	for i in samples.size():
		var t := float(i) / SAMPLE_RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low_noise = lerpf(low_noise, noise, 0.19)
		# Le grave vient de la caisse. Les résonances courtes évoquent la tôle.
		var phase := TAU * (body_pitch * t + 1.35 * (1.0 - exp(-t / 0.025)))
		var body := body_gain * (sin(phase) + 0.24 * sin(phase * 1.73)) * exp(-t * metal_decay)
		var metal := (0.12 * sin(TAU * 579.0 * t) + 0.075 * sin(TAU * 1279.0 * t)) * exp(-t * metal_decay * 1.65)
		var strike := noise_gain * (noise - low_noise) * exp(-t * 93.0)
		var envelope := smoothstep(0.0, 0.002, t) * (1.0 - smoothstep(duration - 0.025, duration, t))
		samples[i] = envelope * (strike + body + metal)
	return _pcm(samples)


static func _tire_squeal() -> AudioStreamWAV:
	const DURATION := 0.82
	var rng := RandomNumberGenerator.new()
	rng.seed = 14771
	var samples := PackedFloat32Array()
	samples.resize(roundi(DURATION * SAMPLE_RATE))
	var phase := 0.0
	var slow_noise := 0.0
	var fast_noise := 0.0
	for i in samples.size():
		var t := float(i) / SAMPLE_RATE
		var noise := rng.randf_range(-1.0, 1.0)
		slow_noise = lerpf(slow_noise, noise, 0.16)
		fast_noise = lerpf(fast_noise, noise, 0.54)
		var friction := 1.62 * (fast_noise - slow_noise) + 0.29 * noise
		var pitch := lerpf(1740.0, 940.0, t / DURATION) + 120.0 * sin(TAU * 8.0 * t) + 240.0 * slow_noise
		phase += TAU * pitch / SAMPLE_RATE
		var whistle := sin(phase) + 0.34 * sin(2.04 * phase) + 0.13 * sin(3.09 * phase)
		var grip := 0.86 + 0.14 * sin(TAU * 23.0 * t)
		var envelope := smoothstep(0.0, 0.045, t) * (1.0 - smoothstep(0.29, DURATION, t))
		samples[i] = envelope * grip * (0.26 * whistle + 0.36 * friction)
	return _pcm(samples)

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
	return _pcm(samples)

static func _pcm(samples: PackedFloat32Array) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in samples.size():
		pcm.encode_s16(i * 2, roundi(clampf(samples[i], -1, 1) * 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = pcm
	return stream
