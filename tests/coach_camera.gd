extends SceneTree
## Une sauvegarde pendant le panoramique doit reprendre le même cadre et le
## même angle de remorque, même si la scène de conduite a été recréée.

const Run := preload("res://arcade/run.gd")
const Stage := preload("res://view/coach_stage.gd")

var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		_failed = true


func _mount() -> Stage:
	var stage := Stage.new()
	stage.set_coach("mue")
	root.add_child(stage)
	return stage


func _test() -> void:
	_test_cockpit()
	var run := Run.new(true, false)
	run.start_giant_debug("whale", 41)
	var stage := _mount()
	stage.render_run(run)
	run.road_z = Run.Giants.center_z(run.road_lap()) - 25.0
	run.time += 0.45
	stage.render_run(run)
	# Le train arrière n’a pas encore rattrapé le cap de la caisse avant.
	run.world_heading += 0.24
	run.road_z += 1.0
	run.time += 0.05
	stage.render_run(run)
	var motion := stage.motion_snapshot()
	_check(absf(motion.pan) > 0.0 and absf(motion.pan) < 1.0, "Le panoramique est en cours.")
	_check(not is_equal_approx(motion.trailer, run.world_heading), "La remorque est en virage.")
	var frame := stage.camera.transform
	var field := stage.camera.fov
	var trailer := stage.trailer_body.global_transform
	stage.free()

	stage = _mount()
	stage.restore_motion(run, motion)
	for i in 2:
		stage.render_run(run)
		_check(stage.camera.transform.is_equal_approx(frame) and is_equal_approx(stage.camera.fov, field),
			"La reprise et les images en pause conservent le cadrage.")
		_check(stage.trailer_body.global_transform.is_equal_approx(trailer),
			"La reprise et les images en pause conservent l’articulation du bus.")
	run.time += 0.15
	stage.render_run(run)
	_check(absf(stage.motion_snapshot().pan) > absf(motion.pan), "Le panoramique reprend avec la conduite.")

	stage.reduced_motion = true
	stage.restore_motion(run, motion)
	stage.render_run(run)
	_check(is_zero_approx(stage.motion_snapshot().pan), "Les animations réduites annulent le panoramique.")
	_check(is_equal_approx(stage.motion_snapshot().trailer, motion.trailer),
		"Les animations réduites conservent le cap de la remorque.")
	stage.free()
	if not _failed:
		print("Reprise du cadrage et de la remorque vérifiée pendant le passage de la baleine.")
	quit(1 if _failed else 0)


func _test_cockpit() -> void:
	var run := Run.new()
	run.start(27)
	var stage := _mount()
	stage.set_coach("mue", false, true)
	for z: float in [0.0, 105.0, 470.0, 1200.0]:
		run.road_z = z
		stage.render_run(run, true)
		_check(not stage.coach.visible and not stage._contact.visible, "Aucune carrosserie devant le pare-brise.")
		var camera := stage.camera
		var aim := Vector3(Run.road_x(z + 20.0), 0.0, -20.0)
		var point := camera.unproject_position(aim) / root.get_visible_rect().size
		_check(point.x > 0.5 and point.x < 0.65 and absf(point.y - 0.5) < 0.05,
			"La voie reste au centre du pare-brise dans les virages.")
	var framing := stage.camera.transform
	var field := stage.camera.fov
	stage.reduced_motion = true
	stage.render_run(run, true)
	_check(stage.camera.transform.is_equal_approx(framing), "Le cadrage reste stable à l’arrêt.")
	stage.set_coach("mue", true)
	stage.render_run(run, true)
	_check(stage.coach.visible and stage._garage_padlock.visible and not stage._mountains.visible,
		"La présentation extérieure conserve le cadenas du bus verrouillé.")
	stage.set_coach("mue", true, true)
	stage.render_run(run, true)
	_check(stage.camera.transform.is_equal_approx(framing) and is_equal_approx(stage.camera.fov, field)
		and stage._mountains.visible and not stage.coach.visible and not stage._garage_padlock.visible,
		"Le même bus verrouillé retrouve la vue conducteur sans cadenas devant le pare-brise.")
	stage.set_coach("mue", false, true)
	stage.render_run(run, true)
	_check(stage.camera.transform.is_equal_approx(framing), "Un bus jouable garde le même cadrage.")
	stage.render_run(run)
	_check(stage.coach.visible and not stage._mountains.visible and not stage.camera.transform.is_equal_approx(framing),
		"Le départ rétablit la caméra de course.")
	stage.free()
