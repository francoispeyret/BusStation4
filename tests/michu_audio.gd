extends SceneTree

const Audio := preload("res://audio/arcade_audio.gd")
const Run := preload("res://arcade/run.gd")
const Michu := preload("res://arcade/bosses/michu.gd")
const FRAME := 1.0 / 60.0

var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(value: bool, label: String) -> void:
	if not value:
		push_error(label)
		_failed = true


func _test() -> void:
	var sound := Audio.new()
	root.add_child(sound)
	var run := Run.new()
	run.start(45)
	sound.start_run()
	run.event_happened.connect(func(kind: String, _points: int) -> void:
		sound.effect(kind, Michu.ID))
	run.encounters.begin(Michu)
	var track := sound.boss_music.stream as AudioStreamWAV
	_check(sound.boss_music.playing and track == Audio.MICHU_TRACK
		and track.loop_mode == AudioStreamWAV.LOOP_FORWARD and track.format == AudioStreamWAV.FORMAT_8_BITS
		and is_equal_approx(track.get_length(), 60.0), "Le thème 8 bits boucle dès l’arrivée du camion.")
	var siren: AudioStreamWAV = sound._samples["michu_boss_started"]
	_check(siren.format == AudioStreamWAV.FORMAT_8_BITS and siren.get_length() > 1.0
		and sound._samples["michu_grenade_started"] == siren and sound._samples["michu_baton_started"] == siren
		and sound._samples["michu_stops_started"] != siren and sound._samples["michu_jet_started"] != siren,
		"La sirène accompagne l’arrivée, la grenade et le bras articulé.")
	for i in ceili(Michu.ENTRANCE_SECONDS / FRAME) + 1:
		run.step(FRAME, 0.0, false)
		sound.update_run(run, false, FRAME)
	_check(sound.boss_music.stream == track and sound.cue.stream == Audio.MICHU_ORDERS
		and Audio.MICHU_ORDERS.format == AudioStreamWAV.FORMAT_8_BITS and sound.cue.playing,
		"Le dérapage conserve le thème et le mégaphone démarre au dialogue sans attendre les lettres.")
	sound.effect("boss_dialogue_voice", Michu.ID)
	_check(sound._voice_syllable == 0, "Les syllabes génériques ne doublent pas les ordres.")
	sound.set_suspended(true)
	_check(sound.cue.stream_paused and sound.boss_music.stream_paused, "La pause suspend la voix et le thème.")
	var music := sound.boss_music_position()
	var orders := sound.orders_position()
	sound.restore_run(run, music, orders)
	_check(sound.boss_music.stream == track and sound.cue.stream == Audio.MICHU_ORDERS
		and sound.orders_position() >= 0.0, "La reprise retrouve le thème et le mégaphone en cours.")
	sound.restore_run(run, music, -1.0)
	sound.set_suspended(false)
	sound.update_run(run, false, FRAME)
	_check(not sound.cue.playing, "La reprise ne rejoue pas un ordre terminé.")
	run.continue_boss_dialogue()
	sound.update_run(run, false, FRAME)
	_check(not sound.cue.playing and sound.boss_music.playing, "Passer le dialogue coupe les ordres.")
	sound.effect("michu_boss_explosion", Michu.ID)
	_check(not sound.boss_music.playing, "L’explosion finale coupe la musique.")
	sound.finish_run()
	sound.cue.stop()
	sound.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
	if not _failed:
		print("Sergeant Michu · audio OK")
	quit(1 if _failed else 0)
