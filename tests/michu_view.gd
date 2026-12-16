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
	_check(is_equal_approx(actor._van.mesh.get_aabb().size.x, 2 * _run.road_half_width), "Largeur sur trois voies")
	_step(1.2)
	_run.continue_boss_dialogue()
	await _render("02-fourgon")
	_step(2.38)
	await _render("03-jet")
	_check(actor._drops.visible_instance_count > 0 and not actor._shield.visible, "Jet et bouclier")
	boss.pass_limiter(_run)
	_step(4.10)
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
			_check(actor._glow.visible and not actor._grenade.visible, "Explosion")
		else:
			_step(1.18)
			await _render("07-bras")
			_check(actor._arm.visible and actor._doors[0].rotation.y < -1.0
				and actor._warning.visible and actor._warning.scale.x > 2 * Run.BUS_HALF_WIDTH, "Porte ouverte et cible visible")
			_step(0.17)
			await _render("08-frappe")
			_step(2.94)
			await _render("09-retour")
			_check(not actor._arm.visible and is_zero_approx(actor._doors[0].rotation.y), "Rentrée du bras")
	boss.health = 1
	boss.pass_limiter(_run)
	_step(2.79)
	await _render("10-tonneaux")
	_step(1.34)
	await _render("11-explosion")
	_check(actor._fire.visible_instance_count > 0 and not actor._van.visible, "Disparition du fourgon")
	_road.set_reduced_motion(true)
	_run = Run.new(true, true, true)
	_run.start_boss_debug(Run.MICHU_DEBUG_LAP, 45)
	_step(4.85)
	await _render("12-cinq-voies")
	actor = _road._boss_view._actor as Actor
	_check(is_equal_approx(actor._van.mesh.get_aabb().size.x, 2 * _run.road_half_width), "Largeur sur cinq voies")
	_road.free()
	if not _failed:
		print("Fourgon de Michu vérifié sur trois et cinq voies, quatre attaques et séquence de fin.")
	quit(1 if _failed else 0)


func _step(seconds: float) -> void:
	for frame in roundi(60 * seconds):
		_run.world_heading = atan(Run.road_slope(_run.road_z))
		_run.step(1.0 / 60.0, 0.0, false)


func _render(label: String) -> void:
	_road.render_run(_run)
	if not _folder.is_empty():
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var error := root.get_texture().get_image().save_png(_folder.path_join(label + ".png"))
		_check(error == OK, "Capture de " + label)


func _check(condition: bool, message: String) -> void:
	if not condition:
		printerr(message)
		_failed = true
