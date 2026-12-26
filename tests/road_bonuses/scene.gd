extends "fixture.gd"

const Snowplow := preload("res://view/snowplow.gd")
const Scene := preload("res://arcade.tscn")


func check_scene() -> void:
	var scene := Scene.instantiate()
	scene.storage_dir = "user://test-road-bonuses"
	_tree.root.add_child(scene)
	scene.set_physics_process(false)
	scene.screen = scene.Screen.DRIVING
	scene._show_drive()
	var run: Run = scene.run
	run.event_happened.disconnect(scene._on_event)
	run.start(27)
	run.objects.clear()
	run.spawns._next_road_item_z = INF
	run._traffic._next_spawn = INF
	_collect(run, "bumper")
	_collect(run, "spring")
	var road := scene.get_node("Road")
	road.render_run(run)
	scene._refresh_hud(run, 0.0)
	_check(scene.get_node("%Life")._bumper == 1.0 and "Pare-choc" in scene.get_node("%Life").tooltip_text,
		"Le pare-choc est affiché à côté des trois cœurs")
	_check(scene.get_node("%Effect").text == "Ressort prêt", "Le HUD indique la charge du ressort")
	var barrier := _place(run, "barrier", 12.0)
	_collect(run, "snowflake")
	_check(run.release_spell(), "Le flocon est disponible en course")
	road.render_run(run)
	_check(road._snowplow.visible and road._visible_props.has(barrier.id), "Le camion et l’obstacle à projeter sont rendus ensemble")
	var initial_truck_z: float = run.road_z - road._snowplow.position.z
	run.step(0.2, 0.0, false)
	road.render_run(run)
	var truck_z: float = run.road_z - road._snowplow.position.z
	_check(is_equal_approx(Run.Road.metres_at_z(truck_z) - Run.Road.metres_at_z(initial_truck_z), 10.0),
		"Le camion parcourt 10 m en 0,2 s")
	run.step(0.1, 0.0, false)
	road.render_run(run)
	_check(road._visible_props.has(barrier.id) and road._visible_props[barrier.id].position.y > 0.0,
		"La vue met en l’air l’objet dégagé par le chasse-neige")
	var snowplow: Snowplow = road._snowplow
	var truck := snowplow._truck
	var beacon: SpotLight3D = truck._beacons.front() if truck._beacons.size() == 2 else null
	var initial_beacon_angle := beacon.rotation.y if beacon else 0.0
	for frame in 6:
		run.step(0.2, 0.0, false)
	road.render_run(run)
	var before_takeoff := snowplow.position
	_check_snowplow_model(truck)
	_check(snowplow.visible and beacon != null and beacon.light_energy > 0.0
		and not is_equal_approx(beacon.rotation.y, initial_beacon_angle), "Les deux projecteurs du chasse-neige tournent en course")
	road.set_reduced_motion(true)
	road.render_run(run)
	for part in truck._wheels + truck._rotors + truck._domes:
		_check(part.basis.is_equal_approx(Basis.IDENTITY), "Les animations réduites figent " + part.name)
	road.set_reduced_motion(false)
	for frame in 3:
		run.step(0.2, 0.0, false)
	road.render_run(run)
	_check(snowplow.visible and snowplow.position.y > before_takeoff.y and snowplow.position.z < before_takeoff.z,
		"Le chasse-neige continue vers l’avant et s’élève après les 80 m")
	run.road_z = run.snowplow.end_z + 1.0
	for frame in 3:
		run.step(0.2, 0.0, false)
	road.render_run(run)
	_check(snowplow.visible and not run.snowplow.is_empty(), "Dépasser la zone dégagée laisse le chasse-neige finir son vol")
	for frame in 3:
		run.step(0.2, 0.0, false)
	road.render_run(run)
	_check(not snowplow.visible and run.snowplow.is_empty(), "Le chasse-neige est retiré après son envol")
	run.start(27)
	_collect(run, "rocket")
	_check(run.release_spell(), "Fusée déclenchée pour le HUD")
	_collect(run, "shock_absorber")
	scene._refresh_hud(run, 0.0)
	var status: String = scene.get_node("%Effect").text
	_check(status.begins_with("Fusée · ") and "Amortisseur · " in status,
		"Le HUD affiche les distances restantes de la fusée et de l’amortisseur")
	run.start(27)
	_collect(run, "ramp")
	scene._refresh_hud(run, 0.0)
	_check(run.can_spin and "Salto" in scene.get_node("%Effect").text,
		"Le HUD propose les figures dès le décollage à la vitesse de départ")
	run.step(FRAME, 0.0, false, -1.0)
	scene._refresh_hud(run, 0.0)
	_check(run.spin_axis == Vector3.RIGHT and scene.get_node("%Effect").text == "Salto arrière · +58 pts",
		"Le salto à 70 km/h rapporte les points annoncés en vol")
	_tree.root.remove_child(scene)
	scene.free()


func _check_snowplow_model(truck: Snowplow.Model) -> void:
	_check(truck.is_visible_in_tree() and truck._wheels.size() == 6 and truck._rotors.size() == 2
		and truck._domes.size() == 4, "Le Flocon reprend le modèle articulé du boss du tour 20")
	var hinge := truck.find_child("Charniere", true, false) as Node3D
	_check(hinge != null and is_equal_approx(hinge.global_position.distance_to(truck.global_position), Snowplow.BLADE_LEAD)
		and is_equal_approx(hinge.global_basis.x.length() * Run.Road.ROAD_HALF_WIDTH, Run.LANE_WIDTH),
		"La lame conserve son avance et sa largeur de deux voies")
	var badge := truck.find_child("Insigne • flocon du Valhalla", true, false) as Node3D
	_check(badge != null and is_equal_approx(badge.global_basis.x.length(), badge.global_basis.y.length()),
		"Le flocon du hayon reste rond sur la caisse étroite")
	for rotor in truck._rotors:
		_check(is_equal_approx(rotor.global_basis.x.length(), rotor.global_basis.z.length())
			and not is_zero_approx(rotor.rotation.y), "Les pales tournent dans une turbine circulaire")
