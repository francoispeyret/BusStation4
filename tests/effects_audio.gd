extends SceneTree

const Daylight := preload("effects_audio/daylight.gd")
const Weather := preload("effects_audio/weather.gd")
const Vehicles := preload("effects_audio/vehicles.gd")
const Spells := preload("effects_audio/spells.gd")
const Propulsion := preload("effects_audio/propulsion.gd")
const AudioChecks := preload("effects_audio/audio.gd")

const Run := preload("res://arcade/run.gd")
const Effects := preload("res://view/arcade_effects.gd")
const Props := preload("res://view/road_props.gd")
const Stage := preload("res://view/coach_stage.gd")
const Audio := preload("res://audio/arcade_audio.gd")

var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(value: bool, label: String) -> void:
	if not value:
		push_error(label)
		_failed = true


func _test() -> void:
	var propulsion := Propulsion.new(self, _check)
	var vehicles := Vehicles.new(self, _check)
	var spells := Spells.new(self, _check)
	_test_cone_speed()
	vehicles.check_vehicles()
	spells.check_spells()
	vehicles.check_shoulder_vibration()
	_test_shoulder_spray()
	spells.check_pickups()
	propulsion.check_trails()

	var run := Run.new()
	run.start(27)
	var stage := Stage.new()
	root.add_child(stage)

	Daylight.new(self, _check).check_daylight(stage, run)
	Weather.new(self, _check).check_weather(stage, run)
	propulsion.check_exhaust(stage)
	stage.free()

	await _test_impacts_and_audio(run, propulsion)
	if not _failed:
		print("Cycle jour/nuit, orages, phares, impacts, projections, propulsion et audio vérifiés.")
	quit(1 if _failed else 0)


func _test_cone_speed() -> void:
	var run := Run.new()
	var clear_road := Run.new()
	run.start(27)
	clear_road.start(27)
	run.objects.append({"id": -1, "type": "cone", "lane": 0.0, "z": 1.0, "passed": false})
	run.step(0.2, 0, false)
	clear_road.step(0.2, 0, false)
	_check(run.impacts.size() == 1 and run.impacts[0].type == "cone", "Le cône touché se renverse")
	_check(run.speed == clear_road.speed and run.distance == clear_road.distance, "Le cône laisse le bus poursuivre à la même vitesse")


func _test_shoulder_spray() -> void:
	var run := Run.new(false, false)
	run.start_level_test(998, 27)
	run.time = 86400.0
	run.speed = 100.0
	for wheel in run.rear_wheels:
		wheel.contact = 1.0
	var color := func(_offset: float, _z: float) -> Color: return Color.SADDLE_BROWN
	var spray := Effects.ShoulderSpray.new()
	root.add_child(spray)
	spray.render_run(run, color)
	run.time += 0.05
	spray.render_run(run, color)
	var count := spray.multimesh.visible_instance_count
	var clock := float(spray._paint.get_shader_parameter("flight_clock"))
	_check(count >= 2 and clock < 10.0 and absf(spray.position.z) < 1.0,
		"Au tour 999, les deux roues projettent dans un repère local")
	var random_state := spray._random.state
	spray.render_run(run, color)
	_check(spray.multimesh.visible_instance_count == count and spray._random.state == random_state
		and is_equal_approx(spray._paint.get_shader_parameter("flight_clock"), clock),
		"Les projections et leur tirage restent figés en pause")
	run.jump_height = 1.0
	run.time += 0.1
	run.road_z += 5.0
	spray.render_run(run, color)
	_check(spray.multimesh.visible_instance_count == count and spray._random.state == random_state
		and is_equal_approx(spray.position.z, 5.0)
		and is_equal_approx(spray._paint.get_shader_parameter("flight_clock"), clock + 0.1),
		"En saut, les éclats déjà lancés suivent la route sans nouvelle émission")
	run.time += 1.3
	spray.render_run(run, color)
	_check(spray.multimesh.visible_instance_count == 0, "Les derniers éclats ont rejoint le sol")
	run.jump_height = 0.0
	run.time += 0.05
	spray.render_run(run, color)
	_check(spray.multimesh.visible_instance_count > 0, "Le contact des roues reprend")
	run.start(27)
	spray.render_run(run, color)
	_check(spray.multimesh.visible_instance_count == 0 and spray._chips.is_empty(),
		"Une nouvelle course efface les projections")
	spray.free()


func _test_impacts_and_audio(run: Run, propulsion: Propulsion) -> void:
	var audio := AudioChecks.new(self, _check)
	run.start(27)
	var coach := Node3D.new()
	var fx := Effects.new()
	var sound := Audio.new()
	for node in [coach, fx, sound]:
		root.add_child(node)
	for kind: String in Effects.IMPACT_COUNTS:
		_check(fx._parts[kind].size() == Effects.IMPACT_COUNTS[kind] and not fx._parts[kind][0].visible,
			"Réserve prête et masquée avant le premier contact de type " + kind)
	_check(sound.boss_music.bus == &"BossMusic", "Les pistes de boss utilisent le bus musique")
	for player in [sound.motor, sound.rocket, sound.cue, sound._tones, sound.alien_flight, sound.spider_cannon]:
		_check(player.bus == &"SoundEffects", "Les bruitages et les boucles d’ambiance utilisent le bus des effets")
	var color := func(_offset: float, _z: float) -> Color: return Color.SADDLE_BROWN
	await propulsion.check_boost_sparks(fx, coach, color)
	propulsion.check_engine_smoke(fx, coach, color)
	fx.render_run(run, coach, Propulsion.MODEL, color)
	sound.start_run()
	audio.check_coop_collision_audio(sound)
	var pickup := Props.new().make_prop("repair")
	_check(pickup.mesh.surface_get_material(0).shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL, "La trousse conserve son éclairage par pixel")
	Props.new().animate_pickup(pickup, "repair", 1, 10)
	_check(is_equal_approx(pickup.position.y, 0.12 * sin(3.6)), "Oscillation de la trousse")
	pickup.free()

	for kind in ["cone", "barrier", "oil", "repair", "boost", "rocket", "ramp"]:
		run.objects.clear()
		run.objects.append({"id": -1, "type": kind, "z": 0.0, "lane": run.lane_x, "passed": false})
		run.step(1.0 / 60, 0, false)
		sound.effect("jump" if kind == "ramp" else kind)
		if kind == "rocket":
			_check(run.release_spell(), "La commande déclenche la propulsion")
		fx.render_run(run, coach, Propulsion.MODEL, color)
		sound.update_run(run, false, 1.0 / 60)
	for i in 12:
		run.step(1.0 / 60, 0, false)
		fx.render_run(run, coach, Propulsion.MODEL, color)
	for kind in ["cone", "barrier", "waterRipple", "waterDrop", "repairSpark", "boostHalo"]:
		_check(fx._drawn.get(kind, 0) >= 1, "Animation active pour %s" % kind)
	_check(fx._drawn.get("repairHalo", 0) == 2, "Double anneau de réparation")
	_check(fx._motor.visible and fx._plume.visible and fx._glow.visible and fx._sparks.visible, "Tuyère, flamme, lumière et étincelles du turbo")
	var glow_paint: ShaderMaterial = fx._glow.get_active_material(0)
	_check(glow_paint.shader == preload("res://view/rocket_glow.gdshader") and glow_paint.get_shader_parameter("rocket_power") > 0.0,
		"La fusée projette une lueur sur les surfaces visibles")
	_check(is_equal_approx(fx._motor.position.y, Propulsion.MODEL.height + 0.20), "Moteur fixé sur le toit")
	audio.check_samples(sound)

	run.start(41)
	fx.render_run(run, coach, Propulsion.MODEL, color)
	_check(fx._drawn.is_empty() and not fx._glow.visible and not fx._sparks.visible, "Réinitialisation des impacts et de la propulsion")
	for i in 240:
		run.step(1.0 / 60, -1.0, false)
		fx.render_run(run, coach, Propulsion.MODEL, color)
	_check(fx._spray.multimesh.visible_instance_count > 0, "Projection aux pneus sur l’accotement")

	audio.check_shutdown(sound)
	audio.check_encounters(sound)
	sound.finish_run()
	for node in [coach, fx, sound]:
		node.queue_free()
	await preload("support/audio_cleanup.gd").drain(self)
