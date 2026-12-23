extends SceneTree

const Run := preload("res://arcade/run.gd")
const BossView := preload("res://view/boss_view.gd")

var _failed := false


func _initialize() -> void:
	await process_frame
	var view := BossView.new()
	var camera := Camera3D.new()
	root.add_child(camera)
	root.add_child(view)
	var fx := view._fx
	for lap in Run.debug_bosses():
		if lap == Run.JACKIE_BOSS_LAP:
			continue # Les impacts par voiture sont couverts par jackie_view.gd.
		var run := Run.new()
		run.start_boss_debug(lap, 41)
		run.boss.last_hit_at = run.time
		view.reduced_motion = false
		view.render_run(run, camera, false, 1.0)
		_check(fx._lamp.is_visible_in_tree() and fx._lamp.position.is_finite(), "Impact " + run.boss.id)
		view.reduced_motion = true
		view.render_run(run, camera, false, 1.0)
		_check(not fx._lamp.is_visible_in_tree(), "Mode réduit " + run.boss.id)
		view.reduced_motion = false
		run.boss.last_hit_at -= 0.4
		view.render_run(run, camera, false, 1.0)
		_check(not fx._lamp.is_visible_in_tree(), "Fin de l’impact " + run.boss.id)
		await process_frame
	fx.start(1.0, false)
	var point := Vector3(1, 2, -15)
	fx.impact_light(point, 0.0)
	for kind in fx.SHOTS:
		fx.projectile({"kind": kind}, Vector3.ZERO)
	fx.end_frame()
	_check(fx._lamp.position == point and not fx._lamp.shadow_enabled, "Priorité à l’impact pendant la salve.")
	_check(fx.multimesh.visible_instance_count == 2 + fx.SHOTS.size(), "Halos simultanés.")
	fx.start(1.0, false)
	fx.projectile({"kind": "surfer_ball", "returning": true}, point)
	fx.end_frame()
	_check(fx._lamp.light_color != fx.SHOTS.surfer_ball, "Couleur de renvoi.")
	view.free()
	camera.free()
	if not _failed:
		print("Impacts des boss, salve, renvoi et mode réduit vérifiés.")
	quit(1 if _failed else 0)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)
