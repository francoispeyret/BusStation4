extends SceneTree
const Run = preload("res://arcade/run.gd")
const Road = preload("res://arcade/road.gd")
const Section = preload("res://view/biomes/road_section.gd")
const RoadView = preload("res://view/road_view.gd")

var errors := 0

func _check(condition: bool, message: String) -> void:
	if not condition:
		errors += 1
		if errors < 9:
			printerr(message)

func _initialize() -> void:
	var run := Run.new(true, false)
	_check_route(run)
	_check_first_marker(run)
	_check_junction_progression()
	await _check_streaming(run)
	if errors == 0:
		print("Paysages vérifiés : génération, bornes, embranchements, préparation et réutilisation des tronçons.")
	quit(0 if errors == 0 else 1)

func _check_route(run: Run) -> void:
	var second_biomes := {}
	for index in 128:
		run.start(1640531527 * index)
		_check(run.biome_for_lap(1) == "hills", "Le premier tour commence dans les Collines")
		second_biomes[run.biome_for_lap(2)] = true
	_check(not second_biomes.has("hills") and second_biomes.size() == Run.BIOMES.size() - 1,
		"Tous les autres paysages restent accessibles au deuxième tour")
	var spectator := Run.new(true, false)
	run.start(19)
	spectator.start(19)
	var eighth := spectator.biome_for_lap(8)
	for tick in 5400:
		for model: Run in [run, spectator]:
			model.traffic.clear()
			for object in model.objects:
				object.passed = true
			model.step(1.0 / 64.0, 0.0, false)
	_check(run.objects == spectator.objects, "Anticiper les paysages conserve les vagues d’obstacles")
	_check(run.biome == spectator.biome and run.biome_for_lap(8) == eighth,
		"L’ordre des lectures conserve le tirage des paysages")
	for lap in [2, 3, 4, 8, 100]:
		var marker := Road.z_for_lap(lap)
		_check(Road.lap_at_z(marker - 0.001) == lap - 1, "Avant la borne du tour %d" % lap)
		_check(Road.lap_at_z(marker) == lap, "À la borne du tour %d" % lap)

func _check_first_marker(run: Run) -> void:
	# Conduire effectivement jusqu'à la première borne. Le panneau et ses deux
	# décors doivent être prêts avant le franchissement.
	run.start(27)
	var destination := run.biome_for_lap(2)
	_check(destination != "hills", "Le deuxième paysage doit différer du premier")
	var marker := Road.z_for_lap(2)
	var sign_chunk := floori(marker / Section.CHUNK)
	var section := Section.new()
	var paint := StandardMaterial3D.new()
	section.build(run, sign_chunk, paint)
	_check(section.get_node_or_null("Tour2") != null, "Panneau du deuxième tour")
	var staged := Section.new()
	staged.begin_build(run, sign_chunk, paint)
	_check(not staged.advance_build(2) and staged.mesh == null, "La première tranche de relief reste hors scène")
	var complete := false
	for frame in 32:
		if staged.advance_build(2):
			complete = true
			break
	_check(complete and staged.get_node_or_null("Tour2") != null, "Borne et décor prêts après la préparation progressive")
	if complete:
		_check(staged.mesh.surface_get_arrays(0) == section.mesh.surface_get_arrays(0), "Maillage identique après découpage par image")
		_check(staged.population._animated.size() == section.population._animated.size(), "Même population sur la section préparée")
	staged.free()
	for tick in 16000:
		run.traffic.clear()
		for prop in run.objects: prop.passed = true
		run.step(1.0 / 60.0, 0, false)
		if run.road_z >= marker: break
	_check(run.lap == 2 and run.biome == destination, "Tour 2 et paysage au franchissement en course")
	section.free()

func _check_junction_progression() -> void:
	const SEED := 27
	const STEP := 1.0 / 60.0
	var run := Run.new(false, false)
	run.start_level_test(3, SEED)
	_check(is_equal_approx(run.traffic_multiplier(), 1.0), "Le trafic garde sa densité avant quatre tours terminés")
	run.road_z = Road.z_for_lap(5) - 0.1
	run.world_heading = atan(run.road_slope_at(run.road_z))
	run.step(STEP, 0.0, false)
	_check(run.lap == 5 and is_equal_approx(run.traffic_multiplier(), 1.05),
		"La quatrième borne augmente la densité du trafic de 5 %")
	for lap: int in [8, 9, 10, 16, 17, 18]:
		var expected := lap in [9, 17]
		_check((run.biome_for_lap(lap) == Road.JUNCTION_BIOME) == expected, "Embranchement prévu au tour %d : %s" % [lap, expected])
	var branch_multiplier := 1.0
	for lap: int in [9, 17]:
		var direction := -1 if lap == 9 else 1
		var start_z := Road.z_for_lap(lap)
		run.road_z = start_z
		run._update_lap()
		var expected_before := pow(1.05, floori((lap - 1) / 4.0)) * branch_multiplier
		_check(run.junction_choice(lap) == 0 and is_equal_approx(run.traffic_multiplier(), expected_before),
			"L’embranchement ne change pas le trafic avant le choix")
		run.road_z = start_z + Road.JUNCTION_DECISION - 0.1
		run.lane_x = float(direction)
		run.world_heading = atan(run.road_slope_at(run.road_z))
		run.step(STEP, 0.0, false)
		branch_multiplier *= 0.9 if direction < 0 else 1.1
		_check(run.junction_choice(lap) == direction, "Le bus emprunte le côté choisi au tour %d" % lap)
		var branch_z := start_z + 0.5 * (Road.JUNCTION_START + Road.JUNCTION_END)
		_check(signf(run.road_center_at(branch_z) - Road.road_x(branch_z)) == float(direction),
			"Le tracé suit la branche choisie au tour %d" % lap)
		for i in 6:
			run.step(STEP, 0.0, false)
		_check(is_equal_approx(run.traffic_multiplier(), pow(1.05, floori((lap - 1) / 4.0)) * branch_multiplier),
			"Les variations de densité se cumulent et chaque choix s’applique une fois")
	run.start_level_test(79, SEED)
	_check(run.lap == 80 and is_equal_approx(run.traffic_multiplier(), pow(1.05, 19.0)) and run.junction_choice(17) == 0,
		"Level Test applique la difficulté du tour demandé et réinitialise les embranchements")
	const BOSS_JUNCTION_LAP := Run.SPIDER_BOSS_LAP + 1
	var boss_run := Run.new()
	boss_run.start_level_test(Run.SPIDER_BOSS_LAP, SEED)
	_check(boss_run.biome == Road.JUNCTION_BIOME, "Un parcours libre propose l’embranchement du tour 41")
	boss_run.start_level_test(Run.SPIDER_BOSS_LAP - 1, SEED)
	var boss_biome := boss_run.boss.biome
	_check(boss_run.biome_for_lap(BOSS_JUNCTION_LAP) == boss_biome, "Le biome du boss reste présent pendant le combat")
	boss_run.road_z = Road.z_for_lap(BOSS_JUNCTION_LAP)
	boss_run._update_lap()
	boss_run._finish_boss_outro()
	_check(boss_run.biome_for_lap(BOSS_JUNCTION_LAP) == boss_biome
		and boss_run.biome_for_lap(BOSS_JUNCTION_LAP + 1) == Road.JUNCTION_BIOME,
		"Un combat qui couvre l’embranchement le reporte au premier tour libre")


func _check_streaming(run: Run) -> void:
	await process_frame
	var road := RoadView.new()
	root.add_child(road)
	run.start(0)
	run.objects.clear()
	road.render_run(run)
	var index := road._next_index
	var ahead := road._next_section
	# Au plafond de 300 km/h, avec seulement 30 images/s, on dispose de 25 images
	# avant d'avoir besoin du tronçon suivant de 72 m.
	for frame in 25:
		await process_frame
		run.road_z += Run.ROCKET_SPEED / 3.6 / 30.0
		road.render_run(run)
	_check(road._next_ready and not ahead.visible, "Tronçon prêt avant le passage en fusée")
	run.road_z = Section.CHUNK
	road.render_run(run)
	_check(road._chunks.get(index) == ahead and ahead.visible, "La route affiche le tronçon déjà préparé")
	run.set_route(["hills", "bridge"])
	road.set_detail(0)
	run.road_z = Road.z_for_lap(2)
	road.render_run(run)
	var boundary := floori(run.road_z / Section.CHUNK)
	var entered: Section = road._chunks[boundary]
	_check(entered.sign != null and entered.population != null and entered.mesh != null,
		"Un changement de parcours en cours de préparation fournit immédiatement la borne et le sol")
	road.free()
	_check_opening_sections()

func _check_opening_sections() -> void:
	var road := RoadView.new()
	root.add_child(road)
	var garage := Run.new()
	garage.start(27)
	road.render_run(garage, true)
	var hills: Section = road._chunks[0]

	var race := Run.new()
	race.start(91, true)
	# Le départ doit fonctionner même avant la fin de la préparation au garage.
	road.render_run(race)
	_check(road._chunks[0] == hills and hills.population.run == race,
		"Le départ réutilise les Collines du garage et anime leurs habitants avec la nouvelle course")
	var rear: Section = road._chunks.get(-2)
	_check(rear != null and rear.population != null, "Le décor de la caméra arrière est complet au premier départ")
	race.set_route(["forest"])
	road.render_run(race)
	_check(road._chunks[0] != hills and not hills.visible and hills.population.run == null,
		"Un autre paysage masque les Collines conservées et libère l’ancienne course")
	race.start(23)
	road.render_run(race)
	_check(road._chunks[0] == hills and hills.visible, "Rejouer réutilise les Collines à nouveau")
	road.free()
