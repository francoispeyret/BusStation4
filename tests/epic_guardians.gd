extends SceneTree
## Avec une fenêtre, ajouter -- /chemin/de/captures pour examiner les quatre invocations.

const Run := preload("res://arcade/run.gd")
const Coop := preload("res://arcade/coop_run.gd")
const Snapshot := preload("res://arcade/run_snapshot.gd")
const RoadView := preload("res://view/road_view.gd")
const CatSquare := preload("res://view/giants/cat_square.gd")
const FRAME := 1.0 / 60.0

var _failed := false
var _road := RoadView.new()
var _view := _road._epic_guardians


func _initialize() -> void:
	_test.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		push_error(message)


func _capture(kind: String) -> void:
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().size() > 0:
		await RenderingServer.frame_post_draw
		var path := OS.get_cmdline_user_args()[0].path_join(kind + ".png")
		_check(root.get_texture().get_image().save_png(path) == OK, "Capture de " + kind)


func _quiet(run: Run) -> void:
	run.objects.clear()
	run.traffic.clear()
	run._traffic._next_spawn = INF
	run.spawns._next_road_item_z = INF


func _solo(kind: String, frames: int) -> void:
	var run := Run.new(true, false)
	run.start(23)
	_quiet(run)
	if kind in ["ultra_cat", "giga_eagle"]:
		for i in 4:
			run.spawns.add_object(i % 3 - 1, 28.0 + 14.0 * i, "barrier")
	_check(run.store_spell(kind) and run.release_spell(), "Invocation de " + kind)
	for tick in frames:
		run.step(FRAME, 0.0, false)
	_road.render_run(run)
	var model := _view._models.get(kind + "0") as Node3D
	if not model:
		_check(false, "Modèle absent pour " + kind)
		return
	var count := _view._fx.multimesh.visible_instance_count
	_check(model.visible and count >= 10, "Apparition de la créature et des effets de " + kind)
	if count < 1:
		return
	match kind:
		"ultra_cat":
			var place := CatSquare.Model.new()
			var village_body := place.cat._rig.get_node("Body") as MeshInstance3D
			var spell_body := model.find_child("Body", true, false) as MeshInstance3D
			_check(spell_body and spell_body.mesh == village_body.mesh and spell_body.skin
				and spell_body.material_override == village_body.material_override,
				"Le pouvoir ULTRA et la place partagent le même maillage et le même pelage")
			place.free()
			var paw := model.to_global(model.paw_position())
			var shot: Dictionary = run.epics[kind].shots[0]
			var target := _view._target(run, shot)
			_check(_view._ball_path(paw, target, 0.0).distance_to(paw) < 0.001,
				"Le tir commence à la profondeur réelle de la patte")
			var progress: float = (run.epics[kind].age - shot.start) / _view.Epic.CAT_FLIGHT
			_check(_view._models.ball0.visible and _view._models.ball0.position.is_equal_approx(
				_view._ball_path(paw, target, progress)), "Une balle quitte la patte du chat")
		"ultra_rabbit":
			_check(run.jump_height > 3.0 and model.position.y > run.jump_height, "Le lapin suit le saut du pilote")
		"ultra_turtle":
			_check(_view._models.armor0.visible, "Les écailles se referment sur le bus")
		"giga_eagle":
			_check(model._wings.size() == 2 and model._hammer.visible and count > 110,
				"Le griffon et son cavalier foudroient les quatre cibles")
	await _capture(kind)
	var pose := model.transform
	var spark := _view._fx.multimesh.get_instance_transform(count - 1)
	_road.render_run(run)
	_check(model.transform.is_equal_approx(pose) and count == _view._fx.multimesh.visible_instance_count
		and _view._fx.multimesh.get_instance_transform(count - 1).is_equal_approx(spark),
		"La pause fige le modèle et les effets de " + kind)
	_road.set_reduced_motion(true)
	_road.render_run(run)
	_check(model.visible and _view._fx.multimesh.visible_instance_count < count, "Animations réduites de " + kind)
	_road.set_reduced_motion(false)
	for tick in 60:
		if run.epic.is_empty():
			break
		run.step(0.2, 0.0, false)
	_road.render_run(run)
	_check(not model.visible and not _view._fx.visible, "Disparition de " + kind)


func _coop() -> void:
	var race := Coop.new()
	race.start(42)
	_quiet(race.camera_run())
	_road.set_partner(race.players[1], "alpin")
	race.players[0].store_spell("ultra_turtle")
	race.players[0].store_spell("ultra_rabbit")
	race.players[1].store_spell("ultra_cat")
	race.step(FRAME, [Vector4.ZERO, Vector4.ZERO], 3)
	race.step(FRAME, [Vector4.ZERO, Vector4.ZERO], 1)
	for tick in 46:
		race.step(FRAME, [Vector4.ZERO, Vector4.ZERO])
	_road.render_run(race.camera_run())
	var models := _view._models
	_check(models.ultra_turtle0.visible and models.ultra_rabbit0.visible and models.ultra_cat1.visible
		and models.armor0.visible and models.armor1.visible and models.armor0.position.x < models.armor1.position.x,
		"La tortue de J1 protège les deux bus pendant le saut du lapin et les tirs de J2")
	await _capture("coop_guardians")
	var pose: Transform3D = models.armor1.transform
	var copy := Snapshot.decode_coop(Snapshot.encode_coop(race))
	_check(copy != null, "Reprise avec trois invocations")
	if copy:
		_road.set_partner(copy.players[1], "alpin")
		_road.render_run(copy.camera_run())
		_check(models.armor1.transform.is_equal_approx(pose) and models.ultra_cat1.visible
			and models.ultra_turtle0.visible and models.ultra_rabbit0.visible,
			"La reprise conserve les trois invocations et la position de la carapace")
	_road.clear_partner()
	_road.render_run(race.camera_run(), true)
	_check(not _view._fx.visible and models.values().all(func(node): return not node.visible),
		"Le garage ne garde ni familier ni particules")


func _test() -> void:
	root.add_child(_road)
	_road.set_detail(0)
	_road.set_coach("lagon")
	await _solo("ultra_cat", 12)
	await _solo("ultra_turtle", 52)
	await _solo("ultra_rabbit", 65)
	await _solo("giga_eagle", 19)
	await _coop()
	_road.free()
	if not _failed:
		print("Chat, tortue, lapin et griffon vérifiés en solo, en coop et à la reprise.")
	quit(1 if _failed else 0)
