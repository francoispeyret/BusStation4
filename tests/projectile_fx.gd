extends SceneTree
## Une destination de capture peut être passée après -- avec une fenêtre.

const Run := preload("res://arcade/run.gd")
const RoadView := preload("res://view/road_view.gd")
const Models := preload("res://view/road_item_models.gd")
const FRAME := 1.0 / 60.0

var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)


func _test() -> void:
	var road := RoadView.new()
	root.add_child(road)
	road.set_detail(0)
	var view := road._attack_spells
	var previews := RoadView.StartPreview.new(road._stage.daylight, Viewport.MSAA_DISABLED)
	root.add_child(previews)
	view.add_previews(previews.models)
	var trail: MultiMesh
	var trails := 0
	for copy in previews.models.get_children():
		if copy is MultiMeshInstance3D and copy.material_override is ShaderMaterial \
				and copy.material_override.shader == view._fx.material_override.shader:
			trails += 1
			trail = copy.multimesh
	var prepared := false
	for part in previews._geometry():
		if part is MultiMeshInstance3D and part.multimesh == trail and trail != null:
			prepared = trail != view._fx.multimesh and trail.instance_count == 1
	_check(trails == 1 and prepared and view._fx.multimesh.visible_instance_count == 0,
		"Le chargement conserve un seul aperçu de la traînée sans modifier les particules en jeu.")
	previews.free()
	var run := Run.new(true, false)
	var icons: Array[Mesh] = []
	for kind in Run.EPIC_SPELLS:
		var icon := Models.spell_icon(kind)
		_check(icon != null and icon not in icons and icon == Models.spell_icon(kind)
			and icon.get_aabb().size.y > 0.8 and Models.model(kind) == null and not Run.is_pickup(kind),
			"La figurine de %s reste réservée au toit." % kind)
		icons.append(icon)
	for kind in Run.AttackSpell.KINDS:
		run.start(23)
		run.objects.clear()
		run.traffic.clear()
		run.spawns._next_road_item_z = INF
		run._traffic._next_spawn = INF
		run.store_spell(kind)
		_check(run.release_spell(), "Lancement de " + kind)
		road.render_run(run)
		var bike: bool = kind in [Run.AttackSpell.BIKE, Run.AttackSpell.SUPER_BIKE]
		if bike:
			_check(view._bikes[0].scale.is_equal_approx(Vector3.ONE), "Taille naturelle du vélo au lancement.")
		for frame in (26 if bike else 18):
			run.step(FRAME, 0.0, false)
			view.render_run(run, road._stage.camera, false, false)
		road.render_run(run)
		var count := view._fx.multimesh.visible_instance_count
		_check(view._fx.visible and count >= 12, "Traînée de " + kind)
		_check(view._twins[0].visible == (kind == "super_saw"), "La seconde lame est propre à la double scie.")
		var flock := view._ultras.filter(func(bird): return bird.visible)
		_check(flock.size() == (3 if kind == "ultra_eagle" else 0), "L’ULTRA aigle déploie trois oiseaux.")
		if flock.size() == 3:
			_check(flock[1].position.x < flock[0].position.x and flock[2].position.x > flock[0].position.x
				and count > 110, "Les deux ailiers et leurs traînées distinctes encadrent l’aigle de tête.")
		_check(view._bikes[0].visible == bike, "Visibilité du vélo pendant le tir de " + kind)
		if bike:
			_check(view._bikes[0].scale.x > 1.0, "Les roues restent lisibles à distance.")
		if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().size() > 0:
			await RenderingServer.frame_post_draw
			var path := OS.get_cmdline_user_args()[0].path_join(kind + ".png")
			_check(root.get_texture().get_image().save_png(path) == OK, "Capture de " + kind)
		view.render_run(run, road._stage.camera, false, false)
		_check(view._fx.multimesh.visible_instance_count == count, "La pause ne prolonge pas la traînée.")
		view.render_run(run, road._stage.camera, false, true)
		_check(view._fx.multimesh.visible_instance_count < count, "Les animations réduites suppriment la traînée.")
		view.render_run(run, road._stage.camera, true, false)
		_check(not view._fx.visible and not view._twins[0].visible
			and view._ultras.all(func(bird): return not bird.visible), "Aucun tir dans le garage.")
		if bike:
			var duration := Run.AttackSpell.BIKE_SECONDS if kind == Run.AttackSpell.BIKE else Run.AttackSpell.SUPER_BIKE_SECONDS
			for frame in ceili(duration / FRAME):
				if run.attack_spell == null:
					break
				run.step(FRAME, 0.0, false)
			view.render_run(run, road._stage.camera, false, false)
			_check(not view._bikes[0].visible, "Le vélo est rangé à la fin du tir.")
	road.free()
	if not _failed:
		print("Projectiles, traînées, pause, garage et animations réduites vérifiés.")
	quit(1 if _failed else 0)
