extends "../support/check_group.gd"

const Run := preload("res://arcade/run.gd")
const CoopRun := preload("res://arcade/coop_run.gd")
const Props := preload("res://view/road_props.gd")
const RoadView := preload("res://view/road_view.gd")
const Stage := preload("res://view/coach_stage.gd")


func check_spells() -> void:
	_test_spell_pickup()
	_test_roof_spells()
	_test_balloon_flight()
	_test_projectile_reuse()
	_test_coop_snowplow()


func check_pickups() -> void:
	_test_pickup_emission()
	_test_coop_pickup_effects()


func _test_spell_pickup() -> void:
	var stage := Stage.new()
	stage.partner_view = true
	stage.set_coach("lagon")
	_tree.root.add_child(stage)
	var run := Run.new()
	run.start(23)
	run.objects.clear()
	run.traffic.clear()
	run.spawns._next_road_item_z = INF
	run._traffic._next_spawn = INF
	stage.render_run(run)
	var stack := stage._spell_stack
	var ring := stack._bases[0].material_override as ShaderMaterial
	_check(not stack.visible, "Les socles disparaissent quand le bus ne porte aucun pouvoir.")
	run.spawns.add_object(run.lane_x, 0.2, "snowflake")
	run.step(1.0 / 60.0, 0.0, false)
	stage.render_run(run)
	_check_roof_slots(stage, run)
	_check(run.spell_queue == ["snowflake"] and is_zero_approx(ring.get_shader_parameter("fill")),
		"Le premier ramassage révèle le premier socle et commence à éclairer son anneau.")
	run.time += 0.16
	stage.render_run(run)
	var filling: float = ring.get_shader_parameter("fill")
	_check(filling > 0.0 and filling < 1.0, "L’anneau s’éclaire progressivement.")
	stage.render_run(run)
	_check(is_equal_approx(filling, ring.get_shader_parameter("fill")), "Le remplissage suit le temps de course.")
	stage.reduced_motion = true
	run.spell_queue.append_array(["alien", "balloon"])
	stage.render_run(run)
	_check_roof_slots(stage, run)
	_check(is_equal_approx(ring.get_shader_parameter("fill"), 1.0),
		"Le socle s’allume immédiatement en animations réduites.")
	stage.free()


func _test_roof_spells() -> void:
	var stage := Stage.new()
	stage.partner_view = true
	stage.reduced_motion = true
	_tree.root.add_child(stage)
	var run := Run.new(false, false)
	run.start(23, false, 0.0, Run.LIGHT_NOON_SECONDS, {"capacity": 2, "direct": 1})
	stage.render_run(run)
	var stack := stage._spell_stack
	var slots: Array = stage.model.get("spellSlots", [])
	_check(slots.size() == 3 and not stack.visible, "L’Alpin démarre sans socle visible.")
	if slots.size() != 3:
		stage.free()
		return
	_check(stage._coach_parts[0].mesh.get_aabb().end.y < slots[0].y,
		"Le maillage de l’Alpin ne porte aucun socle permanent.")
	for kind: String in ["alien", "snowflake", "balloon"]:
		_check(run.store_spell(kind), "Mise en réserve du sort %s." % kind)
		stage.render_run(run)
		_check_roof_slots(stage, run)
	_check(run.release_spell(1), "Lancement direct du flocon.")
	run.time += Run.SNOWPLOW_SECONDS * 0.5
	stage.render_run(run)
	var ring := stack._bases[0].material_override as ShaderMaterial
	_check(stack._icons[0].mesh == Props.ROAD_ITEMS.spell_icon("alien")
		and stack._icons[1].mesh == Props.ROAD_ITEMS.spell_icon("balloon") and not stack._bases[2].visible
		and is_equal_approx(ring.get_shader_parameter("fill"), 1.0),
		"Le flocon lancé disparaît du toit sans éteindre l’anneau de l’OVNI.")
	# Rejouer trois lancements, puis attendre la fin de chaque décalage.
	run.store_spell("jump")
	stage.render_run(run)
	stage.reduced_motion = false
	while not run.spell_queue.is_empty():
		run.spell_queue.pop_front()
		run.spell_completed += 1
		stage.render_run(run)
		run.time += Stage.SpellStack.SHIFT_SECONDS * 0.5
		stage.render_run(run)
		_check_roof_slots(stage, run, true)
		if run.spell_queue.size() == 2:
			_check(stack._bases[1].position.z - stack._bases[0].position.z > slots[0].z - slots[1].z,
				"Le premier socle prend de l’avance pour laisser les deux sorts lisibles.")
		run.time += Stage.SpellStack.SHIFT_SECONDS
		stage.render_run(run)
		_check_roof_slots(stage, run)
	# Ramasser un pouvoir à l’instant où un autre expire ne doit pas superposer les socles.
	run.store_spell("alien")
	run.store_spell("balloon")
	stage.render_run(run)
	run.spell_queue.pop_front()
	run.spell_completed += 1
	run.store_spell("snowflake")
	stage.render_run(run)
	_check_roof_slots(stage, run)
	for model: Dictionary in Stage.MODELS.get_meta("fleet"):
		stage.set_coach(model.id)
		run.start(23)
		stage.render_run(run)
		_check_roof_slots(stage, run)
		for kind: String in ["alien", "snowflake", "balloon"]:
			_check(run.store_spell(kind), "%s — ramassage de %s." % [model.id, kind])
			stage.render_run(run)
			_check_roof_slots(stage, run)
		if stage.trailer_body:
			# Le virage déplace le dernier socle, les deux autres restent sur la motrice.
			run.world_heading += 0.26
			stage.render_run(run)
			_check(not is_zero_approx(stage._hinge.rotation.y), "La remorque de La Mue pivote.")
			_check_roof_slots(stage, run)
		run.spell_queue.pop_front()
		run.spell_completed += 1
		stage.render_run(run)
		run.time += Stage.SpellStack.SHIFT_SECONDS * 0.5
		stage.render_run(run)
		_check_roof_slots(stage, run, true)
	stage.free()


func _check_roof_slots(stage: Stage, run: Run, shifting := false) -> void:
	var stack := stage._spell_stack
	for i in Run.MAX_SPELL_CAPACITY:
		var occupied := i < run.spell_queue.size()
		var base := stack._bases[i]
		var icon := stack._icons[i]
		_check(icon.is_visible_in_tree() == occupied
			and base.is_visible_in_tree() == occupied, "Chaque pouvoir a son socle et chaque place vide disparaît.")
		if not occupied:
			continue
		var centre := icon.transform * icon.mesh.get_aabb().get_center()
		var bounds := base.transform * base.mesh.get_aabb()
		_check(icon.mesh == Props.ROAD_ITEMS.spell_icon(run.spell_queue[i]) and centre.y > bounds.end.y
			and Vector2(centre.x, centre.z).is_equal_approx(Vector2(base.position.x, base.position.z)),
			"Le pouvoir %d reste centré sur son socle pendant le décalage." % (i + 1))
		var slot: Dictionary = stage.model.spellSlots[i]
		if shifting:
			var previous: Dictionary = stage.model.spellSlots[i + 1]
			_check(-slot.z < base.position.z and base.position.z < -previous.z,
				"Le socle avance avec son sort entre deux positions de la galerie.")
			if previous.has("lift"):
				_check(bounds.end.y > maxf(slot.y, previous.y),
					"%s — le socle franchit les accessoires du toit." % stage.coach_id)
		else:
			var size := Vector3(2 * slot.radius, Stage.SpellStack.BASE_HEIGHT, 2 * slot.radius)
			var body := stage.trailer_body if i == 2 and stage.trailer_body else stage.coach
			var expected := body.to_global(Vector3(slot.x, slot.y, -slot.z))
			_check(bounds.size.is_equal_approx(size)
				and stack.to_global(Vector3(base.position.x, bounds.end.y, base.position.z)).distance_to(expected) < 0.0001,
				"%s — position et dimensions du socle %d sur le toit." % [stage.coach_id, i + 1])


func _test_balloon_flight() -> void:
	var race := CoopRun.new()
	race.start(27)
	var driver := race.players[0]
	var partner := race.players[1]
	driver.objects.clear()
	driver.traffic.clear()
	driver.spawns._next_road_item_z = INF
	driver._traffic._next_spawn = INF
	var road := RoadView.new()
	_tree.root.add_child(road)
	road.set_detail(0)
	road.set_partner(partner, "licorne")
	var stage := road._partner_stage
	var fx := stage._balloon_fx
	var neutral: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
	partner.spell_queue.append("balloon")
	road.render_run(driver)
	_check(not fx.visible, "Le ballon en réserve attend son activation.")
	race.step(0.1, neutral, 2)
	road.render_run(driver)
	var growing := fx._balloons.visible_instance_count
	for tick in 6:
		race.step(0.1, neutral)
	road.render_run(driver)
	_check(fx.is_visible_in_tree() and not road._stage._balloon_fx.visible and growing > 0 and growing < 7
		and fx._balloons.visible_instance_count == 7 and fx._strings.visible_instance_count == 7,
		"Les ballons apparaissent un à un et restent attachés au toit de J2 seul.")
	_check(road._stage.camera.is_position_in_frustum(road._partner_label.global_position)
		and road._partner_label.global_position.y > fx.global_position.y + 3.3,
		"Le repère de J2 reste visible au-dessus des ballons.")
	for remaining in range(6, 0, -1):
		for tick in 4:
			race.step(0.1, neutral)
		road.render_run(driver)
		_check(fx._balloons.visible_instance_count == remaining and fx._strings.visible_instance_count == remaining
			and fx._fragments.visible_instance_count == fx.FRAGMENTS and partner.jump_height == Run.BALLOON_HEIGHT,
			"Le bus garde son altitude à %.1f s de vol (%d/7 ballons)." % [partner.balloon_elapsed, remaining])
	road.set_reduced_motion(true)
	road.render_run(driver)
	_check(fx._balloons.visible_instance_count == 1 and fx._strings.visible_instance_count == 1
		and fx._fragments.visible_instance_count == 0,
		"En animations réduites, le dernier ballon reste visible sans confettis.")
	road.set_reduced_motion(false)
	for tick in roundi((Run.BALLOON_BURST_AT - partner.balloon_elapsed) / 0.1):
		race.step(0.1, neutral)
	race.step(0.05, neutral)
	road.render_run(driver)
	_check(fx._balloons.visible_instance_count == 0 and fx._strings.visible_instance_count == 0
		and fx._fragments.visible_instance_count == fx.FRAGMENTS and partner.jump_height < Run.BALLOON_HEIGHT,
		"Le dernier ballon éclate au début de la chute.")
	road.set_reduced_motion(true)
	road.render_run(driver)
	_check(fx._fragments.visible_instance_count == 0, "Les animations réduites masquent les confettis.")
	road.set_reduced_motion(false)
	race.step(0.2, neutral)
	race.step(Run.BALLOON_TOUCHDOWN - partner.balloon_elapsed, neutral)
	road.render_run(driver)
	_check(not fx.visible and stage.coach.scale.y < 0.9 and is_zero_approx(partner.jump_height),
		"La suspension se comprime au premier contact avec la route.")
	race.step(0.1, neutral)
	_check(partner.jump_height > 0.5, "Le bus rebondit une fois après la chute.")
	race.step(0.11, neutral)
	road.render_run(driver)
	_check(partner.jump_height == 0.0 and stage.coach.scale == Vector3.ONE and not fx.visible,
		"À la fin du pouvoir le bus a retrouvé son assiette et ses dimensions.")
	road.free()


func _test_projectile_reuse() -> void:
	var race := CoopRun.new()
	race.start(27)
	var road := RoadView.new()
	_tree.root.add_child(road)
	var spells := road._attack_spells
	var first := spells._eagles[0]
	var second := spells._eagles[1]
	var camera := road._stage.camera
	for player in race.players:
		player.store_spell(Run.AttackSpell.EAGLE)
		_check(player.release_spell(), "Lancement simultané des deux aigles")
		player.attack_spell.age = 0.03
	var driver := race.camera_run()
	spells.render_run(driver, camera, false, false)
	_check(first != second and first.visible and second.visible and first.get_node("LeftWing").rotation.z != 0.0,
		"Les deux aigles ont chacun leur pose")
	spells.render_run(driver, camera, false, true)
	_check(first.get_node("LeftWing").rotation.z == 0.0, "Les animations réduites remettent les ailes à plat")
	for player in race.players:
		player.spells.clear()
	spells.render_run(driver, camera, false, false)
	_check(not first.visible and not second.visible, "Les projectiles sont rangés à la fin du vol")
	driver.store_spell(Run.AttackSpell.EAGLE)
	driver.release_spell()
	spells.render_run(driver, camera, false, false)
	_check(first.visible and not second.visible and first == spells._eagles[0], "Le lancement suivant réutilise le premier aigle")

	for player in race.players:
		player.spells.clear()
		player.attack_spells.assign([Run.AttackSpell.new(Run.Surfer.BALL, player)])
		player.attack_spell.advance(driver, player, 0.1)
	spells.render_run(driver, camera, false, false)
	var ball := spells._balls[0] as MeshInstance3D
	var other := spells._balls[1] as MeshInstance3D
	_check(ball.visible and other.visible and not first.visible and not second.visible
		and ball.mesh == spells.SurferBall.projectile() and other.mesh == ball.mesh
		and ball.position.x < other.position.x, "Chaque pilote lance son ballon de plage dans sa voie.")
	var spinning := ball.transform
	spells.render_run(driver, camera, false, true)
	_check(ball.position.is_equal_approx(spinning.origin) and not ball.basis.is_equal_approx(spinning.basis),
		"Les animations réduites conservent le rebond sans faire tourner le ballon.")
	driver.spells.clear()
	spells.render_run(driver, camera, false, false)
	_check(not ball.visible and other.visible, "Le ballon de J2 reste visible après la fin du tir de J1.")
	spells.render_run(driver, camera, true, false)
	_check(not other.visible, "Les ballons en vol sont masqués au garage.")
	road.free()


func _test_coop_snowplow() -> void:
	var race := CoopRun.new()
	var road := RoadView.new()
	_tree.root.add_child(road)
	road.set_detail(0)
	var commands: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
	for player in 2:
		race.start(27)
		var driver := race.camera_run()
		var partner := race.players[1]
		partner.depth_offset = 8.0
		partner.road_z = partner._road_z_at_course(driver.course_z())
		road.set_partner(partner, "lagon")
		var collector := race.players[player]
		var offset := collector.road_z - driver.road_z
		var flake := {"id": -1, "type": "snowflake", "z": offset + 0.1, "lane": collector.lane_x, "passed": false}
		var cone := {"id": -2, "type": "cone", "z": offset + 14.0, "lane": collector.lane_x - 0.5, "passed": false}
		driver.objects.assign([flake, cone])
		driver.spawns._next_road_item_z = INF
		driver._traffic._next_spawn = INF
		var car := driver._traffic.add_vehicle("car", 1, collector.lane_x + 0.5, offset + 17.0)
		car.speed = 0.0
		race.step(1.0 / 60.0, commands)
		var label := "Flocon déclenché par J%d" % (player + 1)
		_check(collector.spell_queue == ["snowflake"] and collector.snowplow.is_empty(),
			"Le flocon attend dans la file du joueur qui le ramasse.")
		_check(collector.release_spell(), label)
		_check(race.camera_run() == driver and not collector.snowplow.is_empty(), label + " avec la même caméra")
		road.render_run(driver)
		var truck := road._snowplow
		_check(truck.visible and road._visible_props.has(cone.id) and road._traffic._vehicles.has(car.id),
			label + " rend le camion, le cône et la voiture à déblayer")
		var start := Run.Road.metres_at_z(driver.road_z - truck.position.z)
		var lane := collector.lane_x
		for frame in 3:
			race.step(0.2, commands)
		road.render_run(driver)
		var z := driver.road_z - truck.position.z
		_check(truck.visible and is_equal_approx(Run.Road.metres_at_z(z) - start, 30.0),
			label + " fait avancer le camion de 30 m dans le repère commun")
		_check(is_equal_approx(truck.position.x, Run.road_x(z) + lane * Run.LANE_WIDTH)
			and is_equal_approx(truck.basis.x.length() * Run.Road.ROAD_HALF_WIDTH, Run.LANE_WIDTH),
			label + " centre la lame de deux voies sur le lanceur même sur une route à cinq voies")
		var cone_node: MeshInstance3D = road._visible_props.get(cone.id)
		var car_node: MeshInstance3D = road._traffic._vehicles.get(car.id)
		_check(cone_node != null and cone_node.position.y > 0.0 and car_node != null and car_node.position.y > 0.0,
			label + " projette les objets et le trafic après le passage de la lame")
	road.free()


func _test_pickup_emission() -> void:
	var props := Props.new()
	var boost := props.make_prop("boost")
	var repair := props.make_prop("repair")
	var boost_paint: ShaderMaterial = boost.get_active_material(0)
	var repair_paint: ShaderMaterial = repair.get_active_material(0)
	for night: float in [0.0, 0.5, 1.0, 0.0]:
		props.set_night(night)
		_check(boost_paint.get_shader_parameter(&"emission_strength") == 1.0,
			"L’éclair reste émissif pendant tout le cycle jour-nuit")
		_check(repair_paint.get_shader_parameter(&"emission_strength") == night,
			"La trousse conserve son émission nocturne")
	boost.free()
	repair.free()


func _test_coop_pickup_effects() -> void:
	var race := CoopRun.new()
	var road := RoadView.new()
	_tree.root.add_child(road)
	road.set_detail(0)
	var commands: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
	var frame := 1.0 / 60.0
	for kind: String in Run.LOOT_WEIGHTS:
		race.start(27)
		var driver := race.camera_run()
		var partner := race.players[1]
		partner.depth_offset = Run.MAX_DEPTH_OFFSET if kind == "alien" else 10.0
		partner.road_z = partner._road_z_at_course(driver.course_z())
		if kind == "alien":
			driver.lane_x = -2.0
			partner.lane_x = 2.0
		road.set_partner(partner, "lagon")
		var pickup := {"id": -1, "type": kind, "z": partner.road_z - driver.road_z + 0.1,
			"lane": partner.lane_x, "passed": false}
		driver.objects.assign([pickup])
		driver.spawns._next_road_item_z = INF
		driver._traffic._next_spawn = INF
		road.render_run(driver)
		var prop: MeshInstance3D = road._visible_props.get(pickup.id)
		_check(prop != null and prop.mesh != null, "Le modèle de %s est rendu avant le ramassage" % kind)
		race.step(frame, commands)
		if kind == "alien":
			_check(partner.release_spell(), "J2 lance le transport avec sa commande de pouvoir")
			var ship := road._alien_view
			for ride_phase: String in ["lift", "drop"]:
				for tick in 250:
					var reached_phase: bool = driver.alien_ride.get("phase") == ride_phase
					if reached_phase and driver.jump_height >= 2.0 and driver.jump_height <= 4.5 \
							and driver.alien_ride.get("beam", 0.0) > 0.5:
						break
					race.step(0.2 if ride_phase == "drop" and not reached_phase else frame, commands)
				road.render_run(driver)
				var driver_target := ship._tractor._column.position
				var partner_target := ship._partner_tractor._column.position
				var driver_ground := ship._tractor._pad.position
				var partner_ground := ship._partner_tractor._pad.position
				_check(driver.alien_ride.get("phase") == ride_phase and ship._bonus_ship.visible
					and ship._tractor.visible and ship._partner_tractor.visible
					and is_equal_approx(driver_target.x, road._stage.coach.position.x)
					and is_equal_approx(partner_target.x, road._partner_stage.coach.position.x)
					and is_equal_approx(driver_target.z, 0.0)
					and is_equal_approx(partner_target.z, driver.road_z - partner.road_z)
					and is_equal_approx(driver_ground.z, driver_target.z)
					and is_equal_approx(partner_ground.z, partner_target.z)
					and is_equal_approx(driver_target.y - driver_ground.y,
						driver.jump_height + ship.TRACTOR_BODY_FRACTION * road._stage.model.height)
					and is_equal_approx(partner_target.y - partner_ground.y,
						partner.jump_height + ship.TRACTOR_BODY_FRACTION * road._partner_stage.model.height),
					"La soucoupe vise la caisse de chaque bus pendant %s et garde les motifs au sol" % ride_phase)
			road.render_run(driver, true)
			_check(not ship._tractor.visible and not ship._partner_tractor.visible,
				"Les deux rayons disparaissent en revenant au garage")
			continue
		if kind == "rocket":
			_check(partner.release_spell(), "J2 lance la fusée")
		road.render_run(driver)
		var effects := road._partner_effects
		var stage := road._partner_stage
		_check(not road._visible_props.has(pickup.id), "%s disparaît après le ramassage de J2" % kind)
		if kind != "rocket":
			var ring_kind := "repairHalo" if kind in ["repair", "shield", "bumper", "shock_absorber"] else "boostHalo"
			var rings: Array = effects._parts.get(ring_kind, [])
			_check(not rings.is_empty() and rings[0].visible
				and is_equal_approx(rings[0].global_position.z, stage.coach.global_position.z),
				"L’anneau de %s suit J2 dans la profondeur" % kind)
		match kind:
			"boost":
				_check(effects._sparks.visible, "Le turbo émet des étincelles derrière J2")
			"rocket":
				_check(effects._motor.visible and effects._plume.visible, "La fusée et sa flamme se montent sur J2")
			"spring":
				_check(partner.spring_ready and not is_equal_approx(stage.coach.scale.y, 1.0),
					"Le ressort prêt anime la suspension de J2")
			"shock_absorber":
				_check(is_equal_approx(stage.coach.scale.y, 0.66), "L’amortisseur abaisse la suspension de J2")
			"ghost":
				_check(is_equal_approx(stage.opacity, 0.50), "Le fantôme rend le bus de J2 translucide")
			"shield":
				var shield := effects._shield
				_check(shield._panel.visible, "Le bouclier se déploie devant J2")
				driver.objects.append({"id": -2, "type": "barrier", "z": partner.road_z - driver.road_z + 0.1,
					"lane": partner.lane_x, "passed": false})
				race.step(frame, commands)
				road.render_run(driver)
				_check(not shield._panel.visible and shield._burst.visible
					and absf(shield._burst.global_position.z - stage.coach.global_position.z) < 4.0,
					"Le bouclier se brise devant J2, à sa profondeur dans la scène")
	road.free()
