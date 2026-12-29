extends Node
## Coordonne les lecteurs de la course, les ambiances et les transitions des boss.

const EffectPlayer := preload("res://audio/effect_player.gd")
const MOTOR := preload("res://audio/bus-engine.wav")
const ROCKET := preload("res://audio/rocket-engine.wav")
const HORN := preload("res://audio/departure-horn.wav")
const RAMP := preload("res://audio/ramp-boing.wav")
const SPRING := preload("res://audio/spring-boing.wav")
const AIR_BRAKE := preload("res://audio/air-brake.wav")
const SHIELD_BREAK := preload("res://audio/shield-break.wav")
const BOSS_TRACK := preload("res://audio/boss/taxi-battle-epic.ogg")
const ALIEN_TRACK := preload("res://audio/boss/alien-mesa-signal.ogg")
const ALIEN_ESCAPE := preload("res://audio/boss/alien-escape.wav")
const SPIDER_TRACK := preload("res://audio/boss/spider-battle.ogg")
const SPIDER_LASER := preload("res://audio/boss/spider-laser.ogg")
const SPIDER_DISCHARGE := preload("res://audio/boss/spider-discharge.ogg")
const SPIDER_EXPLOSION := EffectPlayer.SPIDER_EXPLOSION
const SPIDER_GROWL := preload("res://audio/boss/spider-growl.wav")
const SNOWPLOW_TRACK := preload("res://audio/boss/snowplow-battle.ogg")
const SURFER_TRACK := preload("res://audio/boss/surfer-battle.ogg")
const SURFER_WAVES := preload("res://audio/boss/surfer-waves.ogg")
const GWEN_TRACK := preload("res://audio/boss/gwen-battle.wav")
const MICHU_TRACK := preload("res://audio/boss/michu-battle.wav")
const MICHU_ORDERS := preload("res://audio/boss/michu-orders.wav")
const Michu := preload("res://arcade/bosses/michu.gd")
const MichuSounds := preload("res://audio/michu_sounds.gd")
const Gwen := preload("res://arcade/bosses/gwen.gd")
const GwenSounds := preload("res://audio/gwen_sounds.gd")
const Run := preload("res://arcade/run.gd")
const JACKIE_TRACK := preload("res://audio/boss/jackie-battle.ogg")
const BOSS_LAUGH := preload("res://audio/boss/taxi-laugh.wav")
const BOSS_SCREAM := preload("res://audio/boss/taxi-scream.wav")
const BOSS_EXPLOSION := preload("res://audio/boss/taxi-explosion.wav")
const Chimes := preload("res://audio/arcade_chimes.gd")
const AlienRide := preload("res://arcade/alien_ride.gd")
const Spider := preload("res://arcade/bosses/spider.gd")
const SPIDER_ID := "mechanical_spider"
const SNOWPLOW_ID := "snowplow"
const SURFER_ID := "surfer"
const JACKIE_ID := "jackie_tuning"
const MASTER_GAIN := 0.45
const MOCHI := preload("res://audio/mochi.res")
const SCORE_GAIN := 0.30
const BOSS_MUSIC_GAIN := 0.34
const SURFER_WAVES_GAIN := 0.18
const BOSS_VOICE_PITCHES := [1.0, 0.86, 0.96, 1.08, 0.89, 1.02, 0.83]

var motor := AudioStreamPlayer.new()
var rocket := AudioStreamPlayer.new()
var cue := AudioStreamPlayer.new()
var _tones := EffectPlayer.new()
var _last_score_frame := -1
var _last_score_sample: AudioStreamWAV
var boss_music := AudioStreamPlayer.new()
var alien_flight := AudioStreamPlayer.new()
var spider_cannon := AudioStreamPlayer.new()
var surfer_waves := AudioStreamPlayer.new()
var _samples: Dictionary
var _taxi_boss_loop: AudioStreamOggVorbis
var _alien_boss_loop: AudioStreamOggVorbis
var _spider_boss_loop: AudioStreamOggVorbis
var _snowplow_boss_loop: AudioStreamOggVorbis
var _surfer_boss_loop: AudioStreamOggVorbis
var _surfer_waves_gain := 0.0
var _jackie_boss_loop: AudioStreamOggVorbis
var _spider_sweep: AudioStreamWAV
var _spider_charge: AudioStreamWAV
var _spider_spoke := false
var _spider_outro_silent := false
var _boss_music_gain := 0.0
var _voice_syllable := 0
var _previous_speed := 48.0
var _motor_gain := 0.0
var _sample_time := -1.0
var _shutdown_pitch := 0.0
var _shutdown_gain := 0.0
var _finish_cue_played := false
var _synthesis := Thread.new()


# Le synthétiseur ne consulte ni les lecteurs, ni l’arbre de scène. Les ressources
# qu’il produit ne rejoignent les lecteurs qu'après la fin du calcul.
static func _synthesize() -> Dictionary:
	var samples := Chimes.build()
	samples.merge(GwenSounds.build())
	samples.merge(MichuSounds.build())
	return {"samples": samples, "flight": Chimes.alien_flight(),
		"sweep": Chimes.spider_sweep(), "charge": Chimes.spider_charge(Spider.CHARGE_SECONDS)}


func begin_synthesis() -> void:
	_synthesis.start(_synthesize)


func finish_synthesis() -> void:
	if not _synthesis.is_started():
		return
	while _synthesis.is_alive():
		await get_tree().process_frame
	_install_sounds(_synthesis.wait_to_finish())


func _exit_tree() -> void:
	if _synthesis.is_started():
		_synthesis.wait_to_finish()


func _ready() -> void:
	for player in [motor, rocket, cue, _tones, boss_music, alien_flight, spider_cannon, surfer_waves]:
		player.bus = &"BossMusic" if player == boss_music else &"SoundEffects"
		add_child(player)
		player.volume_db = linear_to_db(MASTER_GAIN)
	motor.stream = MOTOR
	rocket.stream = ROCKET
	_taxi_boss_loop = _looping_track(BOSS_TRACK)
	_alien_boss_loop = _looping_track(ALIEN_TRACK)
	_spider_boss_loop = _looping_track(SPIDER_TRACK)
	_snowplow_boss_loop = _looping_track(SNOWPLOW_TRACK)
	_surfer_boss_loop = _looping_track(SURFER_TRACK)
	surfer_waves.stream = _looping_track(SURFER_WAVES)
	_jackie_boss_loop = _looping_track(JACKIE_TRACK)
	spider_cannon.volume_db = linear_to_db(MASTER_GAIN * 0.45)
	boss_music.stream = _taxi_boss_loop
	if not _synthesis.is_started():
		_install_sounds(_synthesize())


func _install_sounds(sounds: Dictionary) -> void:
	alien_flight.stream = sounds.flight
	_spider_sweep = sounds.sweep
	_spider_charge = sounds.charge
	_samples = sounds.samples
	for spell: String in Run.SPELLS:
		_samples[spell] = _samples["spell_stored"]
	_samples["jump_stored"] = _samples["spell_stored"]
	_samples["spell_super_eagle"] = _samples["spell_gwen_eagle"]
	_samples["spell_mega_eagle"] = _samples["spell_gwen_eagle"]
	_samples["spell_super_saw"] = _samples["spell_gwen_saw"]
	_samples["rabbit_bounce"] = _samples["double_jump_again"]
	_samples["shield_used"] = SHIELD_BREAK
	_samples["bumper_used"] = SHIELD_BREAK
	_samples["boss_laugh"] = BOSS_LAUGH
	_samples["boss_scream"] = BOSS_SCREAM
	_samples["boss_hit"] = BOSS_EXPLOSION
	_samples["boss_crash"] = BOSS_EXPLOSION
	_samples["boss_explosion"] = BOSS_EXPLOSION
	_samples["alien_boss_escape"] = ALIEN_ESCAPE
	_samples["boss_barrage"] = _samples["boss_attack"]
	_samples["oil_spill"] = _samples["oil"]
	_samples["spider_sweep_started"] = SPIDER_LASER
	_samples["spider_charge_fired"] = SPIDER_DISCHARGE
	_samples["spider_laser_hit"] = _samples["boss_player_hit"]
	_samples["spider_blast_hit"] = _samples["boss_player_hit"]
	_samples["snowplow_bank_hit"] = _samples["snowplow_impact"]
	_samples["michu_explosion"] = _samples["jackie_car_explosion"]
	_samples["michu_boss_explosion"] = _samples["jackie_car_explosion"]
	for hit in ["michu_jet_hit", "michu_blast_hit", "michu_stop_hit", "michu_baton_hit"]:
		_samples[hit] = _samples["boss_player_hit"]


func start_run(initial_speed := 48.0, departure := true) -> void:
	set_suspended(false)
	alien_flight.stop()
	_stop_surfer_waves()
	_set_spider_cannon(null)
	_spider_outro_silent = false
	boss_music.stop()
	boss_music.stream = _taxi_boss_loop
	_start_motor(initial_speed)
	rocket.stop()
	_tones.play()
	if departure:
		play_cue(HORN)
	else:
		cue.stop()


func boss_music_position() -> float:
	return boss_music.get_playback_position() if boss_music.has_stream_playback() else -1.0


func orders_position() -> float:
	return cue.get_playback_position() if cue.stream == MICHU_ORDERS and cue.has_stream_playback() else -1.0


func restore_run(run, position: Variant, orders: Variant = null) -> void:
	start_run(run.speed, false)
	for player in run.contact_drivers():
		for hit: Dictionary in player.impacts:
			if hit.type in ["spell_magnet", "spell_super_magnet"] and hit.duration == Run.MAGNET_SECONDS:
				_tones.play_sample(_samples[hit.type], 0.0, 1.0, player.time - hit.start)
	if run.boss != null and position is float and is_finite(position) and position >= 0.0:
		var tracks := {
			"nyc_taxi": _taxi_boss_loop, "alien": _alien_boss_loop, SPIDER_ID: _spider_boss_loop,
			SNOWPLOW_ID: _snowplow_boss_loop, JACKIE_ID: _jackie_boss_loop,
			SURFER_ID: _surfer_boss_loop, Gwen.ID: GWEN_TRACK, Michu.ID: MICHU_TRACK,
		}
		_start_boss_track(tracks[run.boss.id])
		boss_music.seek(position)
	if run.phase == "boss_dialogue" and run.boss is Michu and orders is float:
		# Le mégaphone ne doit pas répéter les ordres déjà terminés.
		cue.stream = MICHU_ORDERS
		if orders >= 0.0 and orders < MICHU_ORDERS.get_length():
			cue.play(orders)
	_spider_spoke = run.phase == "boss_dialogue"
	update_run(run, run.braking, 0.0)
	set_suspended(true)


func start_cinematic(initial_speed: float) -> void:
	set_suspended(false)
	cue.stop()
	_start_motor(initial_speed, true)
	_tones.play()


func cinematic_stop() -> void:
	_tones.play_sample(AIR_BRAKE, -12.0, 1.0)


func stop_cinematic() -> void:
	motor.stop()
	_tones.stop()


func _start_motor(initial_speed: float, fade_in := false) -> void:
	_previous_speed = initial_speed
	_motor_gain = 0.0 if fade_in else 0.25 * 0.65
	_sample_time = -1.0
	_shutdown_pitch = 0.0
	_shutdown_gain = 0.0
	_finish_cue_played = false
	motor.volume_db = linear_to_db(maxf(0.0001, MASTER_GAIN * _motor_gain))
	motor.pitch_scale = 0.76 if fade_in else 1.0
	motor.play()


func play_cue(stream: AudioStream) -> void:
	cue.stream = stream
	cue.play()


func play_score_gain(rank: int, points: int) -> void:
	_play_score(&"large" if points >= 110 else &"normal", rank)


func play_score_finish(rank: int) -> void:
	_play_score(&"finish", rank)


func _play_score(kind: StringName, rank: int) -> void:
	var samples: Array = MOCHI.get_meta(kind)
	var sample: AudioStreamWAV = samples[clampi(rank, 1, samples.size()) - 1]
	# Deux bus peuvent repartir du quai ensemble. Éviter de doubler le même son.
	var frame := Engine.get_physics_frames()
	if _last_score_frame == frame and _last_score_sample == sample:
		return
	_last_score_frame = frame
	_last_score_sample = sample
	# Banque au niveau d’origine. Le lecteur applique déjà MASTER_GAIN avant le bus Effets.
	_tones.play_sample(sample, linear_to_db(SCORE_GAIN / MASTER_GAIN))


func play_pickup(kind: String, scored := false) -> void:
	# Les gains ont déjà leur son au contact, même si l’icône attend dans la file.
	if scored:
		return
	# Remplacer le bip de mise en réserve. Les effets gardent leur timbre
	# et les récompenses AIRSTYLE ont déjà un jingle par rareté.
	if kind in Run.SPELLS:
		effect("pickup_popup")
	else:
		effect(kind)
		if not kind.begins_with("airstyle_"):
			_tones.play_sample(_samples["pickup_popup"], -6.0, 1.0)


func effect(kind: String, boss_id := "", stop_engine_on_crash := true) -> void:
	_handle_boss_music(kind, boss_id)
	if kind == "bus_crash" and stop_engine_on_crash:
		_stop_crashed_bus()
	match kind:
		"spider_boss_explosion":
			play_cue(SPIDER_EXPLOSION)
		"snowplow_ascension", "gwen_crash":
			play_cue(_samples[kind])
		"jump":
			play_cue(RAMP)
		"spring", "spring_jump", "super_spring":
			play_cue(SPRING)
			if kind == "super_spring":
				_tones.play_sample(_samples[kind], -2.0)
		"stop_arrived", "stop_sign":
			play_cue(AIR_BRAKE)
		"stop_departed":
			play_cue(HORN)
		"boss_dialogue_voice":
			_play_dialogue(boss_id)
		"boss_hit":
			_play_boss_hit(boss_id)
		"boss_defeated":
			if boss_id not in [SPIDER_ID, SNOWPLOW_ID]:
				_tones.play_event(kind, _samples)
		_:
			_tones.play_event(kind, _samples)


func _stop_crashed_bus() -> void:
	alien_flight.stop()
	_set_spider_cannon(null)
	motor.stop()
	rocket.stop()
	cue.stop()


func _handle_boss_music(kind: String, boss_id: String) -> void:
	# Le changement de piste peut accompagner un bruitage du même événement.
	match kind:
		"boss_started":
			_voice_syllable = 0
			if boss_id == SURFER_ID:
				_start_boss_track(_surfer_boss_loop)
			elif boss_id == Gwen.ID:
				_start_boss_track(GWEN_TRACK)
		"boss_drift":
			if boss_id not in [SNOWPLOW_ID, Michu.ID]:
				_start_boss_track(_taxi_boss_loop)
		"michu_boss_started":
			_start_boss_track(MICHU_TRACK)
		"alien_boss_started":
			_voice_syllable = 0
			_start_boss_track(_alien_boss_loop)
		"spider_boss_started":
			_voice_syllable = 0
			_spider_spoke = false
			_start_boss_track(_spider_boss_loop)
		"snowplow_intro":
			_start_boss_track(_snowplow_boss_loop)
		"jackie_boss_started":
			_start_boss_track(_jackie_boss_loop)
		"snowplow_ascension", "gwen_crash", "michu_boss_explosion":
			boss_music.stop()


func _play_boss_hit(boss_id: String) -> void:
	if not _tones.playing or not _samples.has("boss_hit"):
		return
	match boss_id:
		"alien", SPIDER_ID, JACKIE_ID, Gwen.ID:
			return
		Michu.ID:
			_tones.play_sample(_samples["michu_boss_hit"], -3.0)
		SNOWPLOW_ID:
			_tones.play_sample(_samples["snowplow_impact"], -3.0)
		SURFER_ID:
			_tones.play_sample(_samples["surfer_ball_land"], -3.0, 0.87)
		_:
			_tones.play_sample(_samples["boss_hit"], -3.0)


func _play_dialogue(boss_id: String) -> void:
	if boss_id == Michu.ID or not _tones.playing or not _samples.has("boss_dialogue_voice"):
		return
	var pitch: float = BOSS_VOICE_PITCHES[_voice_syllable]
	_voice_syllable = (_voice_syllable + 1) % BOSS_VOICE_PITCHES.size()
	_tones.play_sample(_dialogue_sample(boss_id), 0.0, pitch)


func _dialogue_sample(boss_id: String) -> AudioStream:
	# Les événements sans identifiant utilisent la piste de la rencontre en cours.
	if boss_music.stream == _alien_boss_loop:
		return _samples["alien_dialogue_voice"]
	if boss_id == SPIDER_ID or boss_music.stream == _spider_boss_loop:
		return _samples["spider_dialogue_voice"]
	if boss_id == SNOWPLOW_ID or boss_music.stream == _snowplow_boss_loop:
		return _samples["snowplow_dialogue_voice"]
	match boss_id:
		SURFER_ID:
			return _samples["surfer_dialogue_voice"]
		JACKIE_ID:
			return _samples["jackie_dialogue_voice"]
		Gwen.ID:
			return _samples["gwen_dialogue_voice"]
	return _samples["boss_dialogue_voice"]


func set_suspended(suspended: bool) -> void:
	for player in [motor, rocket, cue, _tones, boss_music, alien_flight, spider_cannon, surfer_waves]:
		player.stream_paused = suspended


func finish_run() -> void:
	set_suspended(false)
	motor.stop()
	rocket.stop()
	_tones.stop()
	boss_music.stop()
	alien_flight.stop()
	_stop_surfer_waves()
	_set_spider_cannon(null)
	if not _finish_cue_played:
		play_cue(AIR_BRAKE)
		_finish_cue_played = true


func update_run(run, braking: bool, dt: float) -> void:
	var ride_phase: String = run.alien_ride.get("phase", "")
	_mix_alien_flight(ride_phase == "carry", run.speed, dt)
	_mix_surfer_waves(run, dt)
	_update_orders(run)
	if boss_music.playing:
		_mix_boss_track(run, dt)
	if _mix_spider(run):
		return
	_mix_engine(run, braking, dt, ride_phase)


func _update_orders(run) -> void:
	# Les ordres se jouent une fois, même si le texte apparaît instantanément.
	if run.phase == "boss_dialogue" and run.boss != null and run.boss.id == Michu.ID:
		if cue.stream != MICHU_ORDERS:
			play_cue(MICHU_ORDERS)
	elif cue.stream == MICHU_ORDERS:
		cue.stream = null


func _mix_engine(run, braking: bool, dt: float, ride_phase: String) -> void:
	if run.phase == "crashing":
		motor.stop()
		rocket.stop()
		if not _finish_cue_played and run.crash_progress >= run.CRASH_TOUCHDOWN:
			play_cue(RAMP)
			_finish_cue_played = true
		return
	if run.phase in ["stopping", "boss_outro"]:
		_shutdown(run.stop_progress)
		return
	if run.phase == "driving" and _shutdown_pitch > 0.0:
		_start_motor(run.speed, true)
	if ride_phase in ["lift", "carry", "drop"]:
		rocket.stop()
		_motor_gain = move_toward(_motor_gain, 0.0, 0.8 * dt)
		motor.volume_db = linear_to_db(maxf(0.0001, MASTER_GAIN * _motor_gain))
		_previous_speed = run.speed
		_sample_time = -1.0
		return
	var rocket_active: bool = run.shared_rocket_active()
	if rocket_active and not rocket.playing:
		rocket.play()
	elif not rocket_active and rocket.playing:
		rocket.stop()
	_sample_motor(run, braking, dt)


func _sample_motor(run, braking: bool, dt: float) -> void:
	# La version navigateur échantillonne le régime au plus toutes les 90 ms.
	if _sample_time >= 0.0 and run.time - _sample_time < 0.09:
		return
	var elapsed: float = run.time - _sample_time if _sample_time >= 0.0 else dt
	var speed: float = run.speed
	var accel := (speed - _previous_speed) / maxf(elapsed, 0.000001)
	_previous_speed = speed
	_sample_time = run.time
	var load_factor := 0.0 if braking else clampf(accel / 32, 0, 1)
	var boost: float = run.boost
	var partner = run.teammate()
	if partner != null and partner.phase == "driving" and partner.health > 0.0:
		boost = maxf(boost, partner.boost)
	var turbo := 0.0 if braking else minf(1.0, boost / 0.30)
	var pitch := 0.84 + (float(run.rpm) - 2500) * 0.00018 + (speed - 35) * 0.0025
	pitch += load_factor * 0.10 + turbo * 0.18 - clampf(-accel / 40, 0, 1) * 0.04
	var target_gain := 0.25 * (0.65 + load_factor * 0.15 + turbo * 0.13 - (0.15 if braking else 0.0))
	if run.scenic:
		target_gain *= 0.42
	var blend := 1.0 - exp(-elapsed / 0.10)
	motor.pitch_scale = lerpf(motor.pitch_scale, clampf(pitch, 0.76, 1.70), blend)
	_motor_gain = lerpf(_motor_gain, target_gain, blend)
	motor.volume_db = linear_to_db(MASTER_GAIN * _motor_gain)


func _set_spider_cannon(sample: AudioStream) -> void:
	if spider_cannon.stream == sample:
		return
	spider_cannon.stop()
	spider_cannon.stream = sample
	if sample != null:
		spider_cannon.play()


func _mix_spider(run) -> bool:
	var encountered: bool = run.boss != null and run.boss.id == SPIDER_ID
	var cannon: AudioStream = null
	if encountered and run.phase == "driving":
		if run.boss.attack_warning > 0.0:
			cannon = _spider_charge
		elif run.boss.sweeping:
			cannon = _spider_sweep
	_set_spider_cannon(cannon)
	if encountered and run.phase == "boss_dialogue" and not _spider_spoke:
		_spider_spoke = true
		_tones.play_sample(SPIDER_GROWL, -4.0, 1.0)
	if not encountered or run.phase != "boss_outro":
		if _spider_outro_silent and run.phase == "driving":
			_spider_outro_silent = false
			_tones.play()
		return false
	var elapsed: float = run.boss.exit_progress * run.boss.outro_seconds
	if elapsed < Spider.COLLAPSE_SECONDS:
		_shutdown(elapsed / Spider.COLLAPSE_SECONDS)
	elif not _spider_outro_silent:
		_spider_outro_silent = true
		if _shutdown_pitch == 0.0:
			_shutdown_pitch = motor.pitch_scale
		motor.stop()
		rocket.stop()
		boss_music.stop()
		cue.stop()
		_tones.stop()
	return true


func _mix_alien_flight(flying: bool, speed: float, dt: float) -> void:
	if not flying:
		alien_flight.stop()
		return
	var ratio := clampf(speed / AlienRide.MAX_SPEED_KMH, 0.0, 1.0)
	var pitch := lerpf(0.74, 1.46, ratio)
	var gain := MASTER_GAIN * lerpf(0.23, 0.56, ratio) * smoothstep(0.0, 0.16, ratio)
	if not alien_flight.playing:
		alien_flight.pitch_scale = pitch
		alien_flight.volume_db = -80.0
		alien_flight.play()
	var blend := 1.0 - exp(-dt / 0.065)
	alien_flight.pitch_scale = lerpf(alien_flight.pitch_scale, pitch, blend)
	var blended_gain := lerpf(db_to_linear(alien_flight.volume_db), gain, blend)
	alien_flight.volume_db = linear_to_db(maxf(0.0001, blended_gain))


func _looping_track(track: AudioStreamOggVorbis) -> AudioStreamOggVorbis:
	var loop := track.duplicate() as AudioStreamOggVorbis
	loop.loop = true
	return loop


func _mix_surfer_waves(run, dt: float) -> void:
	var target := 0.0
	if run.boss != null and run.boss.id == SURFER_ID:
		match run.phase:
			"boss_intro", "boss_dialogue", "driving":
				target = SURFER_WAVES_GAIN
			"boss_outro":
				target = SURFER_WAVES_GAIN * (1.0 - run.boss.exit_progress)
	_surfer_waves_gain = move_toward(_surfer_waves_gain, target, SURFER_WAVES_GAIN * dt)
	if _surfer_waves_gain <= 0.0:
		if surfer_waves.playing:
			surfer_waves.stop()
		return
	surfer_waves.volume_db = linear_to_db(MASTER_GAIN * _surfer_waves_gain)
	if not surfer_waves.playing:
		surfer_waves.play()


func _stop_surfer_waves() -> void:
	surfer_waves.stop()
	_surfer_waves_gain = 0.0


func _start_boss_track(track: AudioStream) -> void:
	_boss_music_gain = 0.0
	boss_music.stream = track
	boss_music.volume_db = -80.0
	boss_music.play()


func _mix_boss_track(run, dt: float) -> void:
	var target := 0.0
	if run.boss != null:
		match run.phase:
			"boss_intro":
				target = BOSS_MUSIC_GAIN * 0.82
			"boss_dialogue":
				target = BOSS_MUSIC_GAIN * 0.38
			"driving":
				target = BOSS_MUSIC_GAIN
			"boss_outro":
				target = BOSS_MUSIC_GAIN * 0.37 * (1.0 - run.boss.exit_progress)
	_boss_music_gain = move_toward(_boss_music_gain, target, 0.60 * dt)
	boss_music.volume_db = linear_to_db(maxf(0.0001, MASTER_GAIN * _boss_music_gain))
	if is_zero_approx(_boss_music_gain) and target == 0.0:
		boss_music.stop()


func _shutdown(progress: float) -> void:
	if _shutdown_pitch == 0.0:
		_shutdown_pitch = motor.pitch_scale
		_shutdown_gain = _motor_gain
		rocket.stop()
	var remaining := 1.0 - clampf(progress, 0, 1)
	if remaining > 0.0:
		motor.pitch_scale = lerpf(0.32, _shutdown_pitch, remaining)
		motor.volume_db = linear_to_db(MASTER_GAIN * _shutdown_gain * remaining)
	elif not _finish_cue_played:
		motor.stop()
		play_cue(AIR_BRAKE)
		_finish_cue_played = true
