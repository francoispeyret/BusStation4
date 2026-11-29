extends SceneTree
const Run = preload("res://arcade/run.gd")
const Road = preload("res://arcade/road.gd")
const Terrain = preload("res://view/biomes/terrain.gd")
const Population = preload("res://view/biomes/population.gd")
const Section = preload("res://view/biomes/road_section.gd")
const RoadView = preload("res://view/road_view.gd")

var errors := 0

func _check(condition: bool, message: String) -> void:
	if not condition:
		errors += 1
		if errors < 9:
			printerr(message)

func _initialize() -> void:
	var output := []
	var code := OS.execute("node", [ProjectSettings.globalize_path("res://tests/landscape_oracle.cjs")], output, true)
	if code != 0:
		printerr("Oracle de paysages indisponible. ", output)
		quit(1)
		return
	var data: Dictionary = JSON.parse_string("".join(output))
	var run := Run.new(true, false)
	run.start(27)
	run.set_route(data.ids)
	for p in data.profile:
		var actual := Terrain.biome_at(p.z, run)
		_check(actual == p.biome, "Destination à %.2f m" % p.z)
		_check(absf(Terrain.height_at(p.offset, p.z, run) - p.height) < 0.00001, "Relief à %.2f m" % p.z)
		_check(Terrain.surface(actual, p.offset, p.z) == Color(p.surface), "Sol à %.2f m" % p.z)
		_check(Terrain.shoulder_color_at(p.offset, p.z, run) == Color(p.shoulder), "Accotement à %.2f m" % p.z)
		_check(absf(Terrain.skyline_scale(p.z, run) - p.skyline) < 0.00001, "Horizon à %.2f m" % p.z)
	for group in data.inhabitants:
		var population := Population.new()
		population.build(run, int(group.index))
		population.animate(5.2)
		var actors := population._animated
		# BS4 réserve le bord de route aux voyageurs de l’arrêt.
		var references: Array = group.actors.filter(func(actor: Dictionary):
			return not Population.near_bus_stop(actor.anchorX, actor.anchorZ))
		_check(actors.size() == references.size(), "Nombre d’habitants, section %s" % group.index)
		for i in mini(actors.size(), references.size()):
			var expected: Array = references[i].pose
			var pos := actors[i].position
			var delta := Vector3(pos.x - expected[0], pos.y - expected[1], group.index * Population.CHUNK - pos.z - expected[2])
			_check(delta.length() < 0.0001, "Habitant section %s, index %d, delta %s" % [group.index, i, delta])
		population.free()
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
	await _check_streaming(run)
	print("%d paysages, %d échantillons de terrain, %d sections animées, %d écarts." % [data.ids.size(), data.profile.size(), data.inhabitants.size(), errors])
	quit(0 if errors == 0 else 1)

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
