extends SceneTree

const Run = preload("res://arcade/run.gd")
const Effects = preload("res://view/arcade_effects.gd")
const Props = preload("res://view/road_props.gd")
const RoadView = preload("res://view/road_view.gd")
const Audio = preload("res://audio/arcade_audio.gd")
const MODEL := {"width": 2.37, "length": 5.23, "height": 3.37, "taillamp": [0.93, 0.87, -2.665]}

var _failed := false

func _initialize() -> void:
	_test.call_deferred()

func _check(value: bool, label: String) -> void:
	if not value:
		push_error(label)
		_failed = true

func _test_contact_shadow() -> void:
	var run := Run.new()
	run.start(27)
	run.objects.clear()
	for kind: String in ["ramp", "oil", "pothole"]:
		run.objects.append({"id": run.objects.size(), "type": kind, "z": 12.0, "lane": 0.0, "passed": false})
	var road := RoadView.new()
	root.add_child(road)
	road.render_run(run, true)
	var paint := road._road_paint
	var garage: Vector4 = paint.get_shader_parameter("coach_shape")
	_check(garage.w == 1.0 and garage.z < 0.1, "Ombre de contact présente au garage")
	var section: MeshInstance3D = road._chunks[0]
	_check(section.get_active_material(0) == paint, "L’asphalte et les marquages reçoivent l’ombre du bus")
	_check(road._visible_props.size() == run.objects.size(), "Les trois accessoires de chaussée sont en place")
	for prop: MeshInstance3D in road._visible_props.values():
		for index in prop.mesh.get_surface_count():
			_check(prop.get_active_material(index) in road._shadow_receivers, "Ombre reçue par " + str(prop.get_meta("kind")))

	road.set_coach("lagon")
	road.render_run(run, true)
	var fade: Vector4 = paint.get_shader_parameter("coach_shape")
	_check(fade.w > 0 and fade.w < garage.w and is_equal_approx(fade.w, road._stage.opacity), "Fondu simultané du bus et de son ombre")
	run.lane_x = 0.85
	run.heading = 0.4
	road.render_run(run)
	var ground: Vector4 = paint.get_shader_parameter("coach_shape")
	var pose: Vector4 = paint.get_shader_parameter("coach_pose")
	var axles: Vector4 = paint.get_shader_parameter("coach_axles")
	_check(ground.w == 1.0 and ground.z < 0.1 and ground.y < garage.y, "Le Combi au sol a une empreinte plus courte que L’Alpin")
	var coach := road._stage.coach
	var rear := Vector2(coach.basis.z.x, coach.basis.z.z).normalized()
	_check(pose.is_equal_approx(Vector4(coach.position.x, coach.position.z, rear.x, rear.y)), "L’ombre suit le déport et le braquage du bus")
	_check(axles.x > 0.0 and axles.y * axles.z < 0.0, "Les roues avant et arrière ont des contacts distincts")

	run.jump_height = 3.0
	road.render_run(run)
	for receiver: ShaderMaterial in road._shadow_receivers:
		var airborne: Vector4 = receiver.get_shader_parameter("coach_shape")
		_check(is_equal_approx(airborne.z - ground.z, run.jump_height) and airborne.w == 1.0, "La réception reste visible et tient compte de la hauteur du saut")
		_check(receiver.get_shader_parameter("coach_axles") == axles, "Les accessoires et la chaussée partagent les empreintes de roue")
	run.jump_height = 0.0
	road.render_run(run)
	_check(ground.is_equal_approx(paint.get_shader_parameter("coach_shape")), "L’ombre de contact revient à l’atterrissage")
	var body: StandardMaterial3D = road._stage.coach.get_child(0).get_active_material(0)
	var day_material := body.transparency
	var lamp := road._stage.lamps[0]
	_check(lamp.is_visible_in_tree() and is_zero_approx(lamp.light_energy), "Phare préparé et éteint en journée")
	run.rocket_grace = 0.6
	road.render_run(run)
	_check(body.albedo_color.a < 0.99 and body.transparency == day_material,
		"La fin de propulsion fait clignoter le bus avec le matériau déjà dessiné")
	run.rocket_grace = 0.0
	run.lap = 4
	run.lap_progress = 0.3
	road.render_run(run)
	_check(lamp.is_visible_in_tree() and lamp.light_energy > 0.0 and body.transparency == day_material,
		"Le passage à la nuit allume le même phare")
	road.free()

func _test() -> void:
	_test_contact_shadow()
	var run := Run.new()
	run.start(27)
	var coach := Node3D.new()
	var fx := Effects.new()
	var sound := Audio.new()
	for node in [coach, fx, sound]:
		root.add_child(node)
	var color := func(_offset: float, _z: float) -> Color: return Color.SADDLE_BROWN
	fx.render_run(run, coach, MODEL, color)
	sound.start_run()
	var pickup := Props.new().make_prop("repair")
	_check(pickup.mesh.surface_get_material(0).shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL, "L'éclairage de la traînée ne modifie pas les autres accessoires")
	Props.new().animate_pickup(pickup, "repair", 1, 10)
	_check(is_equal_approx(pickup.position.y, 0.12 * sin(3.6)), "Oscillation de la trousse")
	pickup.free()

	for kind in ["cone", "barrier", "oil", "repair", "boost", "rocket", "ramp"]:
		run.objects.clear()
		run.objects.append({"id": -1, "type": kind, "z": 0.0, "lane": run.lane_x, "passed": false})
		run.step(1.0 / 60, 0, false)
		sound.effect("jump" if kind == "ramp" else kind)
		fx.render_run(run, coach, MODEL, color)
		sound.update_run(run, false, 1.0 / 60)
	for i in 12:
		run.step(1.0 / 60, 0, false)
		fx.render_run(run, coach, MODEL, color)
	for kind in ["cone", "barrier", "waterRipple", "waterDrop", "repairSpark", "boostHalo"]:
		_check(fx._drawn.get(kind, 0) >= 1, "Animation active pour %s" % kind)
	_check(fx._drawn.get("repairHalo", 0) == 2, "Double anneau de réparation")
	_check(fx._motor.visible and fx._plume.visible and fx._glow.visible and fx._trail.visible, "Tuyère, flamme, lumière et traînée de turbo")
	var glow_paint: ShaderMaterial = fx._glow.get_active_material(0)
	_check(glow_paint.shader == preload("res://view/scenery_shadow.gdshader") and glow_paint.get_shader_parameter("rocket_power") > 0.0,
		"La lueur de la fusée réutilise le shader de projection du décor")
	_check(is_equal_approx(fx._motor.position.y, MODEL.height + 0.20), "Moteur fixé sur le toit")
	_check(sound.rocket.playing, "Boucle de fusée")
	for kind in ["pothole", "cone", "barrier", "oil", "repair", "boost", "spin", "lap"]:
		var wav: AudioStreamWAV = sound._samples[kind]
		_check(wav.get_length() > 0.17 and not wav.data.is_empty(), "Synthèse de " + kind)
	_check(is_equal_approx(sound._samples.lap.get_length(), 0.445), "Quatre notes décalées de 75 ms au changement de tour")
	_check(sound.cue.stream == Audio.RAMP, "Échantillon de tremplin")
	sound.set_suspended(true)
	_check(sound.motor.stream_paused and sound.rocket.stream_paused, "Suspension des boucles")
	sound.set_suspended(false)

	run.start(41)
	fx.render_run(run, coach, MODEL, color)
	_check(fx._drawn.is_empty() and not fx._glow.visible and not fx._trail.visible, "Réinitialisation des impacts et de la propulsion")
	for i in 240:
		run.step(1.0 / 60, -1.0, false)
		fx.render_run(run, coach, MODEL, color)
	_check(fx._spray.multimesh.visible_instance_count > 0, "Projection aux pneus sur l’accotement")
	sound._shutdown(0)
	var initial_pitch := sound.motor.pitch_scale
	sound._shutdown(0.5)
	_check(sound.motor.pitch_scale < initial_pitch, "Chute de régime à l'arrêt")
	sound._shutdown(1)
	_check(not sound.motor.playing and sound.cue.stream == Audio.AIR_BRAKE, "Frein pneumatique à l'immobilisation")
	sound.finish_run()
	for node in [coach, fx, sound]:
		node.queue_free()
	await create_timer(0.35).timeout
	if not _failed:
		print("Ombre de contact, impacts, projections, propulsion, synthèse et arrêt audio vérifiés.")
	quit(1 if _failed else 0)
