extends SceneTree
## Avec une fenêtre et « -- /chemin/dossier », enregistre aussi les phases du combat.

const Run := preload("res://arcade/run.gd")
const Michu := preload("res://arcade/bosses/michu.gd")
const View := preload("res://view/road_view.gd")
const Actor := preload("res://view/michu_view.gd")

var _road := View.new()
var _run := Run.new()
var _folder := ""
var _failed := false


func _initialize() -> void:
	await process_frame
	root.add_child(_road)
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().is_empty():
		_folder = OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(_folder)
	_run.start_boss_debug(Run.MICHU_DEBUG_LAP, 45)
	var boss := _run.boss as Michu
	_step(3.63)
	await _render("01-derapage")
	var actor := _road._boss_view._actor as Actor
	if actor == null:
		printerr("Le fourgon de Michu est absent.")
		quit(1)
		return
	_check_rig(actor)
	_step(1.2)
	_run.continue_boss_dialogue()
	await _render("02-fourgon")
	_step(2.38)
	await _render("03-jet")
	_check(actor._drops.visible_instance_count > 0 and actor._stream.visible and not actor._shield.visible, "Jet et bouclier")
	var nozzle := actor._van.mouth.global_position
	var outlet := actor._stream.global_transform * (Vector3.DOWN * 0.5)
	_check(outlet.distance_to(nozzle) < 0.002, "Le jet part du canon orienté")
	var wheel := actor._van.wheels[0].transform
	var lens := actor._van.lights[0].transform
	_road.render_run(_run)
	_check(wheel.is_equal_approx(actor._van.wheels[0].transform)
		and lens.is_equal_approx(actor._van.lights[0].transform), "Roues et faisceaux stables en pause")
	boss.pass_limiter(_run)
	_step(3.68)
	await _render("03b-salve")
	_check(actor._van.doors[0].rotation.y < -1.0 and not actor._van.arm.visible, "Ouverture pour les panneaux")
	var sign: Node3D = _road._boss_view._projectiles[0]
	_check(absf(actor._van.to_local(sign.global_position).x) < 0.01, "Départ du dernier panneau par la baie")
	_step(0.42)
	await _render("04-stop")
	_check(actor._shield.visible and _road._boss_view._projectiles.size() == 3, "Bouclier et trois panneaux")
	_run.set_lighting_hour(23.0)
	for kind: String in ["grenade", "baton"]:
		boss.stop_attacks()
		boss._next_attack = kind
		boss._begin_attack(_run)
		if kind == "grenade":
			_step(1.53)
			await _render("05-grenade")
			_check(actor._grenade.visible and actor._warning.visible, "Trajectoire et avertissement")
			_step(1.15)
			await _render("06-impact")
			_check(actor._blast.visible and not actor._grenade.visible, "Explosion")
		else:
			_step(1.18)
			await _render("07-bras")
			_check(actor._van.arm.visible and actor._van.doors[0].rotation.y < -1.0
				and actor._warning.visible and actor._warning.scale.x > 2 * Run.BUS_HALF_WIDTH, "Porte ouverte et cible visible")
			_step(0.17)
			await _render("08-frappe")
			var tip := actor._van.club.global_transform * (Vector3.UP * 3.777)
			_check(absf(tip.y) < 0.25 and actor._impact.visible_instance_count > 0, "Frappe calée sur l’impact")
			_step(2.94)
			await _render("09-retour")
			_check(not actor._van.arm.visible and is_zero_approx(actor._van.doors[0].rotation.y), "Rentrée du bras")
	boss.health = 1
	boss.pass_limiter(_run)
	_step(2.79)
	await _render("10-tonneaux")
	_step(1.08)
	await _render("11a-flash")
	_step(0.26)
	await _render("11-explosion")
	_check(actor._blast.fire.visible_instance_count > 0 and not actor._van.visible, "Disparition du fourgon")
	_check(actor._blast.sparks.visible_instance_count > 0 and actor._blast._fragments[0].is_visible_in_tree(),
		"Étincelles et roues détachées au moment de la déflagration")
	_step(0.53)
	await _render("11b-retombee")
	_step(0.40)
	_road.render_run(_run)
	_check(_run.boss == null and not actor._van.visible and not actor._blast.visible
		and not actor._blast.glow.is_visible_in_tree(), "Aucun vestige à la reprise de conduite")
	_road.set_reduced_motion(true)
	_run = Run.new(true, true, true)
	_run.start_boss_debug(Run.MICHU_DEBUG_LAP, 45)
	_step(4.85)
	await _render("12-cinq-voies")
	actor = _road._boss_view._actor as Actor
	_check_rig(actor)
	_run.continue_boss_dialogue()
	_step(2.4)
	await _render("13-jet-reduit")
	_check(actor._stream.visible and actor._drops.visible_instance_count == 0,
		"Jet lisible sans projections avec les animations réduites")
	boss = _run.boss as Michu
	boss.health = 1
	boss.pass_limiter(_run)
	_step(4.1)
	await _render("14-explosion-reduite")
	_check(actor._blast.visible and actor._blast.sparks.visible_instance_count == 0
		and not actor._blast._fragments[0].is_visible_in_tree(), "Déflagration réduite sans projections")
	_road.free()
	if not _failed:
		print("Fourgon de Michu vérifié sur trois et cinq voies, quatre attaques et séquence de fin.")
	quit(1 if _failed else 0)


func _check_rig(actor: Actor) -> void:
	var model := actor._van
	_check(model.wheels.size() == 6 and model.doors.size() == 2, "Six roues et deux battants")
	var inverse := model.global_transform.affine_inverse()
	for i in model.wheels.size():
		var wheel := model.wheels[i]
		var at := inverse * wheel.global_position
		var side := -1.0 if i < 3 else 1.0
		_check(is_equal_approx(at.x, side * (_run.road_half_width - 0.73))
			and is_equal_approx(at.y, 1.15), "Appui et écartement des roues")
		_check(wheel.mesh.get_surface_count() == 1, "Aplats regroupés à l'import")
	_check((inverse * model.mouth.global_position).is_equal_approx(Vector3(0, 7.24, 7.40)), "Buse du canon")


func _step(seconds: float) -> void:
	for frame in roundi(60 * seconds):
		_run.world_heading = atan(Run.road_slope(_run.road_z))
		_run.step(1.0 / 60.0, 0.0, false)


func _render(label: String) -> void:
	_road.render_run(_run)
	if not _folder.is_empty():
		await process_frame
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
		var error := root.get_texture().get_image().save_png(_folder.path_join(label + ".png"))
		_check(error == OK, "Capture de " + label)


func _check(condition: bool, message: String) -> void:
	if not condition:
		printerr(message)
		_failed = true
