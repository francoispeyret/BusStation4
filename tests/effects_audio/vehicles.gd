extends "../support/check_group.gd"

const Run := preload("res://arcade/run.gd")
const CoopRun := preload("res://arcade/coop_run.gd")
const RoadView := preload("res://view/road_view.gd")
const Stage := preload("res://view/coach_stage.gd")
const Terrain := preload("res://view/biomes/terrain.gd")


func check_vehicles() -> void:
	_test_alpin_wheels()
	_test_coach_lights("alpin")
	_test_coach_lights("lagon")
	_test_roadside_lamps()
	_test_toll_lights()
	_test_rear_visibility()


func _test_alpin_wheels() -> void:
	var stage := Stage.new()
	stage.partner_view = true
	stage.set_coach("alpin")
	_tree.root.add_child(stage)
	var run := Run.new(false, false)
	run.start(27)
	run.speed = 72.0
	_check(stage.wheels.size() == 4, "L’Alpin possède quatre roues indépendantes.")
	for tread: PackedVector3Array in stage._treads:
		_check(tread.size() == 32, "Les deux bords du pneu à seize facettes sont au rayon de roulement.")
	for sample: Vector2 in [Vector2(0, 0), Vector2(PI / 2, 1), Vector2(PI, -1), Vector2(TAU, 0)]:
		run.road_z = 0.46 * sample.x
		run.steer = sample.y
		stage.render_run(run)
		# La suspension ne déplace les pivots que verticalement.
		var pivots := [Vector2(-1.16, -1.54), Vector2(1.16, -1.54), Vector2(-1.16, 1.55), Vector2(1.16, 1.55)]
		for wheel in stage.wheels:
			pivots.erase(Vector2(wheel.position.x, wheel.position.z))
			var yaw := -0.14 * run.steer if wheel.position.z < 0.0 else 0.0
			var expected := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -sample.x)
			_check(wheel.basis.is_equal_approx(expected), "Les roues de l’Alpin roulent et seul l’avant braque.")
		_check(pivots.is_empty(), "Les quatre roues de l’Alpin conservent leurs pivots en virage.")
	stage.free()


func _test_coach_lights(coach_id: String) -> void:
	var run := Run.new()
	run.start(27)
	var road := RoadView.new()
	_tree.root.add_child(road)
	road.set_coach(coach_id)
	road.render_run(run)
	var body: StandardMaterial3D = road._stage.coach.get_child(0).get_active_material(0)
	var day_material := body.transparency
	var caster: MeshInstance3D = road._stage._shadow_casters[0]
	var lamp := road._stage.lamps[0]
	var rear: StandardMaterial3D
	var glass: StandardMaterial3D
	for source: StandardMaterial3D in road._stage.paints:
		if source.get_meta("glass_layer", -1) == 1:
			glass = road._stage.paints[source]
		if source.get_meta("lens", 0) == 2:
			rear = road._stage.paints[source]
	var day_sky := glass.emission if glass else Color.BLACK
	var day_energy := glass.emission_energy_multiplier if glass else 0.0
	_check(day_energy > 0.0 and day_sky == road._stage.daylight.glass_colors[1], "La vitre reprend la teinte du ciel")
	_check(rear != null, "La flotte sépare les feux arrière des phares")
	if rear != null:
		run.braking = true
		road.render_run(run)
		_check(rear.emission_energy_multiplier > 1.0, "Le feu stop fonctionne au soleil")
		run.braking = false
		road.render_run(run)
		_check(is_zero_approx(rear.emission_energy_multiplier), "Relâcher le frein éteint le feu stop")
	_check(lamp.is_visible_in_tree() and is_zero_approx(lamp.light_energy), "Phare préparé et éteint en journée")
	run.rocket_grace = 0.6
	road.render_run(run)
	_check(body.albedo_color.a < 0.99 and body.transparency == day_material and caster.visible,
		"La fin de propulsion fait clignoter le bus avec le matériau déjà dessiné")
	run.rocket_grace = 0.0
	run.active_bonus = "ghost"
	road.render_run(run)
	_check(body.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and is_equal_approx(body.albedo_color.a, 0.50)
		and not caster.visible and not road._stage._contact.visible, "Le fantôme conserve sa carrosserie translucide sans ombre portée")
	run.active_bonus = ""
	run.time = 0.85 * Run.LIGHT_CYCLE_SECONDS - Run.LIGHT_NOON_SECONDS
	road.render_run(run)
	_check(glass and glass.emission_energy_multiplier < day_energy and glass.emission != day_sky,
		"La nuit modifie et atténue le reflet du vitrage")
	_check(lamp.is_visible_in_tree() and lamp.light_energy > 0.0 and body.transparency == day_material and caster.visible,
		"Le passage à la nuit allume le même phare et le bus retrouve son ombre après le bonus")
	road.free()


func _test_toll_lights() -> void:
	var road := RoadView.new()
	_tree.root.add_child(road)
	var run := Run.new()
	run.start_level_test(7, 4)
	run.road_z = run.toll.z + Run.Toll.FORK_FROM - 2.0
	run.world_heading = atan(Run.Road.road_slope(run.road_z))
	run.spawns._next_road_item_z = INF
	run._traffic._next_spawn = INF
	run.objects.clear()
	run.set_lighting_hour(13.0)
	road.render_run(run)
	var plaza := road._toll_plaza
	var dots := plaza._difficulty_display.multimesh
	var dots_before := dots.instance_count
	_check(plaza.visible and plaza._displayed_difficulty == 10 and dots_before > 0,
		"Le panneau orange affiche 10 % à l’approche du premier péage.")
	var board := plaza._difficulty_board
	var board_z := run.road_z - board.global_position.z
	var median_top := Run.Toll.MEDIAN_HEIGHT + Terrain.ground_bend(board.global_position, road._stage.camera)
	_check(is_equal_approx(board.global_position.y, median_top) and absf(board.global_position.x - Run.road_x(board_z)) < 0.10
		and board_z < run.toll.z and plaza._difficulty_display.global_position.y < median_top + 2.5,
		"Le panneau repose au milieu du terre-plein, avant les barrières.")
	var porch := plaza._night_lamps.keys()[0] as OmniLight3D
	var blue := plaza._lane_glows[0]
	var day_glow := blue.light_energy
	_check(day_glow > 0.0 and not porch.visible, "Les panneaux restent allumés en journée et les luminaires s'éteignent.")
	run.set_lighting_hour(0.0)
	road.render_run(run)
	var bright := plaza._difficulty_paint.albedo_color
	var orange_glow := plaza._difficulty_glow.light_energy
	_check(porch.visible and porch.light_energy > 0.0 and blue.light_energy > day_glow
		and plaza._lane_glows[1].visible and orange_glow > 0.0,
		"Les cabines et les trois panneaux éclairent le péage la nuit.")
	run.time = 0.75
	run.set_lighting_hour(0.0)
	road.render_run(run)
	_check(plaza._difficulty_paint.albedo_color != bright and plaza._difficulty_glow.light_energy < orange_glow,
		"Le clignotement du panneau orange module aussi sa lumière sur la route.")
	var dim := plaza._difficulty_paint.albedo_color.srgb_to_linear().get_luminance()
	var background := Color("#111419").srgb_to_linear().get_luminance()
	_check((dim + 0.05) / (background + 0.05) > 5.0,
		"Les chiffres restent contrastés au creux du clignotement.")
	road.set_reduced_motion(true)
	road.render_run(run)
	_check(plaza._difficulty_paint.albedo_color == bright and is_equal_approx(plaza._difficulty_glow.light_energy, orange_glow),
		"Le panneau garde un éclat stable avec les animations réduites.")
	for _frame in 450:
		run.step(1.0 / 60.0, 1.0 if not run.toll.sides.has(0) else 0.0, false)
		if run.toll.paid:
			break
	road.render_run(run)
	_check(run.difficulty_percent == 20 and plaza._displayed_difficulty == 20 and dots.instance_count != dots_before,
		"Le nombre affiché se met à jour au franchissement de la barrière.")
	run.route._difficulty_percent = 1250
	road.render_run(run)
	_check(plaza._displayed_difficulty == 1250 and plaza._difficulty_display.scale.x < 1.0,
		"Les grands pourcentages restent dans le cadre du panneau.")
	road.free()


func _test_roadside_lamps() -> void:
	var road := RoadView.new()
	_tree.root.add_child(road)
	var run := Run.new(false, false)
	run.start(27)
	run.set_route(["city"])
	run.road_z = 356.0
	run.phase = "driving"
	run.set_lighting_hour(0.0)
	var lamps := road._roadside_lights
	for detail in [0, 3]:
		road.set_detail(detail)
		road.render_run(run)
		var count := 0
		for lamp: OmniLight3D in lamps.get_children():
			if lamp.is_visible_in_tree() and lamp.light_energy > 0.0:
				count += 1
		_check(count > 0 and count <= mini(5, 2 + detail), "Budget des lampadaires actifs au niveau %d" % detail)
		var street := false
		var left := false
		var right := false
		for i in lamps.reflection_count:
			var source := lamps.reflections[i]
			var depth := road._stage.camera.global_position.z - source.z
			if depth > 75.0:
				_check(depth < 130.0 and absf(source.w) > 0.0 and absf(source.w) < 1.0,
					"Les halos lointains se fondent progressivement dans la nuit.")
				street = street or source.w < 0.0
				left = left or (source.w > 0.0 and source.y < 0.0)
				right = right or (source.w > 0.0 and source.y > 0.0)
		_check(street and left and right and lamps.reflection_count > lamps.MAX_LIGHTS,
			"Les lampadaires et les deux côtés du boulevard restent éclairés au-delà de 75 m au niveau %d." % detail)
	run.set_lighting_hour(12)
	road.render_run(run)
	_check(not lamps.visible and lamps.reflection_count == 0, "Les lampadaires et leurs reflets s’éteignent à midi")
	run.start(27)
	run.set_route(["desert"])
	run.road_z = 356.0
	run.set_lighting_hour(0)
	road.render_run(run)
	_check(lamps.reflection_count == 0, "Les halos de la ville disparaissent dans le désert.")
	for lamp: OmniLight3D in lamps.get_children():
		_check(not lamp.is_visible_in_tree(), "Recharger le désert libère les sources de la ville")
	road.free()


func _test_rear_visibility() -> void:
	var viewport := SubViewport.new()
	_tree.root.add_child(viewport)
	var road := RoadView.new()
	viewport.add_child(road)
	var run := Run.new()
	for sample: Vector3i in [Vector3i(1280, 720, 6), Vector3i(660, 2000, 28)]:
		viewport.size = Vector2i(sample.x, sample.y)
		run.start(27)
		run.depth_offset = Run.SOLO_DEPTH_OFFSET
		run.road_z = Run.Road.z_at_distance(160.0 + run.depth_offset)
		var ramp := {"id": -1, "type": "ramp", "z": -float(sample.z), "lane": 0.0, "passed": true}
		var mark := {"id": -2, "type": "boss_bicycle", "z": ramp.z, "lane": 0.0, "passed": true}
		run.objects.assign([ramp, mark])
		var bus := run._traffic.add_vehicle("bus", -1, 0.0, ramp.z)
		run.contacts.check_objects(0.0)
		run._traffic.advance(run, 0.0, 0.0, false)
		road.render_run(run)
		var camera := road._stage.camera
		road._boss_view._render_road_marks(run, camera, true)
		var prop: MeshInstance3D = road._visible_props.get(ramp.id)
		_check(prop != null and camera.is_position_in_frustum(prop.position + Vector3.UP * 0.45),
			"Le tremplin reste visible derrière le bus en %d × %d" % [sample.x, sample.y])
		_check(road._boss_view._marks.has(mark.id) and road._traffic._vehicles.has(bus.id),
			"Le marquage de boss et le trafic restent disponibles au même endroit")

		var beyond_view := run.course_z() - run.road_z - Run.Road.REAR_VISIBILITY_METRES - 1.0
		ramp.z = beyond_view
		mark.z = beyond_view
		bus.z = beyond_view
		run.contacts.check_objects(0.0)
		run._traffic.advance(run, 0.0, 0.0, false)
		road.render_run(run)
		_check(run.objects.is_empty() and run.traffic.is_empty() and road._visible_props.is_empty()
			and road._boss_view._marks.is_empty() and road._traffic._vehicles.is_empty(),
			"Les objets et véhicules sont retirés au-delà de la marge arrière")
	viewport.free()


func check_shoulder_vibration() -> void:
	var road := RoadView.new()
	_tree.root.add_child(road)
	var race := CoopRun.new()
	race.start(41)
	var first := race.players[0]
	road.set_partner(race.players[1], "lagon")
	for edge_index in 2:
		var edge := race.players[edge_index]
		var other := race.players[1 - edge_index]
		var inside_stage: Stage = road._partner_stage if edge_index == 0 else road._stage
		var outside_stage: Stage = road._stage if edge_index == 0 else road._partner_stage
		edge.lane_x = 2.85
		other.lane_x = 0.0
		edge.time = 0.21
		other.time = edge.time
		edge.motion.update_wheel_contact()
		other.motion.update_wheel_contact()
		var contact := edge.shoulder_contact
		_check(contact > 0.0 and other.shoulder_contact == 0.0, "Les deux bus sont de part et d’autre du bord de la chaussée.")
		edge.shoulder_contact = 0.0
		road.render_run(first)
		var calm := inside_stage.coach.transform
		var outside_calm := outside_stage.coach.transform
		var camera_pose: Transform3D = road._stage.camera.transform
		edge.shoulder_contact = contact
		road.render_run(first)
		var vibrating := inside_stage.coach.transform
		_check(not vibrating.is_equal_approx(calm) and not outside_stage.coach.transform.is_equal_approx(outside_calm),
			"Les carrosseries vibrent quand J%d mord sur l’accotement." % (edge_index + 1))
		road.render_run(first)
		_check(inside_stage.coach.transform.is_equal_approx(vibrating), "La vibration se fige avec le temps de course.")
		first.time += 1.0 / 60.0
		race.players[1].time = first.time
		road.render_run(first)
		_check(not inside_stage.coach.transform.is_equal_approx(vibrating)
			and road._stage.camera.transform.is_equal_approx(camera_pose), "La caisse vibre et la caméra reste stable.")
		road.set_reduced_motion(true)
		road.render_run(first)
		_check(inside_stage.coach.transform.is_equal_approx(calm), "Les mouvements réduits coupent la vibration.")
		road.set_reduced_motion(false)
		other.jump_height = 0.75
		road.render_run(first)
		var airborne := inside_stage.coach.transform
		edge.shoulder_contact = 0.0
		road.render_run(first)
		_check(inside_stage.coach.transform.is_equal_approx(airborne), "Le bus en l’air ne vibre pas sur l’accotement.")
		other.jump_height = 0.0
	road.clear_partner()
	var solo := Run.new()
	solo.start(41)
	solo.lane_x = 1.85
	solo.motion.update_wheel_contact()
	road.render_run(solo)
	var solo_first: Transform3D = road._stage.coach.transform
	solo.time += 1.0 / 60.0
	road.render_run(solo)
	_check(solo.shoulder_contact > 0.0 and not road._stage.coach.transform.is_equal_approx(solo_first),
		"Le bus solo vibre quand ses pneus mordent sur l’accotement.")
	road.render_run(solo, true)
	var showroom: Transform3D = road._stage.coach.transform
	solo.time += 1.0 / 60.0
	road.render_run(solo, true)
	_check(road._stage.coach.transform.is_equal_approx(showroom), "La caisse reste stable au garage.")
	road.free()
