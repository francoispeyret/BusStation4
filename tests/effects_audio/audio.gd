extends "../support/check_group.gd"

const Run := preload("res://arcade/run.gd")
const Taxi := preload("res://arcade/bosses/taxi.gd")
const Alien := preload("res://arcade/bosses/alien.gd")
const Spider := preload("res://arcade/bosses/spider.gd")
const Snowplow := preload("res://arcade/bosses/snowplow.gd")
const Audio := preload("res://audio/arcade_audio.gd")


func check_samples(sound: Audio) -> void:
	_check(sound.rocket.playing, "Boucle de fusée")
	for kind in ["spell_magnet", "spell_super_magnet"]:
		_check(is_equal_approx(sound._samples[kind].get_length(), 3.0), "Trois secondes de son pour " + kind)
	for kind in ["pothole", "cone", "barrier", "oil", "repair", "boost", "lap", "toll_barrier", "toll_easy", "toll_hard"]:
		var wav: AudioStreamWAV = sound._samples[kind]
		_check(wav.get_length() > 0.17 and not wav.data.is_empty(), "Synthèse de " + kind)
	for kind in ["spell_stored", "pickup_popup"]:
		var sample: AudioStreamWAV = sound._samples[kind]
		var pcm := sample.data
		var peak := 0
		for byte in range(0, pcm.size(), 2):
			peak = maxi(peak, absi(pcm.decode_s16(byte)))
		_check(sample.loop_mode == AudioStreamWAV.LOOP_DISABLED and sample.get_length() < 0.30 and peak >= 7000,
			"Le signal de ramassage %s est bref et ressort du bruit du moteur." % kind)
	_check_stereo()
	_check_mochi(sound)
	sound.play_pickup("jump")
	var stored: AudioStreamWAV = sound._samples["spell_stored"]
	for kind: String in Run.SPELLS:
		_check(sound._samples[kind] == stored, "Le ramassage de %s déclenche le signal de mise en réserve." % kind)
	var radar: AudioStreamWAV = sound._samples["speeding"]
	_check(radar.format == AudioStreamWAV.FORMAT_8_BITS and radar.get_length() > 0.0
		and radar.get_length() < 0.25 and radar.data.count(0) < radar.data.size(),
		"L’excès de vitesse déclenche un bruit d’obturateur 8 bits bref.")
	_check(is_equal_approx(sound._samples.lap.get_length(), 0.445), "Quatre notes décalées de 75 ms au changement de tour")
	_check(sound.cue.stream == Audio.RAMP, "L’apparition de l’icône laisse jouer le son du tremplin.")
	sound.set_suspended(true)
	_check(sound.motor.stream_paused and sound.rocket.stream_paused and sound._tones.stream_paused,
		"Suspension des boucles et des bruitages de ramassage")
	sound.set_suspended(false)


func _check_stereo() -> void:
	var bank: Dictionary = Audio.EFFECTS.get_meta(&"samples")
	for key: String in bank:
		var wav: AudioStreamWAV = bank[key]
		var pcm := wav.data
		var bytes := 1 if wav.format == AudioStreamWAV.FORMAT_8_BITS else 2
		var center := 0.0
		var side := 0.0
		for i in range(0, pcm.size(), 2 * bytes):
			var left := pcm.decode_s8(i) if bytes == 1 else pcm.decode_s16(i)
			var right := pcm.decode_s8(i+1) if bytes == 1 else pcm.decode_s16(i+2)
			center += (left + right) ** 2
			side += (left - right) ** 2
		_check(wav.stereo and side > center * 0.005 and center > side * 2.0,
			"Le son %s possède deux canaux distincts et reste audible en mono." % key)


func _check_mochi(sound: Audio) -> void:
	for kind in [&"normal", &"large", &"finish"]:
		var bank: Array = Audio.MOCHI.get_meta(kind)
		_check(bank.size() == 24, "24 niveaux de crescendo pour " + kind)
		var energy := 0.0
		for sample: AudioStreamWAV in bank:
			_check(sample.stereo and sample.format == AudioStreamWAV.FORMAT_16_BITS
				and sample.loop_mode == AudioStreamWAV.LOOP_DISABLED and is_equal_approx(sample.get_length(), 0.5),
				"Échantillon Mochi stéréo sans boucle pour " + kind)
			if kind != &"finish":
				var attack := _attack(sample)
				_check(attack.x > energy, "Le volume augmente à chaque gain pour " + kind)
				energy = attack.x
	var normal: Array = Audio.MOCHI.get_meta(&"normal")
	var tenth := _attack(normal[9])
	_check(tenth.y > _attack(normal.front()).y and _attack(normal.back()).y > tenth.y * 1.5,
		"La hauteur continue de monter après le dixième gain")
	_check(is_equal_approx(Audio.SCORE_GAIN, 0.15), "Le volume des notifications passe de 30 % à 15 %")
	sound.play_score_gain(1, 10)
	_check(sound._last_score_sample == normal.front(), "Premier son de série")
	sound.play_score_gain(11, 10)
	_check(sound._last_score_sample == normal[10], "Le onzième gain a son propre son")
	sound.play_score_gain(100, 110)
	_check(sound._last_score_sample == Audio.MOCHI.get_meta(&"large").back(), "Gros gain au plafond de la série")
	sound.play_score_finish(100)
	_check(sound._last_score_sample == Audio.MOCHI.get_meta(&"finish").back(), "La conclusion suit le rang atteint")
	var first := _attack(sound._last_score_sample)
	var second := _attack(sound._last_score_sample, 0.090)
	var third := _attack(sound._last_score_sample, 0.190)
	_check(second.x > first.x * 0.5 and third.x > first.x * 0.5 and first.y < second.y and second.y < third.y,
		"Trois notes ascendantes et audibles concluent la série")


func _attack(sample: AudioStreamWAV, at := 0.0) -> Vector2:
	# Énergie stéréo et passages par zéro du canal gauche pendant un coup de maillet.
	var pcm := sample.data
	var result := Vector2.ZERO
	var previous := 0
	var offset := roundi(at * sample.mix_rate)
	for i in range(roundi(sample.mix_rate * 0.06)):
		var byte := (offset + i) * 4
		var value := pcm.decode_s16(byte)
		var right := pcm.decode_s16(byte + 2)
		result.x += value * value + right * right
		if previous <= 0 and value > 0:
			result.y += 1
		previous = value
	return result


func check_shutdown(sound: Audio) -> void:
	sound._shutdown(0)
	var initial_pitch := sound.motor.pitch_scale
	sound._shutdown(0.5)
	_check(sound.motor.pitch_scale < initial_pitch, "Chute de régime à l'arrêt")
	sound._shutdown(1)
	_check(not sound.motor.playing and sound.cue.stream == Audio.AIR_BRAKE, "Frein pneumatique à l'immobilisation")


func check_encounters(sound: Audio) -> void:
	_test_boss_audio(sound)
	_test_alien_audio(sound)
	_test_alien_flight_audio(sound)
	_test_spider_audio(sound)
	_test_snowplow_audio(sound)
	_test_survivor_engine()


func _test_boss_audio(sound: Audio) -> void:
	var run := Run.new()
	var frame := 1.0 / 60.0
	run.start(41)
	sound.start_run()
	run.event_happened.connect(sound.effect.unbind(1))
	run.road_z = Run.Road.z_for_lap(Run.TAXI_BOSS_LAP) - 0.1
	run.step(frame, 0.0, false)
	var track := sound.boss_music.stream as AudioStreamOggVorbis
	_check(not sound.boss_music.playing and track != null and track.loop and track.get_length() > 79.0,
		"L'approche du taxi ne déclenche pas encore la nouvelle musique.")
	for i in floori((Taxi.ENTRANCE_DRIFT_AT - 0.25) / frame):
		run.step(frame, 0.0, false)
	_check(not sound.boss_music.playing, "La musique attend la manœuvre du taxi.")
	for i in ceili(0.4 / frame):
		run.step(frame, 0.0, false)
	_check(sound.boss_music.playing, "Le drift lance la nouvelle musique rétro en boucle.")
	var squeal: AudioStreamWAV = sound._samples["boss_drift"]
	_check(squeal != null and not squeal.data.is_empty() and is_equal_approx(squeal.get_length(), 0.82)
		and squeal.loop_mode == AudioStreamWAV.LOOP_DISABLED, "Un crissement de pneus joue au début du drift.")
	var voice: AudioStreamWAV = sound._samples["boss_dialogue_voice"]
	_check(not voice.data.is_empty() and voice.get_length() < 0.12, "Le dialogue utilise un son bref de voix 8-bit.")
	sound.effect("boss_dialogue_voice")
	_check(sound._voice_syllable == 1, "La hauteur de la voix varie à chaque groupe de lettres.")
	for kind in ["boss_laugh", "boss_scream", "boss_crash", "boss_explosion"]:
		var wav: AudioStreamWAV = sound._samples[kind]
		_check(not wav.data.is_empty() and wav.get_length() > 0.5, "Son de cinématique chargé pour " + kind)
	_check(sound._samples["boss_hit"] == Audio.BOSS_EXPLOSION, "Un vélo qui touche le taxi déclenche une explosion.")
	_check(sound._samples["boss_barrage"] == sound._samples["boss_attack"], "Une salve partage le signal sonore des tirs.")
	sound.update_run(run, false, 1.0 / 60.0)
	sound.set_suspended(true)
	_check(sound.boss_music.stream_paused, "La pause suspend la musique de combat.")
	sound.set_suspended(false)
	run.end_run()
	sound.update_run(run, false, 1.0)
	_check(not sound.boss_music.playing, "La musique de combat s'arrête en quittant la rencontre.")

	run.start(41)
	sound.start_run()
	run.road_z = Run.Road.z_for_lap(Run.TAXI_BOSS_LAP) - 0.1
	run.step(frame, 0.0, false)
	for i in ceili(Taxi.ENTRANCE_SECONDS / frame) + 2:
		run.step(frame, 0.0, false)
	run.continue_boss_dialogue()
	var duration: float = run.boss.outro_seconds
	run.boss.health = 1
	run.boss._take_hit(run, 0.0)
	run.encounters.begin_outro()
	for i in ceili(duration / frame) + 2:
		run.step(frame, 0.0, false)
		sound.update_run(run, false, frame)
	_check(run.phase == "driving" and sound.motor.playing and not sound.boss_music.playing
		and sound._shutdown_pitch == 0.0 and not sound._finish_cue_played,
		"Le moteur reprend seul après le crash du taxi.")


func _test_alien_audio(sound: Audio) -> void:
	var run := Run.new()
	run.start(41)
	sound.start_run()
	run.event_happened.connect(sound.effect.unbind(1))
	run.encounters.begin(Alien)
	var track := sound.boss_music.stream as AudioStreamOggVorbis
	_check(sound.boss_music.playing and track != null and track.loop and track.bpm > 0.0
		and is_equal_approx(track.get_length(), 60.0 * track.beat_count / track.bpm),
		"La descente de la soucoupe lance sa propre musique en boucle.")
	sound.update_run(run, false, 0.5)
	var intro_gain := sound._boss_music_gain
	for i in ceili(Alien.ENTRANCE_SECONDS * 60) + 1:
		run.step(1.0 / 60, 0.0, false)
	sound.update_run(run, false, 0.5)
	_check(run.phase == "boss_dialogue" and sound._boss_music_gain < intro_gain,
		"La musique baisse pendant le monologue de l'Alien.")
	sound.set_suspended(true)
	_check(sound.boss_music.stream_paused, "La pause suspend la musique de l'Alien.")
	sound.set_suspended(false)
	run.continue_boss_dialogue()
	sound.update_run(run, false, 0.5)
	_check(sound.boss_music.stream == track and sound._boss_music_gain > intro_gain,
		"La piste de l'Alien continue en combat.")
	run.end_run()
	sound.update_run(run, false, 1.0)
	_check(not sound.boss_music.playing, "La fin de course arrête la piste de l'Alien.")


func _test_alien_flight_audio(sound: Audio) -> void:
	const FRAME := 1.0 / 60.0
	var run := Run.new()
	run.start(41)
	sound.start_run()
	var player := sound.alien_flight
	var stream := player.stream as AudioStreamWAV
	var pcm := stream.data
	_check(stream.stereo and stream.loop_mode == AudioStreamWAV.LOOP_FORWARD
		and stream.loop_end == stream.mix_rate * 2, "La boucle de l’OVNI dure deux secondes en stéréo.")
	for channel in [0, 2]:
		var first := pcm.decode_s16(channel)
		var next := pcm.decode_s16(4 + channel)
		var last := pcm.decode_s16(pcm.size() - 4 + channel)
		_check(absi((first - last) - (next - first)) <= 8,
			"La propulsion OVNI boucle sans saut de phase sur le canal %d." % (channel >> 1))
	run.transport.begin_ride()
	var quiet_approach := true
	var heard_flight := false
	var launch_pitch := 0.0
	var peak_pitch := 0.0
	var peak_volume := -80.0
	var landing_pitch := 0.0
	for tick in 1800:
		run.step(FRAME, 0.0, false)
		sound.update_run(run, false, FRAME)
		var phase: String = run.alien_ride.get("phase", "")
		if phase != "carry":
			if heard_flight:
				break
			quiet_approach = quiet_approach and not player.playing
			continue
		if not heard_flight:
			heard_flight = player.playing
			launch_pitch = player.pitch_scale
			sound.set_suspended(true)
			_check(player.stream_paused, "La pause suspend aussi la propulsion OVNI.")
			sound.set_suspended(false)
			_check(not player.stream_paused and player.playing, "La reprise conserve la boucle en cours.")
		peak_pitch = maxf(peak_pitch, player.pitch_scale)
		peak_volume = maxf(peak_volume, player.volume_db)
		landing_pitch = player.pitch_scale
	_check(quiet_approach and heard_flight and peak_volume > -17.0,
		"La propulsion OVNI est réservée au transport et reste audible à pleine vitesse.")
	_check(peak_pitch > launch_pitch + 0.30 and peak_pitch > landing_pitch + 0.30,
		"La hauteur de la propulsion suit l'accélération et le freinage de la soucoupe.")
	_check(run.alien_ride.get("phase") == "drop" and not player.playing,
		"Le rayon de dépose commence après l'arrêt de la propulsion.")

	run.start(41)
	sound.start_run()
	run.transport.begin_ride()
	for tick in 240:
		run.step(FRAME, 0.0, false)
		if run.alien_ride.get("phase") == "carry":
			break
	sound.update_run(run, false, FRAME)
	_check(player.playing, "Un deuxième vol active de nouveau la propulsion.")
	run.end_run()
	sound.update_run(run, false, FRAME)
	_check(not player.playing, "L'arrêt de la course interrompt immédiatement la propulsion OVNI.")


func _test_spider_audio(sound: Audio) -> void:
	const FRAME := 1.0 / 60.0
	var run := Run.new()
	run.start(41)
	sound.start_run()
	run.event_happened.connect(func(kind: String, _points: int) -> void:
		sound.effect(kind, Audio.SPIDER_ID))
	run.encounters.begin(Spider)
	var boss := run.boss as Spider
	var track := sound.boss_music.stream as AudioStreamOggVorbis
	_check(sound.boss_music.playing and track.loop and track.bpm == 185.0
		and is_equal_approx(track.get_length(), 60.0 * track.beat_count / track.bpm),
		"La musique à 185 BPM accompagne l’apparition de l’Araignée et peut boucler sur une mesure.")
	for i in ceili(boss.entrance_seconds / FRAME) + 1:
		run.step(FRAME, 0.0, false)
	sound.update_run(run, false, FRAME)
	_check(run.phase == "boss_dialogue" and sound._spider_spoke
		and Audio.SPIDER_GROWL.format == AudioStreamWAV.FORMAT_8_BITS,
		"Le grognement 8-bit accompagne le dialogue même sans animation du texte.")
	run.continue_boss_dialogue()
	boss.sweeping = true
	sound.update_run(run, false, FRAME)
	_check(sound.spider_cannon.playing and sound.spider_cannon.stream == sound._spider_sweep
		and sound._spider_sweep.loop_mode == AudioStreamWAV.LOOP_FORWARD,
		"Le laser reste audible pendant tout le balayage.")
	sound.set_suspended(true)
	_check(sound.spider_cannon.stream_paused and sound.boss_music.stream_paused,
		"La pause suspend le rayon et la musique.")
	sound.set_suspended(false)
	boss.sweeping = false
	sound.update_run(run, false, FRAME)
	_check(not sound.spider_cannon.playing, "Le laser se tait entre les attaques.")
	boss.attack_warning = Spider.CHARGE_SECONDS
	sound.update_run(run, false, FRAME)
	_check(sound.spider_cannon.playing and sound.spider_cannon.stream == sound._spider_charge
		and is_equal_approx(sound._spider_charge.get_length(), Spider.CHARGE_SECONDS),
		"La montée en puissance du canon dure autant que l’avertissement.")

	boss.active = false
	run.encounters.begin_outro()
	for i in ceili((Spider.COLLAPSE_SECONDS + 0.1) / FRAME):
		run.step(FRAME, 0.0, false)
		sound.update_run(run, false, FRAME)
	_check(not sound.motor.playing and not sound.rocket.playing and not sound.cue.playing
		and not sound.boss_music.playing and not sound.spider_cannon.playing and not sound._tones.playing,
		"Le moteur, la musique et les effets se taisent après l’effondrement.")
	while run.phase == "boss_outro" and boss.exit_progress * boss.outro_seconds < Spider.EXPLODE_AT + 0.1:
		run.step(FRAME, 0.0, false)
		sound.update_run(run, false, FRAME)
	_check(sound.cue.stream == Audio.SPIDER_EXPLOSION and sound.cue.playing,
		"L’explosion finale rompt le silence.")
	for i in ceili(boss.outro_seconds / FRAME):
		if run.phase != "boss_outro":
			break
		run.step(FRAME, 0.0, false)
		sound.update_run(run, false, FRAME)
	_check(run.phase == "driving" and sound.motor.playing and sound._tones.playing
		and not sound.boss_music.playing, "Le moteur et les effets reprennent sur la route.")


func _test_snowplow_audio(sound: Audio) -> void:
	const FRAME := 1.0 / 60.0
	var run := Run.new()
	run.start(41)
	sound.start_run()
	var on_event := func(kind: String, _points: int) -> void:
		sound.effect(kind, run.boss.id if run.boss != null else "")
	run.event_happened.connect(on_event)
	run.encounters.begin(Snowplow)
	var battle := sound.boss_music.stream as AudioStreamOggVorbis
	_check(sound.boss_music.playing and battle == sound._snowplow_boss_loop and battle.loop and battle.bpm == 156.0
		and is_equal_approx(battle.get_length(), 60.0 * battle.beat_count / battle.bpm),
		"L'arrivée du chasse-neige lance sa musique de combat en boucle.")
	sound.update_run(run, false, 0.5)
	var entrance_gain := sound._boss_music_gain
	for i in ceili(Taxi.ENTRANCE_SECONDS / FRAME) + 1:
		run.step(FRAME, 0.0, false)
	sound.update_run(run, false, 0.5)
	_check(run.phase == "boss_dialogue" and sound.boss_music.stream == battle and sound._boss_music_gain < entrance_gain,
		"Le drift garde la piste du chasse-neige, qui baisse pendant le dialogue.")
	run.continue_boss_dialogue()
	sound.update_run(run, false, 0.5)
	_check(sound.boss_music.stream == battle and sound._boss_music_gain > entrance_gain,
		"La musique du chasse-neige reprend pendant le combat.")
	run.boss.health = 1
	run.boss._take_hit(run, 0.0)
	run.encounters.begin_outro()
	for i in ceili(Snowplow.ASCENT_AT / FRAME) + 1:
		run.step(FRAME, 0.0, false)
		sound.update_run(run, false, FRAME)
	var ascent := sound._samples["snowplow_ascension"] as AudioStreamWAV
	_check(not sound.boss_music.playing and sound.cue.playing and sound.cue.stream == ascent
		and sound.cue.bus == &"SoundEffects" and ascent.loop_mode == AudioStreamWAV.LOOP_DISABLED
		and ascent.get_length() <= Snowplow.OUTRO_SECONDS - Snowplow.ASCENT_AT,
		"L'ascension coupe la musique et joue le son d'envol une fois dans les effets sonores.")
	sound.set_suspended(true)
	_check(sound.cue.stream_paused, "La pause suspend le son d'envol.")
	sound.start_run()
	_check(sound.cue.stream == Audio.HORN and not sound.boss_music.playing
		and sound.boss_music.stream == sound._taxi_boss_loop,
		"Une nouvelle course remplace le son d'envol par le klaxon et réinitialise la piste.")
	run.event_happened.disconnect(on_event)


func check_coop_collision_audio(sound: Audio) -> void:
	var peaks: Array[int] = []
	for kind: String in ["coop_bus_contact", "coop_bus_impact"]:
		var sample: AudioStreamWAV = sound._samples[kind]
		var pcm := sample.data
		var peak := 0
		for byte in range(0, pcm.size(), 2):
			peak = maxi(peak, absi(pcm.decode_s16(byte)))
		peaks.append(peak)
		_check(sample.loop_mode == AudioStreamWAV.LOOP_DISABLED and sample.get_length() < 0.25
			and pcm.decode_s16(0) == 0 and pcm.decode_s16(pcm.size() - 2) == 0,
			"Le choc coop %s est bref et sans coupure sèche dans l'échantillon." % kind)
	_check(peaks[0] > 0 and peaks[1] > peaks[0] * 1.5, "L’impact appuyé se distingue du contact léger.")
	var motor_playback := sound.motor.get_stream_playback()
	var cue_stream := sound.cue.stream
	sound.effect("coop_bus_contact")
	sound.effect("coop_bus_impact")
	_check(sound.motor.playing and sound.motor.get_stream_playback() == motor_playback
		and sound._tones.playing and sound.cue.stream == cue_stream,
		"Les chocs coop passent dans les effets sans couper le moteur ou le klaxon.")


func _test_survivor_engine() -> void:
	const Session := preload("res://arcade/coop_session.gd")
	const STEP := 1.0 / 60.0
	var game := preload("res://arcade.tscn").instantiate()
	var path := OS.get_temp_dir().path_join("bs4-coop-audio-%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(path)
	game.storage_dir = path
	_tree.root.add_child(game)
	game.set_physics_process(false)
	var sound: Audio = game.get_node("Audio")
	for contact: String in ["bus", "car"]:
		for victim_index in 2:
			game._open_coop()
			game.coop.select_mode(Session.KEYBOARD)
			var session: Session = game.coop.session
			session.cinematic = false
			session.confirm_coach(0)
			session.confirm_coach(1)
			session.set_ready(0, true)
			session.set_ready(1, true)
			var victim := session.race.players[victim_index]
			var survivor := session.race.players[1 - victim_index]
			var playback := sound.motor.get_stream_playback()
			victim.bonuses.advance(Run.CINEMATIC_PROTECTION_METRES)
			victim.health = 1.0 if contact == "bus" else 0.5
			victim.damage.hit_traffic(contact, 1.0)
			_check(victim.health == 0.0 and sound.motor.playing, "Le moteur reste audible à la disparition de J%d." % (victim_index + 1))
			game._render_coop_race(STEP)
			game._physics_process(STEP)
			_check(session.race.camera_run() == survivor and sound.motor.playing
				and sound.motor.get_stream_playback() == playback and sound._shutdown_pitch == 0.0,
				"Le moteur du survivant continue après la perte de J%d sur %s." % [victim_index + 1, contact])
			game._home()
	game._on_primary()
	game.run.bonuses.advance(Run.CINEMATIC_PROTECTION_METRES)
	game.run.health = 1.0
	game.run.damage.hit_traffic("bus", 1.0)
	_check(not sound.motor.playing, "Le choc fatal en solo coupe toujours le moteur.")
	sound.finish_run()
	game.queue_free()
	DirAccess.remove_absolute(path)
