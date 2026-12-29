extends SceneTree
## Vérifie à la fois les modèles animés et les projections des objets sortis du jeu.
## Avec une fenêtre, ajouter -- /chemin/de/captures pour contrôler les effets.

const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const View := preload("res://view/road_view.gd")
const Fauna := preload("res://view/epic_fauna.gd")
const FRAME := 1.0 / 60.0
const IDLE: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]

var _road := View.new()
var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_failed = true
		push_error(label)


func _clear(run: Run) -> void:
	run.objects.clear()
	run.traffic.clear()
	run._traffic.pattern_queue.clear()
	run.spawns._next_road_item_z = INF
	run._traffic._next_spawn = INF


func _capture(kind: String) -> void:
	var paths := OS.get_cmdline_user_args()
	if DisplayServer.get_name() != "headless" and not paths.is_empty():
		await RenderingServer.frame_post_draw
		_check(root.get_texture().get_image().save_png(paths[0].path_join(kind + ".png")) == OK, "Capture de " + kind)


func _test() -> void:
	root.add_child(_road)
	_road.set_detail(0)
	for kind: String in ["ultra_ram", "ultra_whale", "ultra_moth", "ultra_butterfly", "ultra_fennec"]:
		await _solo(kind)
	await _hen()
	_combined()
	await _coop()
	_road.free()
	if not _failed:
		print("Apparition, projections, pause et animations réduites des six invocations vérifiées en solo et en coop.")
	quit(1 if _failed else 0)


func _solo(kind: String) -> void:
	var run := Run.new(true, false)
	run.start(23)
	_clear(run)
	if kind == "ultra_moth":
		run._traffic.add_vehicle("car", 1, 0.0, 29.0)
	else:
		run.spawns.add_object(0.0, 8.0 if kind == "ultra_fennec" else 19.0, "barrier")
	if kind == "ultra_whale":
		run.spawns.add_object(1.0, 100.0, "oil")
	_check(run.store_spell(kind) and run.release_spell(), "Invocation de " + kind)
	for tick in 32:
		run.step(FRAME, 0, false)
	_road.render_run(run)
	var fauna := _road._epic_fauna
	var cast := fauna._casts.get(kind + "_0") as Node3D
	if not cast:
		_check(false, "Modèle manquant pour " + kind)
		return
	var model := cast.get_child(0) as Node3D
	var pose := model.transform
	if kind in ["ultra_moth", "ultra_butterfly"]:
		var tangent := Vector3(Run.Road.road_slope(run.road_z - pose.origin.z), 0.0, -1.0).normalized()
		_check(pose.basis.y.normalized().dot(tangent) > 0.8 and pose.basis.z.y < 0.0,
			"Antennes dans le sens de la route et ventre en bas pour " + kind)
	var count := fauna._fx.multimesh.visible_instance_count
	_check(model.is_visible_in_tree() and pose.is_finite() and count > 0, "Compagnon et particules de " + kind)
	_check(cast.get_child_count() == (7 if kind == "ultra_ram" else 1), "Taille du groupe de " + kind)
	var light := _road._stage.daylight
	_check((light.sandstorm > 0.0) == (kind == "ultra_fennec"), "Tempête réservée au fennec")
	if kind == "ultra_fennec":
		var fog := light.environment
		_check(fog.fog_enabled and fog.fog_density > 0.9 and fog.fog_depth_end < 80.0
			and fog.fog_depth_begin >= 18.0, "Le brouillard enveloppe la scène en gardant le car visible")
		_check(model.cyclone.is_visible_in_tree() and model.cyclone.mesh is CylinderMesh,
			"Le vortex suit le fennec sur la chaussée")
		_check(light._sand_bank.visible and is_equal_approx(light._sand_bank.position.x, Run.Road.road_x(run.road_z)),
			"Banc de sable volumétrique ancré dans la scène")
	var traffic := kind == "ultra_moth"
	var pieces := Fauna.displaced(run, "traffic" if traffic else "objects", false)
	_check(pieces.size() == 1, "Projection d’une seule cible pour " + kind)
	if not pieces.is_empty():
		var piece := pieces[0]
		var models: Dictionary = _road._traffic._vehicles if traffic else _road._visible_props
		_check(models.has(piece.id) and not piece.collected, "Le modèle projeté reste visible pour " + kind)
		_check(piece.height < 0 if kind == "ultra_butterfly" else piece.height > 0, "Direction de la projection de " + kind)
	if kind == "ultra_whale":
		_check_slide(model, run)
		var pools := 0
		for item in run.objects:
			var prop: MeshInstance3D = _road._visible_props[item.id]
			var lagoon := prop.material_override == fauna.pool_paint
			_check(lagoon == item.get("whale_pool", false), "La flaque ordinaire conserve sa peinture")
			pools += int(lagoon)
		_check(pools == 1, "Une seule flaque turquoise dans le sillage de la baleine")
	_road.render_run(run)
	_check(model.transform == pose and count == fauna._fx.multimesh.visible_instance_count,
		"Une image en pause conserve la pose de " + kind)
	await _capture(kind)
	_road.set_reduced_motion(true)
	_road.render_run(run)
	_check(cast.visible and fauna._fx.multimesh.visible_instance_count < count, "Animations réduites de " + kind)
	if kind == "ultra_fennec":
		var still := _road._stage.camera.transform
		_check(light._sand_bank.material_override.get_shader_parameter("flow") == Vector2.ZERO
			and model.cyclone.material_override.get_shader_parameter("age") == 0.0, "Sable stabilisé en mode réduit")
		_road.render_run(run, true)
		_check(light.sandstorm == 0.0 and not light._sand_bank.visible and not model.cyclone.is_visible_in_tree()
			and light.environment.fog_density < 0.2, "Le garage retrouve son éclairage habituel")
		_road.render_run(run)
		_check(light.sandstorm == 1.0 and _road._stage.camera.transform == still,
			"Le cadrage réduit reste stable après le retour du garage")
	_road.set_reduced_motion(false)
	for tick in 60:
		run.step(0.2, 0, false)
	_road.render_run(run)
	_check(not cast.visible and light.sandstorm == 0.0 and not fauna._fx.visible
		and (not light._sand_bank or not light._sand_bank.visible), "Disparition complète de " + kind)


func _hen() -> void:
	var run := Run.new()
	run.start(23)
	_clear(run)
	run.store_spell("super_hen")
	run.release_spell()
	for tick in 12:
		run.step(FRAME, 0, false)
	_road.render_run(run)
	for egg in run.objects:
		var prop: MeshInstance3D = _road._visible_props[egg.id]
		_check(prop.position.y > 2.0 and prop.get_node("PickupRing").global_position.y < 0.5,
			"Les œufs volent au-dessus des cibles indiquées au sol")
	await _capture("super_hen")
	run.store_spell("mega_hen")
	run.release_spell()
	for tick in 41:
		run.step(FRAME, 0, false)
	_road.render_run(run)
	var cast: Node3D = _road._epic_fauna._casts.mega_hen_0
	var bird := cast.get_child(0) as Fauna.Companion
	var normal: MeshInstance3D = _road._visible_props[run.objects[0].id]
	var gold: MeshInstance3D = _road._visible_props[run.objects[-1].id]
	var pose := bird.transform
	var shot := gold.transform
	_check(bird.is_visible_in_tree() and pose.is_finite() and normal.mesh != gold.mesh
		and normal.position.y < 0.5 and gold.position.y > 2.0, "La MÉGA poule vole et lance des œufs distincts")
	_road.render_run(run)
	_check(bird.transform.is_equal_approx(pose) and gold.transform.is_equal_approx(shot),
		"La pause fige la poule et son œuf")
	await _capture("mega_hen")
	_road.set_reduced_motion(true)
	_road.render_run(run)
	var wing := bird.rig.find_bone("WingLeft")
	var fixed := bird.rig.get_bone_pose(wing)
	run.step(0.1, 0, false)
	_road.render_run(run)
	_check(bird.rig.get_bone_pose(wing) == fixed and bird.is_visible_in_tree(), "Les ailes se figent en animations réduites")
	_road.set_reduced_motion(false)
	run.spells.clear()
	_road.render_run(run)
	_check(not cast.visible, "La poule disparaît avec le sort")


func _combined() -> void:
	var run := Run.new(true, false)
	run.start(23)
	_clear(run)
	for kind in ["ultra_fennec", "ultra_moth", "ultra_butterfly"]:
		_check(run.store_spell(kind) and run.release_spell(), "Invocation en série de " + kind)
	for tick in 36:
		run.step(FRAME, 0, false)
	_road.render_run(run)
	var casts := _road._epic_fauna._casts
	var night := casts.ultra_moth_0.get_child(0) as Node3D
	var day := casts.ultra_butterfly_0.get_child(0) as Node3D
	_check(night.is_visible_in_tree() and day.is_visible_in_tree() and night.position.distance_to(day.position) > 5.0,
		"Les deux papillons volent de part et d’autre du même bus")
	_check(casts.ultra_fennec_0.visible and _road._stage.daylight.sandstorm == 1.0,
		"Le fennec maintient sa tempête pendant les deux invocations suivantes")
	for tick in 24:
		run.step(0.2, 0, false)
	_road.render_run(run)
	_check(not casts.ultra_fennec_0.visible and _road._stage.daylight.sandstorm == 0.0
		and night.is_visible_in_tree() and day.is_visible_in_tree(), "Seule la tempête prend fin après cinq secondes")


func _coop() -> void:
	var race := Coop.new()
	race.start(72)
	var driver := race.players[0]
	var guest := race.players[1]
	_clear(driver)
	guest.depth_offset = 7.5
	guest.road_z = guest._road_z_at_course(driver.course_z())
	_road.set_partner(guest, "lagon")
	for player in race.players:
		player.store_spell("ultra_fennec")
	for tick in 32:
		race.step(FRAME, IDLE, 3 if tick == 0 else 0)
	_road.render_run(driver)
	var fauna := _road._epic_fauna
	var second := fauna._casts.get("ultra_fennec_1") as Node3D
	_check(second != null and second.visible and fauna._casts.ultra_fennec_0.visible and _road._stage.daylight.sandstorm == 1.0,
		"Les effets identiques des deux joueurs coexistent")
	if second != null:
		var first := fauna._casts.ultra_fennec_0.get_child(0) as Node3D
		var other := second.get_child(0) as Node3D
		_check(other.position.z < first.position.z - 6.0, "Le second fennec suit la profondeur de J2")
		_road.render_run(driver)
		_check(fauna._casts.ultra_fennec_1 == second, "Les deux modèles sont conservés entre les images")
	await _capture("fennecs_coop")
	driver.spells.clear()
	_road.render_run(driver)
	_check(_road._stage.daylight.sandstorm == 1.0 and _road._stage.daylight.environment.fog_depth_begin > 25.0
		and not fauna._casts.ultra_fennec_0.visible and second.visible, "J2 entretient la tempête sans masquer le bus de tête")
	_road.clear_partner()


func _check_slide(whale: Fauna.Companion, run: Run) -> void:
	var wave := whale.tsunami
	_check(wave.is_visible_in_tree() and wave._spray.visible, "Deux rouleaux et leurs embruns")
	var z := run.road_z - wave.global_position.z
	var tangent := Fauna.BossActor.road_pose(run.road_z, 0.0, z - run.road_z, 0.0, _road._stage.camera)
	var belly := whale.global_transform * Vector3(0, -5.94, 0)
	_check(belly.distance_to(tangent.origin) < 0.002 and whale.global_basis.x.normalized().dot(-tangent.basis.z) > 0.9,
		"Ventre au ras de la chaussée et tête dans le sens de la glissade")
	_check(is_equal_approx(wave._water.get_shader_parameter("age"), run.epic.age),
		"Les rouleaux partagent l'horloge de la glissade")
	var test_state := run.epic.duplicate()
	var before := whale.transform
	for tick in [54, 80, 107, 148]:
		test_state.age = tick * FRAME
		test_state.z = Run.Road.z_at_distance(test_state.origin + 50.0 * test_state.age)
		wave.slide(whale, test_state, run.road_z, _road._stage.camera, true, 1.0, _road._epic_fauna._fx)
		var contact := whale.global_transform * Vector3(0, -5.94, 0)
		var height := Fauna.BossActor.Biomes.ground_bend(contact, _road._stage.camera)
		_check(absf(contact.y - height) < 0.002 and not wave._spray.visible,
			"Glissade au sol au-dessus de l’horizon courbe sans embruns en animations réduites")
	test_state.z = Run.Road.z_at_distance(test_state.origin + Run.EpicSpell.WHALE_METRES)
	wave.slide(whale, test_state, run.road_z, _road._stage.camera, false, 1.0, _road._epic_fauna._fx)
	_check(not whale.visible, "La baleine a disparu à 150 m même sous fusée")
	_road.render_run(run)
	_check(whale.visible and whale.transform == before, "Pose restaurée après un changement de temps")
