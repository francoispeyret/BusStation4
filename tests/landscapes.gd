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
	await _check_streaming(run)
	if errors == 0:
		print("Paysages vérifiés : génération, bornes, préparation progressive et réutilisation des tronçons.")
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
