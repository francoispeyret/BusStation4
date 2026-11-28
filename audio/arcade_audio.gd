extends Node

const MOTOR = preload("res://audio/bus-engine.wav")
const ROCKET = preload("res://audio/rocket-engine.wav")
const HORN = preload("res://audio/departure-horn.wav")
const RAMP = preload("res://audio/ramp-boing.wav")
const SPRING = preload("res://audio/spring-boing.wav")
const AIR_BRAKE = preload("res://audio/air-brake.wav")
const SHIELD_BREAK = preload("res://audio/shield-break.wav")
const Chimes = preload("res://audio/arcade_chimes.gd")
const MASTER_GAIN := 0.45

var motor := AudioStreamPlayer.new()
var rocket := AudioStreamPlayer.new()
var cue := AudioStreamPlayer.new()
var _tones := AudioStreamPlayer.new()
var _samples: Dictionary
var _previous_speed := 48.0
var _motor_gain := 0.0
var _sample_time := -1.0
var _shutdown_pitch := 0.0
var _shutdown_gain := 0.0
var _finish_cue_played := false

func _ready() -> void:
	for player in [motor, rocket, cue, _tones]:
		add_child(player)
		player.volume_db = linear_to_db(MASTER_GAIN)
	motor.stream = MOTOR
	rocket.stream = ROCKET
	var voices := AudioStreamPolyphonic.new()
	voices.polyphony = 12
	_tones.stream = voices
	_samples = Chimes.build()
	_samples["shield_used"] = SHIELD_BREAK
	_samples["bumper_used"] = SHIELD_BREAK

func start_run(initial_speed := 48.0) -> void:
	set_suspended(false)
	_previous_speed = initial_speed
	_motor_gain = 0.25 * 0.65
	_sample_time = -1.0
	_shutdown_pitch = 0.0
	_finish_cue_played = false
	motor.volume_db = linear_to_db(MASTER_GAIN * _motor_gain)
	motor.pitch_scale = 1.0
	motor.play()
	rocket.stop()
	_tones.play()
	play_cue(HORN)

func play_cue(stream: AudioStream) -> void:
	cue.stream = stream
	cue.play()

func effect(kind: String) -> void:
	if kind == "bus_crash":
		motor.stop()
		rocket.stop()
		cue.stop()
	if kind == "jump":
		play_cue(RAMP)
	elif kind in ["spring", "spring_jump"]:
		play_cue(SPRING)
	elif kind == "stop_arrived":
		play_cue(AIR_BRAKE)
	elif kind == "stop_departed":
		play_cue(HORN)
	elif _samples.has(kind) and _tones.playing:
		var playback := _tones.get_stream_playback() as AudioStreamPlaybackPolyphonic
		playback.play_stream(_samples[kind])

func set_suspended(suspended: bool) -> void:
	for player in [motor, rocket, cue, _tones]:
		player.stream_paused = suspended

func finish_run() -> void:
	set_suspended(false)
	motor.stop()
	rocket.stop()
	_tones.stop()
	if not _finish_cue_played:
		play_cue(AIR_BRAKE)
		_finish_cue_played = true

func update_run(run, braking: bool, dt: float) -> void:
	if run.phase == "crashing":
		if not _finish_cue_played and run.crash_progress >= run.CRASH_TOUCHDOWN:
			play_cue(RAMP)
			_finish_cue_played = true
		return
	if run.phase == "stopping":
		_shutdown(run.stop_progress)
		return
	if run.rocket_remaining > 0 and not rocket.playing:
		rocket.play()
	elif run.rocket_remaining <= 0 and rocket.playing:
		rocket.stop()
	# La version navigateur échantillonne le régime au plus toutes les 90 ms.
	if _sample_time >= 0.0 and run.time - _sample_time < 0.09:
		return
	var elapsed: float = run.time - _sample_time if _sample_time >= 0.0 else dt
	var speed: float = run.speed
	var accel := (speed - _previous_speed) / maxf(elapsed, 0.000001)
	_previous_speed = speed
	_sample_time = run.time
	var load_factor := 0.0 if braking else clampf(accel / 32, 0, 1)
	var turbo := 0.0 if braking else minf(1, run.boost / 0.30)
	var pitch := 0.84 + (float(run.rpm) - 2500) * 0.00018 + (speed - 35) * 0.0025
	pitch += load_factor * 0.10 + turbo * 0.18 - clampf(-accel / 40, 0, 1) * 0.04
	var target_gain := 0.25 * (0.65 + load_factor * 0.15 + turbo * 0.13 - (0.15 if braking else 0.0))
	var blend := 1.0 - exp(-elapsed / 0.10)
	motor.pitch_scale = lerpf(motor.pitch_scale, clampf(pitch, 0.76, 1.70), blend)
	_motor_gain = lerpf(_motor_gain, target_gain, blend)
	motor.volume_db = linear_to_db(MASTER_GAIN * _motor_gain)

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
