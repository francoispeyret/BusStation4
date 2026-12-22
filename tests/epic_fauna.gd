extends SceneTree
## Vérifie à la fois les modèles animés et les projections des objets sortis du jeu.
## Avec une fenêtre, ajouter -- /chemin/de/captures pour contrôler les cinq effets.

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
	run._next_road_item_z = INF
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
	await _coop()
	_road.free()
	if not _failed:
		print("Apparition, projections, pause et animations réduites des cinq invocations vérifiées en solo et en coop.")
	quit(1 if _failed else 0)


func _solo(kind: String) -> void:
	var run := Run.new(true, false)
	run.start(23)
	_clear(run)
	if kind == "ultra_moth":
		run._traffic.add_vehicle("car", 1, 0.0, 29.0)
	else:
		run._add_object(0.0, 8.0 if kind == "ultra_fennec" else 19.0, "barrier")
	if kind == "ultra_whale":
		run._add_object(1.0, 100.0, "oil")
	_check(run.store_spell(kind) and run.release_spell(), "Invocation de " + kind)
	for tick in 32:
		run.step(FRAME, 0, false)
	_road.render_run(run)
	var fauna := _road._epic_fauna
	var cast := fauna._casts[0]
	if not cast:
		_check(false, "Modèle manquant pour " + kind)
		return
	var model := cast.get_child(0) as Node3D
	var pose := model.transform
	var count := fauna._fx.multimesh.visible_instance_count
	_check(model.is_visible_in_tree() and pose.is_finite() and count > 0, "Compagnon et particules de " + kind)
	_check(cast.get_child_count() == (7 if kind == "ultra_ram" else 1), "Taille du groupe de " + kind)
	_check(fauna._storm.visible == (kind == "ultra_fennec"), "Tempête réservée au fennec")
	var traffic := kind == "ultra_moth"
	var pieces := Fauna.displaced(run, "traffic" if traffic else "objects", false)
	_check(pieces.size() == 1, "Projection d’une seule cible pour " + kind)
	if not pieces.is_empty():
		var piece := pieces[0]
		var models: Dictionary = _road._traffic._vehicles if traffic else _road._visible_props
		_check(models.has(piece.id) and not piece.collected, "Le modèle projeté reste visible pour " + kind)
		_check(piece.height < 0 if kind == "ultra_butterfly" else piece.height > 0, "Direction de la projection de " + kind)
	if kind == "ultra_whale":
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
	_road.set_reduced_motion(false)
	for tick in 60:
		run.step(0.2, 0, false)
	_road.render_run(run)
	_check(not cast.visible and not fauna._storm.visible and not fauna._fx.visible, "Disparition complète de " + kind)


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
	var second := fauna._casts[1]
	_check(second != null and second.visible and fauna._casts[0].visible and fauna._storm.visible,
		"Les effets identiques des deux joueurs coexistent")
	if second != null:
		var first := fauna._casts[0].get_child(0) as Node3D
		var other := second.get_child(0) as Node3D
		_check(other.position.z < first.position.z - 6.0, "Le second fennec suit la profondeur de J2")
		_road.render_run(driver)
		_check(fauna._casts[1] == second, "Les deux modèles sont conservés entre les images")
	await _capture("fennecs_coop")
	_road.clear_partner()
