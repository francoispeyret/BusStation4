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
	_check_road_shapes()
	_check_natural_shoulders()
	_check_route(run)
	_check_first_marker(run)
	await _check_streaming(run)
	if errors == 0:
		print("Paysages vérifiés : tracé, génération, bornes, préparation progressive et réutilisation des tronçons.")
	quit(0 if errors == 0 else 1)


func _check_road_shapes() -> void:
	var straights := 0
	var tight_left := 0
	var tight_right := 0
	for section in Road.SECTION_COUNT:
		var center := (section + 0.5) * Road.SECTION_METRES
		var slope := Road.road_slope(center)
		var slope_change := Road.road_slope(center + 0.5) - Road.road_slope(center - 0.5)
		if absf(slope_change) < 1e-9:
			straights += 1
			var span := Road.SECTION_METRES * 0.4
			var from_z := center - span * 0.5
			var to_z := center + span * 0.5
			_check(is_equal_approx(Road.road_slope(from_z), slope)
				and is_equal_approx(Road.road_slope(to_z), slope)
				and is_equal_approx(Road.road_x(to_z) - Road.road_x(from_z), span * slope),
				"Ligne droite sur plus de 40 m sur la portion %d" % section)
		elif slope_change < -0.007:
			tight_left += 1
		elif slope_change > 0.007:
			tight_right += 1

		for fraction in [-0.5, -0.2, 0.0, 0.2, 0.5]:
			var z: float = center + fraction * Road.SECTION_METRES
			var measured_slope := (Road.road_x(z + 0.01) - Road.road_x(z - 0.01)) / 0.02
			_check(absf(Road.road_slope(z) - measured_slope) < 1e-6,
				"Pente continue au point %.2f" % z)
			var previous_cycle := z - Road.PERIOD_Z
			var metres := Road.metres_at_z(previous_cycle)
			_check(absf(Road.z_at_distance(metres) - previous_cycle) < 1e-8,
				"Distance inversible au point %.2f" % previous_cycle)
	_check(straights == 9 and tight_left == 3 and tight_right == 3,
		"Le tracé contient 15 %% de droites et 10 %% de virages serrés : %d droites, %d à gauche, %d à droite"
		% [straights, tight_left, tight_right])


func _check_natural_shoulders() -> void:
	const INDEX := 5
	var paint := StandardMaterial3D.new()
	for wide: bool in [false, true]:
		var run := Run.new(false, false, wide)
		run.start(27)
		for biome: String in ["hills", "forest", "mesa", "desert", "beach", "snow"]:
			run.set_route([biome])
			var section := Section.new()
			section.build(run, INDEX, paint)
			var arrays := section.mesh.surface_get_arrays(0)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var kind := 12.0 if biome == "snow" else 11.0
			var sides := {}
			for i in vertices.size():
				var z := INDEX * Section.CHUNK - vertices[i].z
				var offset := vertices[i].x - Road.road_x(z)
				var fraction := (absf(offset) - run.road_half_width) / Road.LANE_WIDTH
				if fraction <= 0.001 or fraction >= 0.999:
					continue
				# Chaque sommet de l'accotement doit porter le fondu, sans bande superposée.
				if uv[i].distance_to(Vector2(fraction, kind)) > 0.001:
					sides.clear()
					break
				sides[signf(offset)] = true
			_check(sides.size() == 2, "%s / %d voies : fondu du terrain sur les deux accotements" % [biome, run.lanes.size()])
			section.free()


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
	var cancelled := Section.new()
	cancelled.begin_build(run, sign_chunk, paint)
	for i in 40:
		if cancelled.advance_build(1, 1) or (cancelled.population and cancelled.population._placing):
			break
	_check(cancelled.population != null and cancelled.population._placing, "Le placement des accessoires peut être suspendu")
	var old_population: WeakRef = weakref(cancelled.population)
	cancelled.free()
	_check(old_population.get_ref() == null, "Un changement de parcours libère le placement en attente")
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
