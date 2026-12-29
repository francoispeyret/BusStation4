extends SceneTree
## Avec une fenêtre, ajouter -- /chemin/de/captures pour comparer les effets.

const Run := preload("res://arcade/run.gd")
const CoopRun := preload("res://arcade/coop_run.gd")
const RoadView := preload("res://view/road_view.gd")
const FRAME := 1.0 / 60.0

var _failed := false
var _road := RoadView.new()
var _run := Run.new(true, false)


func _initialize() -> void:
	_test.call_deferred()


func _check(value: bool, message: String) -> void:
	if not value:
		_failed = true
		push_error(message)


func _drive(ticks: int) -> void:
	for i in ticks:
		_run.step(FRAME, 0.0, false)


func _sample(kind: String) -> void:
	_road.render_run(_run)
	var pulses := _road._effects._pulses
	var count := pulses.multimesh.visible_instance_count
	_check(pulses.visible and count > 0, "Effet absent pour " + kind)
	if count > 0:
		var pose := pulses.multimesh.get_instance_transform(count - 1)
		_road.render_run(_run)
		_check(pose.is_equal_approx(pulses.multimesh.get_instance_transform(count - 1)),
			"L’effet de %s reste figé en pause." % kind)
	if kind in ["magnet", "super_magnet"]:
		_check(pulses._used >= 2, "Les objets aspirés s’envolent vers le toit.")
		var lens := pulses._ripples[0]
		_check(lens.is_visible_in_tree() and lens.material_override.get_shader_parameter(&"charged") == (kind == "super_magnet"),
			"Réfraction au passage de l’anneau de " + kind)
		var phase: float = lens.material_override.get_shader_parameter(&"pull")
		_check(is_equal_approx(phase, _run.time / 0.70), "La distorsion de %s converge en 0,7 s." % kind)
	if kind == "warp":
		var tunnel := pulses.warp_tunnel
		var progress: float = tunnel.material_override.get_shader_parameter(&"progress")
		_check(tunnel.is_visible_in_tree() and progress > 0.0 and progress < 1.0, "Traversée du tunnel de warp.")
		_road.render_run(_run)
		_check(is_equal_approx(progress, tunnel.material_override.get_shader_parameter(&"progress")),
			"Le tunnel reste figé en pause.")
	await _capture(kind)
	_road.set_reduced_motion(true)
	_road.render_run(_run)
	_check(pulses.multimesh.visible_instance_count < count and pulses._used == 0,
		"Les particules et les objets animés sont réduits pour " + kind)
	if kind == "warp":
		_check(not pulses.warp_tunnel.visible and not pulses.warp_beam.visible and pulses.multimesh.visible_instance_count == 1,
			"Les animations réduites conservent uniquement le portail fixe.")
	if kind in ["magnet", "super_magnet"]:
		_check(not pulses._ripples[0].visible, "Aucune réfraction en animations réduites.")
	_road.set_reduced_motion(false)


func _capture(kind: String) -> void:
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().size() > 0:
		await RenderingServer.frame_post_draw
		var path := OS.get_cmdline_user_args()[0].path_join(kind + ".png")
		_check(root.get_texture().get_image().save_png(path) == OK, "Capture de " + kind)


func _test() -> void:
	root.add_child(_road)
	_road.set_detail(0)
	for kind: String in ["magnet", "super_magnet", "warp", "jump", "double_jump", "super_spring", "bumper", "super_shield"]:
		_run.start(23)
		_run.objects.clear()
		_run.traffic.clear()
		_run.spawns._next_road_item_z = INF
		_run._traffic._next_spawn = INF
		if kind in ["magnet", "super_magnet"]:
			_run.spawns.add_object(-1, 5.0, "snowflake")
			_run.spawns.add_object(1, 7.0, "balloon")
			_run.spawns.add_object(-1, 1.0, "barrier")
			_run.spawns.add_object(1, 1.0, "cone")
		if kind in Run.SPELLS:
			_run.store_spell(kind)
			_check(_run.release_spell(), "Lancement de " + kind)
			if kind == "double_jump":
				_drive(24)
				_check(_run.release_spell(), "Deuxième impulsion en vol")
		else:
			_run.spawns.add_object(_run.lane_x, 0.1, kind)
			_drive(1)
		_drive(10)
		await _sample(kind)
		if kind == "super_spring":
			_run.store_spell("jump")
			_check(_run.release_spell(), "Saut renforcé par le ressort")
			var half_jump := ceili(Run.SPRING_JUMP_SECONDS * 0.5 / FRAME)
			_drive(half_jump)
			await _sample("spring_flight")
			_drive(half_jump)
		if kind == "super_shield":
			var shield := _road._effects._shield
			_check(shield._panel.visible and shield._panel.material_override.albedo_color == shield.GOLD,
				"Le bouclier se pare d’or.")
			_run.damage.consume_shield()
			_drive(12)
			await _sample("shield_block")
			_check(shield._burst.visible and shield._panel.visible, "Le verre se reforme après un choc.")
		_drive(60)
		_road.render_run(_run)
		if kind in ["magnet", "super_magnet"]:
			var pulses := _road._effects._pulses
			_check(pulses.visible and pulses._used == 0, "Le vortex de %s continue après la première collecte" % kind)
			var phase: float = pulses._ripples[0].material_override.get_shader_parameter(&"pull")
			_check(is_equal_approx(phase, fposmod(_run.time / 0.70, 1.0)), "Le cycle de réfraction se répète.")
			_drive(90)
			_run.spawns.add_object(_run.lane_x + 1.0, 4.0, "ticket")
			_drive(6)
			await _sample(kind + "_fin")
			_road.render_run(_run)
			_check(pulses._used == 1, "Une nouvelle aspiration de %s anime seulement le dernier bonus" % kind)
			_drive(13)
			_road.render_run(_run)
			_check(pulses.visible, "Le vortex de %s reste visible jusqu’à la dernière image" % kind)
			_drive(1)
			_road.render_run(_run)
		if kind != "super_shield":
			_check(not _road._effects._pulses.visible, "Fin de l’effet de " + kind)
	_run.start(23)
	_road.render_run(_run)
	_check(not _road._effects._pulses.visible, "La nouvelle course démarre sans particules.")
	await _test_airstyle()
	await _test_warp()
	await _test_coop()
	_road.free()
	if not _failed:
		print("Effets de pouvoirs, aspiration, pause et animations réduites vérifiés.")
	quit(1 if _failed else 0)


func _test_airstyle() -> void:
	var pulses := _road._effects._pulses
	var previous := 0
	for tier in [[3, "C", "bike"], [4, "C", "bike"], [4, "U", "super_bike"], [4, "R", "super_saw"]]:
		_run.start(23)
		_run.objects.clear()
		_run.traffic.clear()
		_run.spawns._next_road_item_z = INF
		_run._traffic._next_spawn = INF
		_run.store_spell(tier[2])
		var hit := _run.bonuses.record_impact("airstyle", 1.15)
		hit.figures = tier[0]
		hit.rarity = tier[1]
		hit.reward = tier[2]
		_drive(19)
		_road.render_run(_run)
		var count := pulses.multimesh.visible_instance_count
		_check(count > previous and count < 96, "La célébration suit le nombre de figures puis la rareté")
		if DisplayServer.get_name() != "headless":
			var colors := {}
			for i in count:
				var shape := pulses.multimesh.get_instance_custom_data(i)
				if shape.r > 0.10 and shape.r < 0.25 and shape.g > 0.5:
					colors[pulses.multimesh.get_instance_color(i).to_html(false)] = true
			_check(colors.size() >= 3, "Les étoiles de chaque AIRSTYLE ont des sillages de plusieurs couleurs.")
		previous = count
		await _sample("airstyle_%d_%s" % [hit.figures, hit.rarity])
		_check(pulses.multimesh.visible_instance_count == 2 * hit.figures,
			"En animations réduites, seules les ailes fixes accompagnent la récompense")
		_drive(54)
		_road.render_run(_run)
		_check(not pulses.visible, "Les ailes disparaissent après l’atterrissage")


func _test_warp() -> void:
	_run.start(23)
	_road.render_run(_run)
	var stage := _road._stage
	var camera := stage.camera.transform
	var departure := _run.road_z
	_run.contacts.encounter({"type": "warp"})
	_road.render_run(_run, false, true)
	var beam := _road._effects._pulses.warp_beam
	_check(_road.advance_warp(0.14) and stage.coach.position.y > 2.0 and beam.is_visible_in_tree()
		and _road._rendered_z == departure and stage.camera.transform.is_equal_approx(camera),
		"La soucoupe soulève le bus sur le décor de départ.")
	var height := stage.coach.position.y
	var span: Vector3 = beam._column_paint.get_shader_parameter(&"span")
	_check(not stage.camera.is_position_in_frustum(beam._column.global_position + span),
		"L’émetteur du rayon reste hors champ.")
	await _capture("warp_depart")
	_road.render_run(_run, false, true)
	_check(_road.advance_warp(0.0) and is_equal_approx(stage.coach.position.y, height),
		"La pause ne relance pas le décollage.")
	_check(_road.advance_warp(0.14) and _road._rendered_z == _run.road_z and not _road.advance_warp(FRAME)
		and stage.coach.position.y > height, "Changement de décor au sommet du rayon.")
	_drive(11)
	_road.render_run(_run)
	_check(beam.is_visible_in_tree() and stage.coach.position.y > 1.0, "Le rayon accompagne la descente.")
	await _capture("warp_arrivee")
	_drive(35)
	_road.render_run(_run)
	_check(not beam.visible and absf(stage.coach.position.y) < 0.2, "Retour sur la route après le warp.")
	_road.set_reduced_motion(true)
	_run.contacts.encounter({"type": "warp"})
	_road.render_run(_run, false, true)
	_check(not _road.advance_warp(FRAME) and not beam.visible and absf(stage.coach.position.y) < 0.2,
		"Le warp réduit est instantané.")
	_road.set_reduced_motion(false)


func _test_coop() -> void:
	var race := CoopRun.new()
	race.start(23)
	var first := race.players[0]
	var second := race.players[1]
	first.objects.clear()
	first.traffic.clear()
	first.spawns._next_road_item_z = INF
	first._traffic._next_spawn = INF
	second.depth_offset = 6.0
	second.road_z = second._road_z_at_course(first.course_z())
	_road.set_partner(second, "lagon")
	for kind in ["snowflake", "balloon"]:
		first.spawns.add_object(0.0, second.road_z, kind)
	second.store_spell("magnet")
	race.step(FRAME, [Vector4.ZERO, Vector4.ZERO], 2)
	for tick in 25:
		race.step(FRAME, [Vector4.ZERO, Vector4.ZERO])
	_road.render_run(first)
	var pulses := _road._partner_effects._pulses
	_check(pulses._used == 2, "L’aimant de J2 anime les deux objets.")
	if pulses._used == 2:
		for i in 2:
			var item := pulses._items[i]
			var center := item.to_global(item.mesh.get_aabb().get_center())
			var coach := _road._partner_stage.coach if i == 0 else _road._stage.coach
			var target := coach.global_position + Vector3.UP * 3.0
			_check(center.distance_to(target) < 3.0, "Le bonus rejoint le bus qui le reçoit.")
	second.jumps.grant_airstyle(4)
	for tick in 25:
		race.step(FRAME, [Vector4.ZERO, Vector4.ZERO])
	_road.render_run(first)
	_check(pulses.visible and pulses._used == 0 and not _road._effects._pulses.visible,
		"Les ailes du pilote qui a réussi ses figures cohabitent avec son vortex")
	race.start(23)
	_road.render_run(first)
	second.contacts.encounter({"type": "warp"})
	_road.render_run(first, false, true)
	var driver := _road._effects._pulses
	_check(_road.advance_warp(0.14) and driver.warp_beam.is_visible_in_tree() and pulses.warp_beam.is_visible_in_tree()
		and _road._stage.coach.position.y > 2.0 and _road._partner_stage.coach.position.y > 2.0,
		"Le warp de J2 soulève ensemble les deux joueurs dans deux rayons.")
	await _capture("warp_coop_depart")
	_road.advance_warp(0.14)
	for tick in 9:
		race.step(FRAME, [Vector4.ZERO, Vector4.ZERO])
	_road.render_run(first)
	_check(driver.warp_tunnel.is_visible_in_tree() and not pulses.warp_tunnel.visible
		and driver.warp_beam.is_visible_in_tree() and pulses.warp_beam.is_visible_in_tree(),
		"Un seul tunnel et deux rayons à l’arrivée du warp de J2.")
	await _capture("warp_coop")
	for tick in 40:
		race.step(FRAME, [Vector4.ZERO, Vector4.ZERO])
	_road.render_run(first)
	_check(not driver.warp_tunnel.visible and not pulses.warp_tunnel.visible, "Fin de la traversée du tunnel.")
	# Les deux appuis renforcés à pleine vitesse donnent l'écart maximal.
	for jumper: Run in race.players:
		race.start(23)
		jumper.speed = Run.ROCKET_SPEED
		jumper.contacts.encounter({"type": "super_spring"})
		jumper.store_spell("double_jump")
		for i in 2:
			_check(jumper.release_spell(), "Saut coop renforcé")
			for tick in 60:
				var height := jumper.jump_height
				jumper.jumps.advance(FRAME)
				if jumper.jump_height <= height:
					break
		_check(absf(jumper.jump_height - 9.0) < 0.02, "Le double saut renforcé culmine à 9 m.")
		for lead: Run in race.players:
			for player: Run in race.players:
				player.depth_offset = Run.MAX_DEPTH_OFFSET if player == lead else 0.0
				player.road_z = player._road_z_at_course(10.0)
			_road.render_run(first)
			var camera := _road._stage.camera
			for label: Label3D in [_road._driver_label, _road._partner_label]:
				_check(label.visible and camera.is_position_in_frustum(label.global_position),
					"Les repères des deux bus restent dans le cadre au sommet du saut.")
			for stage in [_road._stage, _road._partner_stage]:
				_check(camera.is_position_in_frustum(stage.coach.global_position)
					and camera.is_position_in_frustum(stage.coach.to_global(Vector3.UP * stage.model.height)),
					"Le bus en vol et le bus au sol restent visibles aux deux butées.")
