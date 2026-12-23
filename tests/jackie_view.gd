extends SceneTree
## Avec une fenêtre et « -- /chemin/dossier », produit les vues de contrôle.

const Run := preload("res://arcade/run.gd")
const RoadView := preload("res://view/road_view.gd")
const Actor := preload("res://view/jackie_view.gd")
const Jackie := preload("res://arcade/bosses/jackie.gd")

var _road := RoadView.new()
var _run := Run.new()
var _folder := ""
var _failed := false


func _initialize() -> void:
	await process_frame
	root.add_child(_road)
	_road.set_detail(0)
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().is_empty():
		_folder = OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(_folder)
	_run.start_boss_debug(Run.JACKIE_BOSS_LAP, 41)
	var boss := _run.boss as Jackie
	_drive(3.12)
	await _render("01-entree")
	await _close_up("01b-face")
	var view := _road._boss_view
	var actor := view._actor as Actor
	_check(actor._cars.size() == Jackie.ROW_SIZE * 2, "Les deux rangées apparaissent ensemble.")
	for i in Jackie.ROW_SIZE:
		var car := actor._cars[i]
		var copy := actor._cars[i + Jackie.ROW_SIZE]
		var body := car.get_child(0) as MeshInstance3D
		_check(body.mesh == copy.get_child(0).mesh and car._paint != copy._paint, "Partage des maillages et feux indépendants.")
		_check(body.mesh.get_surface_count() == 1 and body.mesh.get_aabb().size.z > 6, "Caisse Blender regroupée.")
		_check(car._wheels.size() == 4 and (car._ball != null) == (i == 2), "Roues et boule du toit.")
		for wheel in car._wheels:
			_check(absf(wheel.position.y + wheel.get_aabb().position.y) < 0.001, "Contact des pneus.")
		_check(car.outlets.size() == (1 if i in [1, 3] else 2) and car.rear_anchor.z > 3, "Sorties d’échappement et lien.")
	_drive(2.12)
	_run.continue_boss_dialogue()
	_run.set_lighting_hour(14.0)
	await _render("02-jour")
	await _close_up("02b-flotte")
	var leader := actor._cars[2]
	var ball_pose := leader._ball.transform
	_check(not leader._headlight.visible, "Faisceau coupé en journée.")
	_run.set_lighting_hour(23.0)
	_drive(Jackie.FORMATION_SECONDS + 0.8)
	await _render("03-annonce")
	await _close_up("03b-charge")
	_check(leader._headlight.visible and leader._ball.transform != ball_pose, "Phares de nuit et boule tournante.")
	_check(leader._wing.rotation.x < -0.1 and actor._cars[7]._wing.rotation.x == 0.0, "Seule la voiture qui tire se charge.")
	_check(view._fx.visible, "La zone de largage est éclairée.")
	ball_pose = leader._ball.transform
	var axle := leader._wheels[0].transform
	_road.render_run(_run)
	_check(leader._ball.transform == ball_pose and leader._wheels[0].transform == axle, "La pause fige les pivots.")
	_drive(0.39)
	await _render("04-disco")
	await _close_up("04b-boule")
	_check(actor._drops.size() == 1 and view._fx._lamp.visible, "Éclairage de la boule avant révélation.")
	var ball: Dictionary = _run.objects.filter(func(o): return o.has("jackie_car_id")).front()
	var drop := actor._drops[ball.id]
	var count := view._fx.multimesh.visible_instance_count
	ball.jackie_payload = Jackie.HOTDOG
	_road.render_run(_run)
	_check(drop._ball.visible and count == view._fx.multimesh.visible_instance_count, "Le contenu reste secret.")
	_run.objects.clear()
	boss.link_player(_run, 2)
	_road.render_run(_run)
	_check(leader._paint.get_shader_parameter("linked") == 1.0 and actor._drops.is_empty(), "Hypnose et retrait de la boule.")
	_road.set_reduced_motion(true)
	await _render("05-reduit")
	_check(leader._ball.rotation.is_zero_approx() and leader._wheels[0].basis.is_equal_approx(Basis.IDENTITY)
		and not view._fx._lamp.visible, "Rotation et éclairage mobile réduits.")
	_road.set_reduced_motion(false)
	boss._lose_car(_run, _run, boss.cars[2])
	_drive(Jackie.SPIN_SECONDS * (Jackie.EXPLODE_PROGRESS + 0.04))
	await _render("06-impact")
	_check(not leader.visible and view._fx._lamp.visible, "L’impact remplace la voiture au bon instant.")
	view.render_run(_run, _road._stage.camera, true)
	_check(not view._fx.is_visible_in_tree() and view._actor == null, "Aucune lumière dans le garage.")
	_road.free()
	if not _failed:
		print("Jacky Tuning vérifié, dix voitures, pivots, hypnose, largage, impact et animations réduites.")
	quit(1 if _failed else 0)


func _drive(seconds: float) -> void:
	for frame in roundi(60.0 * seconds):
		_run.world_heading = atan(Run.road_slope(_run.road_z))
		_run.step(1.0 / 60.0, 0.0, false)


func _render(label: String) -> void:
	_road.render_run(_run)
	if _folder.is_empty():
		return
	# Les captures de présentation isolent les véhicules du gang.
	for section in _road._chunks.values():
		for inhabitant in section.population._animated:
			inhabitant.hide()
	await process_frame
	RenderingServer.force_draw()
	_check(root.get_texture().get_image().save_png(_folder.path_join(label + ".png")) == OK, "Capture de " + label)


func _close_up(label: String) -> void:
	if _folder.is_empty():
		return
	var camera := _road._stage.camera
	var original := camera.transform
	var fov := camera.fov
	var leader: Node3D = _road._boss_view._actor._cars[2]
	var aim := leader.position + Vector3.UP * 0.8
	var distance := Vector3(1.7, 5.45, 22.8) if label == "02b-flotte" else Vector3(2.9, 4.12, 15.9)
	if label == "01b-face":
		distance = Vector3(2.4, 6.4, -33.2)
	camera.position = aim + leader.basis * distance
	camera.fov = 34.0
	camera.look_at(aim)
	_road._boss_view.render_run(_run, camera, false, _road._stage.night)
	await process_frame
	RenderingServer.force_draw()
	_check(root.get_texture().get_image().save_png(_folder.path_join(label + ".png")) == OK, "Détail de " + label)
	camera.transform = original
	camera.fov = fov
	_road.render_run(_run)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)
