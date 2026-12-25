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
