extends SceneTree

const Models := preload("landscapes/models.gd")
const Scenery := preload("landscapes/scenery.gd")
const Camera := preload("landscapes/camera.gd")
const Giants := preload("landscapes/giants.gd")

const Run := preload("res://arcade/run.gd")
const Road := preload("res://arcade/road.gd")
const Section := preload("res://view/biomes/road_section.gd")
const Terrain := Section.Terrain
const Grid := Section.TerrainGrid
const CoopRun := preload("res://arcade/coop_run.gd")
const RoadView := preload("res://view/road_view.gd")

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
	_check_stop_bays()
	_check_median()
	_check_transitions()
	_check_stream_banks()
	_check_canyon()
	_check_route(run)
	_check_giant_route()
	_check_first_marker(run)
	await _check_streaming(run)
	_check_shared_sections()
	_check_water_material()

	Models.new(self, _check).check_models()
	Scenery.new(self, _check).check_giant_scenery()
	Camera.new(self, _check).check_giant_camera()
	if errors == 0:
		print("Paysages vérifiés : tracé, génération, bornes, tronçons, géants et caméra.")
	quit(0 if errors == 0 else 1)


func _check_road_shapes() -> void:
	var straights := 0
	var tight_left := 0
	var tight_right := 0
	var s_left := 0
	var s_right := 0
	var double_left := 0
	var double_right := 0
	for section in Road.SECTION_COUNT:
		var center := (section + 0.5) * Road.SECTION_METRES
		var slope := Road.road_slope(center)
		var slope_change := _slope_change(center)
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
		else:
			# Les deux courbes d’un S changent de sens à une trentaine de mètres d’intervalle.
			var first := _slope_change(center - 17.0)
			var second := _slope_change(center + 17.0)
			if first < -0.004 and second > 0.004:
				s_left += 1
			elif first > 0.004 and second < -0.004:
				s_right += 1
			elif absf(slope_change) < 0.0002:
				# Un double virage se redresse au centre puis repart dans le même sens.
				var entry := _slope_change(center - 40.0)
				var exit := _slope_change(center + 40.0)
				if entry < -0.002 and exit < -0.002:
					double_left += 1
				elif entry > 0.002 and exit > 0.002:
					double_right += 1

		for fraction in [-0.5, -0.38, -0.2, -0.16, 0.0, 0.16, 0.2, 0.38, 0.5]:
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
	_check(s_left == 5 and s_right == 5, "Cinq S dans chaque sens, mesuré %d / %d" % [s_left, s_right])
	_check(double_left == 3 and double_right == 3,
		"Trois doubles virages dans chaque sens, mesuré %d / %d" % [double_left, double_right])
	_check(absf(Road.metres_at_z(Road.PERIOD_Z) - 6364.635255) < 0.001,
		"La longueur du cycle reste stable pour les courses sauvegardées.")


func _slope_change(z: float) -> float:
	return Road.road_slope(z + 0.5) - Road.road_slope(z - 0.5)


func _check_natural_shoulders() -> void:
	const INDEX := 5
	var paint := StandardMaterial3D.new()
	for wide: bool in [false, true]:
		var run := Run.new(false, false, wide)
		run.start(27)
		for biome: String in Run.Median.BIOMES:
			run.set_route([biome])
			var section := Section.new()
			section.build(run, INDEX, paint)
			var arrays := section.mesh.surface_get_arrays(0)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			_check(uv.has(Vector2(0, Section.Finish.ASPHALT)) and uv.has(Vector2(0, Section.Finish.MARKING)),
				"Le bitume mouillé et les lignes de voie ont des surfaces distinctes en " + biome)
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


func _check_stop_bays() -> void:
	var z := Road.stop_z(1)
	var index := floori(z / Section.CHUNK)
	for wide: bool in [false, true]:
		for seed_value in [16, 18]:
			var run := Run.new(false, false, wide)
			run.start(seed_value)
			run.set_route(["hills"])
			var side := run.stop_side(1)
			var offset := side * run.stop_lane * Road.LANE_WIDTH
			var section := Section.new()
			section.build(run, index, StandardMaterial3D.new())
			var arrays := section.mesh.surface_get_arrays(0)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var edges := {}
			for i in vertices.size():
				var along := index * Section.CHUNK - vertices[i].z
				var x := vertices[i].x - Road.road_x(along)
				if absf(along - z) < 6.0 and absf(x) > run.road_half_width + 0.1 and uv[i].y == Section.Finish.ASPHALT:
					edges[signf(x)] = absf(x)
			_check(edges.size() == 1 and edges.get(float(side), 0.0) > absf(offset) + 1.4,
				"Le bitume rejoint le quai uniquement du côté desservi")
			_check(Grid.road_height(offset, z, run) == 0.0 and Grid.road_height(-offset, z, run) < 0.0
				and Grid.road_height(offset, z - 30.0, run) < 0.0, "Les roues suivent la desserte et les accotements")
			section.free()


func _check_median() -> void:
	# À pleine ouverture, cette rangée porte aussi les pointillés.
	const Z := 396.0
	const INDEX := 5
	var paint := StandardMaterial3D.new()
	for wide: bool in [false, true]:
		var run := Run.new(false, false, wide)
		run.start(27)
		var section := Section.new()
		section.build(run, INDEX, paint)
		var arrays := section.mesh.surface_get_arrays(0)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var lines := {}
		var bank := {}
		var shoulders := {}
		for i in vertices.size():
			var point := vertices[i]
			if INDEX * Section.CHUNK - point.z != Z:
				continue
			var x := point.x - Road.road_x(Z)
			if uv[i].y == Section.Finish.MARKING:
				var lane := roundi(x / Road.LANE_WIDTH)
				_check(absf(x - lane * Road.LANE_WIDTH) < 0.25, "Le marquage suit chaque branche")
				lines[lane] = true
			elif uv[i].y == Section.Finish.ASPHALT:
				_check(absf(x) >= Road.LANE_WIDTH - 0.001, "Le bitume laisse libre la bande centrale")
			elif absf(absf(x) - Run.Median.HALF_WIDTH) < 0.001 and point.y > 0.1:
				bank[signf(x)] = true
			elif absf(absf(x) - Run.Median.INNER_EDGE) < 0.001 and is_equal_approx(point.y, Section.TerrainGrid.SHOULDER_Y):
				shoulders[signf(x)] = true
		var expected := [-3, -2, -1, 1, 2, 3]
		_check(lines.size() == expected.size() and lines.has_all(expected), "Deux rives et un trait par séparation de voies")
		_check(Grid.road_height(2.75 * Road.LANE_WIDTH, Z, run) == 0.0,
			"Le bitume de la voie extérieure porte les roues")
		_check(is_equal_approx(section.population.grid.drivable_edge(Z), 3.5 * Road.LANE_WIDTH),
			"Les décors laissent la voie extérieure et son accotement dégagés")
		_check(bank.size() == 2 and shoulders.size() == 2, "Terre-plein surélevé entre deux accotements")

		var staged := Section.new()
		staged.begin_build(run, INDEX, paint)
		var planted := false
		for frame in 40:
			if staged.advance_build(1):
				break
			# Lire les poses avant leur envoi au GPU, même en mode sans fenêtre.
			if staged.population and not planted:
				for pose: Transform3D in staged.population._groups.get("meadow_bloom", []):
					var p := pose.origin
					if p.y > 0.0 and absf(p.x - Road.road_x(INDEX * Section.CHUNK - p.z)) < Run.Median.HALF_WIDTH:
						planted = true
						break
		_check(planted, "Les fleurs des Collines poussent sur le terre-plein")
		_check(staged._course == null and staged.mesh.surface_get_arrays(0) == arrays,
			"Le terre-plein conserve son maillage en préparation progressive")
		staged.free()
		section.free()


func _check_stream_banks() -> void:
	for wide: bool in [false, true]:
		var run := Run.new(false, false, wide)
		run.start(27)
		run.set_route(["flowers", "flowers"])
		var grid := Grid.new(run, 4 * Section.CHUNK)
		for bank: int in [-1, 1]:
			for offset: float in [19.0, 27.0, 36.0]:
				var z := Terrain.stream_z(bank * offset, grid.start)
				var lateral := bank * (offset + run.road_half_width - Road.ROAD_HALF_WIDTH)
				_check(grid.is_wet("flowers", Road.road_x(z) + lateral, z), "La rivière traverse les prairies")
				_check(not grid.is_wet("flowers", Road.road_x(z) + bank * run.drivable_half_width, z),
					"La chaussée et l’accotement restent au sec")
				for edge: float in [z - 10.0, z + 10.0]:
					_check(not grid.is_wet("flowers", Road.road_x(edge) + lateral, edge), "Le ruisseau reste entre ses rives")


func _check_transitions() -> void:
	var marker := Road.z_for_lap(2)
	var start := floori(marker / Section.CHUNK) * Section.CHUNK
	for wide: bool in [false, true]:
		var run := Run.new(false, false, wide)
		run.start(27)
		for before: String in Run.BIOMES:
			for after: String in Run.BIOMES:
				run.set_route([before, after])
				var hint := "%s → %s / %d voies" % [before, after, run.lanes.size()]
				var grid := Grid.new(run, start)
				var link := grid.transition
				_check((link == null) == (before == after), hint + " — raccord uniquement au changement de biome")
				if after in ["canyon", "geode"] and before in ["hills", after]:
					_check_entrance(grid, after, hint)
				if not link:
					continue
				_check(link.before == before and link.after == after and link.marker == marker,
					hint + " — le raccord suit la borne physique")
				var left := Terrain.ground_color(before, 12.0, marker - 0.0001, link)
				var right := Terrain.ground_color(after, 12.0, marker + 0.0001, link)
				_check(left.a > 0.4 and right.a > 0.4 and _color_distance(left, right) < 0.001,
					hint + " — même pigment terrestre à la borne")
				if link.connects("bridge"):
					var land := after if before == "bridge" else before
					var z := marker + (7.0 if after == "bridge" else -7.0)
					var sand := Terrain.ground_color("bridge", 25.0, z, link)
					var native := Terrain.surface(land, 25.0, z)
					var beach := Terrain.surface("beach", 25.0, z)
					_check(sand.a > 0.4 and _color_distance(sand, native) <= _color_distance(sand, beach),
						hint + " — la teinte du paysage voisin domine sur le sable du pont")
				for direction: int in [-1, 1]:
					var biome := before if direction == -1 else after
					var end := marker + direction * Terrain.TRANSITION
					_check(Terrain.ground_color(biome, 12.0, end, link) == Terrain.surface(biome, 12.0, end),
						hint + " — palette d’origine au bout du raccord")
					if biome in ["beach", "bridge"]:
						_check_strand(run, marker, direction, biome, hint)
				if link.connects("forest") and link.connects("snow"):
					var direction := 1.0 if before == "snow" else -1.0
					var winter := Terrain.shoulder_color_at(run.drivable_half_width, marker - direction * 24, run)
					var summer := Terrain.shoulder_color_at(run.drivable_half_width, marker + direction * 24, run)
					_check(winter.b > left.b and left.b > summer.b and summer.g > summer.b,
						hint + " — la neige laisse place au vert jusque sur l’accotement")


func _check_entrance(grid: Grid, biome: String, hint: String) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	Section.Population.Landforms.append_bank(surface, grid, Section.CHUNK, biome, [])
	var mesh := surface.commit()
	if not grid.transition:
		_check(mesh.get_surface_count() == 0, hint + " — pas de seconde entrée entre deux tours identiques")
		return
	var sides := {}
	var clear := true
	for point in mesh.get_faces():
		var z := grid.start - point.z
		var x := point.x - Road.road_x(z)
		if z < grid.transition.marker - 0.001 or absf(x) < grid.run.drivable_half_width + 5.0:
			clear = false
		if absf(x) > 120.0 and point.y > 30.0:
			sides[signf(x)] = true
	_check(sides.size() == 2 and clear, hint + " — les deux crêtes encadrent la route derrière la borne")


func _color_distance(a: Color, b: Color) -> float:
	var delta := a - b
	return Vector3(delta.r, delta.g, delta.b).length()


func _check_strand(run: Run, marker: float, direction: int, biome: String, hint: String) -> void:
	for side: int in ([-1, 1] if biome == "bridge" else [1]):
		var offset: float = side * (run.road_half_width + 38.0)
		for distance: float in [6.0, 30.0]:
			var z := marker + direction * distance
			var grid := Grid.new(run, floori(z / Section.CHUNK) * Section.CHUNK)
			var x := Road.road_x(z) + offset
			_check(grid.is_wet(biome, x, z) == (distance == 30.0), hint + " — plage entre la borne et la mer")
			if biome == "bridge":
				_check(is_equal_approx(grid.water_height(biome, z), Terrain.WATER_LEVELS.bridge + Terrain.GROUND_Y),
					hint + " — mer horizontale sous le tablier")


func _check_canyon() -> void:
	var canyon := Section.Population.Canyon
	for wide: bool in [false, true]:
		var run := Run.new(false, false, wide)
		run.start(62)
		run.set_route(["canyon", "canyon"])
		var plot := Section.Population.new()
		var marker := Road.z_for_lap(2)
		var index := floori(marker / Section.CHUNK)
		plot.begin_build(run, index, Grid.new(run, index * Section.CHUNK))
		var creek := canyon.Creek.new(plot)
		for local in range(0, Section.CHUNK, Grid.STEP):
			var z := plot.start + local
			var wall := canyon._section(plot, local, 1, INF, creek)
			if absf(z - marker) <= 5.0:
				_check(wall[0].x - Road.road_x(marker) > run.drivable_half_width + 5.25
					and wall[canyon.RIM].y > 12.0, "Le Canyon se poursuit en laissant le panneau dégagé")
		plot.free()
		_check_creek(run)
	for side: int in [-1, 1]:
		var narrow := INF
		var wide := 0.0
		var openings := 0
		for z in range(0, 2000, Grid.STEP):
			if canyon.branch(z, side, Terrain.lap_at(z)) > 0.0:
				openings += Grid.STEP
			var width := canyon.width_at(z, side)
			narrow = minf(narrow, width)
			wide = maxf(wide, width)
		_check(openings > 40 and openings < 100, "Une gorge secondaire de chaque côté en deux tours")
		_check(narrow >= 5.0 and narrow < 5.5 and wide > 9.5 and wide <= 10.0,
			"La paroi latérale oscille entre 5 et 10 m du bitume")


func _check_creek(run: Run) -> void:
	var canyon := Section.Population.Canyon
	for lap in range(1, 11):
		var start := floori((Road.z_for_lap(lap) + 360) / Section.CHUNK) * Section.CHUNK
		var plot := {"run": run, "start": start, "CHUNK": Section.CHUNK}
		var creek := canyon.Creek.new(plot)
		_check(creek.end - creek.start >= 100 and creek.end - creek.start <= 250,
			"Le ruisseau du Canyon serpente sur 100 à 250 m")
		var seam := (floori(float(creek.start) / Section.CHUNK) + 1) * Section.CHUNK
		plot.start = seam - Section.CHUNK
		var near := creek._bank(plot, seam)
		plot.start = seam
		var next := canyon.Creek.new(plot)
		var far := next._bank(plot, seam)
		_check(creek.start == next.start and creek.end == next.end and creek.side == next.side,
			"Le ruisseau reste sur la même rive entre deux tronçons")
		for i in near.size():
			_check(near[i] == far[i] + Vector3.FORWARD * Section.CHUNK, "Raccord des deux berges")
		for z in range(creek.start, creek.end, creek.STEP):
			var bank := creek._bank(plot, z)
			var inner := bank[2] if creek.side > 0 else bank[4]
			_check(absf(inner.x - Road.road_x(z)) > run.drivable_half_width,
				"Le ruisseau reste hors de l’accotement")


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
	var frame := section.sign.get_child(0) as MeshInstance3D
	_check(section.sign.get_child_count() == 3 and frame.mesh.get_surface_count() == 1
		and frame.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() == 6 * 36,
		"Les six pièces du panneau partagent une surface et les deux inscriptions restent séparées.")
	var staged := Section.new()
	staged.begin_build(run, sign_chunk, paint)
	_check(not staged.advance_build(2) and staged.mesh == null, "La première tranche de relief reste hors scène")
	var complete := false
	for step in 32:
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
	# Préparer les rencontres en roulant à portée minimale, sans passer par les crédits.
	road.set_detail(0)
	for marker: int in Giants.GIANT_NODES:
		var expected: String = Giants.GIANT_NODES[marker]
		var chunk := floori(Run.Giants.center_z(marker) / Section.CHUNK)
		run.road_z = (chunk - RoadView.CHUNKS_AHEAD[0] - 1) * Section.CHUNK
		road.render_run(run)
		for frame in 25:
			await process_frame
			run.road_z += Run.ROCKET_SPEED / 3.6 / 30.0
			road.render_run(run)
		_check(road._next_index == chunk and road._next_ready
			and road._next_section.population.find_child(expected, true, false) != null,
			"%s prêt avant le passage en fusée à 30 images/s" % expected)
	run.set_route(["hills", "bridge"])
	run.road_z = Road.z_for_lap(2)
	road.render_run(run)
	var boundary := floori(run.road_z / Section.CHUNK)
	var entered: Section = road._chunks[boundary]
	_check(entered.sign != null and entered.population != null and entered.mesh != null,
		"Un changement de parcours en cours de préparation fournit immédiatement la borne et le sol")
	road.free()
	_check_opening_sections()
	await _check_prepared_opening()


func _check_shared_sections() -> void:
	var race := CoopRun.new()
	race.start(27)
	var first := race.players[0]
	var second := race.players[1]
	first.road_z = 880.0
	second.road_z = first.road_z
	var road := RoadView.new()
	root.add_child(road)
	road.render_run(first)
	var visible := road._chunks.duplicate()
	var ahead := road._next_section
	first.health = 0.0
	first.end_run()
	race.step(1.0 / 60.0, [Vector4.ZERO, Vector4.ZERO])
	road.render_run(race.camera_run())
	_check(race.camera_run() == second and road._chunks == visible and road._next_section == ahead,
		"Le relais au premier quai garde les tronçons visibles et celui en préparation.")
	for section: Section in road._chunks.values():
		_check(section.population.run == second and section.population.grid.run == second,
			"Les habitants et le terrain suivent le pilote survivant.")
	_check(ahead._course == second and ahead._grid.run == second, "La construction reprend avec le survivant.")
	second.set_route(["hills", "city"])
	road.render_run(second)
	_check(road._chunks[12] != visible[12], "Une nouvelle route coop invalide même un tronçon de même biome.")
	road.free()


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
	var entrance := road._opening_section(race, 4)
	race.set_route(["hills"])
	_check(entrance != null and road._opening_section(race, 4) == null and road._opening_section(race, 0) == hills,
		"Un itinéraire imposé dans les Collines réutilise le départ mais écarte l’entrée du terre-plein")
	race.set_route(["forest"])
	road.render_run(race)
	_check(road._chunks[0] != hills and not hills.visible and hills.population.run == null,
		"Un autre paysage masque les Collines conservées et libère l’ancienne course")
	race.start(23)
	road.render_run(race)
	_check(road._chunks[0] == hills and hills.visible, "Rejouer réutilise les Collines à nouveau")
	road.free()


func _check_prepared_opening() -> void:
	var road := RoadView.new()
	root.add_child(road)
	var run := Run.new()
	run.start(27)
	await road.prepare_opening(run)
	var rear: Section = road._opening_chunks.get(RoadView.INTRO_REAR_CHUNK)
	_check(rear != null and not rear.visible and rear.population != null,
		"Le tronçon arrière est prêt avant la première image du garage")
	run.start(91, true)
	road.render_run(run)
	_check(rear != null and road._chunks.get(RoadView.INTRO_REAR_CHUNK) == rear and rear.visible,
		"Un départ immédiat réutilise le tronçon arrière sans le reconstruire")
	var wall := Section.Population.mesh_for("dry_wall")
	_check(Section.Population._wall_arrays == wall.surface_get_arrays(0),
		"Les murets suivent la route sans déformer le modèle commun")
	road.free()


func _check_water_material() -> void:
	var road := RoadView.new()
	root.add_child(road)
	var run := Run.new()
	run.start(122)
	run.set_route(["beach", "caldera", "geode", "salines", "harbor"])
	var paint := road._road_paint
	var profiles := {}
	for lap in range(2, 6):
		run.road_z = Road.z_for_lap(lap) - 15.0
		road.render_run(run)
		_check(paint == road._stage.daylight.water_paint and paint.get_shader_parameter("water_pattern") != null
			and paint.get_shader_parameter("oil_brush") != null, "Le matériau de la route reçoit le ciel et les textures")
		var seen := {}
		for section: Section in road._chunks.values():
			var arrays := section.mesh.surface_get_arrays(0)
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
			for i in colors.size():
				if colors[i].a < 0.4:
					seen[roundi(uv[i].x)] = true
			_check(section.get_active_material(0) == paint, "Les tronçons partagent la même instance de matériau")
		_check(seen.size() >= 2, "Les deux eaux gardent leurs réglages au raccord du tour %d" % lap)
		profiles.merge(seen)
	for id in 6:
		_check(profiles.has(id), "Le matériau commun reçoit le profil d’eau %d" % id)
	# Les eaux sans reflet propre gardent le profil historique de la Plage.
	var samples := {"flowers": 324.0, "mesa": 108.0, "desert": 180.0, "bridge": 320.0}
	for biome in samples:
		run.set_route([biome])
		var section := Section.new()
		section.build(run, floori(samples[biome] / Section.CHUNK), paint)
		var data := section.mesh.surface_get_arrays(0)
		var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
		var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
		var found := false
		for i in colors.size():
			if colors[i].a < 0.4:
				found = true
				_check(uv[i].x == Terrain.Water.COAST, "Profil littoral dans " + biome)
		_check(found and section.get_active_material(0) == paint, "Eau de la Plage dans " + biome)
		section.free()
	_check_scenery_water(paint)
	road.free()


func _scenery_water_faces(section: Section, profile: int) -> PackedVector3Array:
	var water := section.population.get_node_or_null("EauDuDécor") as MeshInstance3D
	_check(water != null and water.get_active_material(0) == section.get_active_material(0),
		"Le décor et le sol utilisent la même instance de matériau d’eau")
	if not water:
		return PackedVector3Array()
	var arrays := water.mesh.surface_get_arrays(0)
	var pigments: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var profiles: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var valid := not pigments.is_empty()
	for i in pigments.size():
		if absf(pigments[i].a - Terrain.WATER_PIGMENT) > 0.005 or normals[i].y < 0.999 or profiles[i].x != profile:
			valid = false
			break
	_check(valid, "Pigment, normale et profil %d sur toute la nappe" % profile)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var faces := PackedVector3Array()
	for i in arrays[Mesh.ARRAY_INDEX]:
		faces.append(vertices[i])
	return faces


func _check_scenery_water(paint: ShaderMaterial) -> void:
	var run := Run.new(false, false)
	run.start(62)
	# Placer les quatre meubles sur un tronçon sec sans dépendre du tirage des emplacements.
	run.set_route(["hills"])
	var section := Section.new()
	section.begin_build(run, 0, paint)
	while not section.population:
		section.advance_build()
	var pose := Transform3D(Basis(Vector3.UP, 0.89).scaled(Vector3.ONE * 1.45), Vector3(-16, 0.28, -10))
	var expected := PackedVector3Array()
	var basins := {
		"villageFountain": [Vector3(0, 0.42, 0), Vector3(1.51, 0.42, 0)],
		"village_well": [Vector3(0, 0.14, 0), Vector3(0.83, 0.14, 0)],
		"villageLavoir": [Vector3(0, 0.971, 0.11), Vector3(2.17, 0.971, 1.09)],
		"cityFountain": [Vector3(3.0, 0.4495, 0), Vector3(0.58, 1.211, 0)],
	}
	for key in basins:
		section.population.add_pose(key, pose)
		for point: Vector3 in basins[key]:
			expected.append(pose * point)
		pose.origin.z -= 12.0
	while not section.advance_build(1, 1):
		pass
	var faces := _scenery_water_faces(section, Terrain.Water.BASIN)
	_check(faces.size() == 3 * (10 + 8 + 4 + 24 + 12), "Les cinq nappes couvrent exactement leurs bassins")
	for point in expected:
		var found := false
		for vertex in faces:
			if vertex.distance_to(point) < 0.001:
				found = true
				break
		_check(found, "Les niveaux et les bords de l’eau suivent la pose du mobilier")
	section.free()

	run.set_route(["canyon"])
	var creek := Section.Population.Canyon.Creek.new({"run": run, "start": 0, "CHUNK": Section.CHUNK})
	var seam := floori(float(creek.start) / Section.CHUNK) + 1
	for index: int in [seam - 1, seam]:
		section = Section.new()
		section.build(run, index, paint)
		var bank := creek._bank(section.population, seam * Section.CHUNK)
		var stream := _scenery_water_faces(section, Terrain.Water.CREEK)
		_check(stream.has(bank[2]) and stream.has(bank[3]) and stream.has(bank[4]),
			"Le ruisseau joint les deux berges à la couture des tronçons")
		section.free()


func _check_giant_route() -> void:
	var run := Run.new()
	run.start(11)
	for entry: Dictionary in Run.Giants.ALL:
		_check(entry.biome in Run.BIOMES and RoadView.GiantScenery.BY_ID.has(entry.id),
			"Chaque géant possède un paysage et un décor")
	_check(Run.BIOMES.size() == Run.Giants.ALL.size(), "Les catalogues grandissent par duos")
	for marker in range(1, 6 + Run.Giants.INTERVAL * Run.Giants.ALL.size()):
		var giant := run.giant_for_lap(marker)
		_check((not giant.is_empty()) == (marker % 10 == 5), "Cadence des géants au tour %d" % marker)
		if not giant.is_empty():
			_check(run.biome_for_lap(marker) == giant.biome, "Paysage du géant au tour %d" % marker)
			_check(absf(Road.progress_at(Run.Giants.center_z(marker)) - (marker - 0.5)) < 1e-8,
				"Le géant se trouve à 500 m de la borne")
	const ORDER := ["ram", "cat", "stag", "turtle", "fennec", "hermit_crab", "whale", "moth", "rabbit", "hen", "butterfly", "salamander", "bat", "flamingo", "elephant", "octopus"]
	for i in 2 * ORDER.size():
		var marker := 5 + 10 * i
		_check(run.giant_for_lap(marker).get("id") == ORDER[i % ORDER.size()],
			"Ordre des géants au tour %d" % marker)
	run.set_route(["forest", "city", "snow", "beach", "bridge"])
	_check(run.giant_for_lap(5).is_empty() and run.biome_for_lap(5) == "bridge", "Le benchmark conserve son pont")
	run.start_level_test(4, 17)
	_check(run.biome == "hills" and run.giant_for_lap(5).id == "ram", "Le bélier veille sur les Collines du tour 5")
	run.start_level_test(14, 17)
	_check(run.biome == "village" and run.giant_for_lap(15).id == "cat", "Le chat veille sur le Village du tour 15")
	run.start_level_test(24, 17)
	_check(run.biome == "forest" and run.giant_for_lap(25).id == "stag", "Le cerf veille sur la Forêt du tour 25")
	run.start_level_test(34, 17)
	_check(run.biome == "mesa" and run.giant_for_lap(35).id == "turtle", "La Tortue veille sur la Mésa du tour 35")
	run.start_level_test(44, 17)
	_check(run.biome == "desert" and run.giant_for_lap(45).id == "fennec", "Le Fennec veille sur le Désert du tour 45")
	run.start_level_test(54, 17)
	_check(run.biome == "beach" and run.giant_for_lap(55).id == "hermit_crab", "Le Bernard-l’ermite veille sur la Plage du tour 55")
	run.start_level_test(64, 17)
	_check(run.biome == "bridge" and run.giant_for_lap(65).id == "whale", "La Baleine franchit le Pont au tour 65")
	run.start_level_test(74, 17)
	_check(run.biome == "city" and run.giant_for_lap(75).id == "moth", "Le Papillon se pose en Grande ville au tour 75")
	run.start_level_test(73, 17)
	var tower := Section.new()
	tower.begin_build(run, floori(Run.Giants.center_z(75) / Section.CHUNK), StandardMaterial3D.new())
	run.encounters._infractions = Run.MICHU_INFRACTIONS
	run.encounters.schedule_michu(74)
	_check(run.biome_for_lap(75) == "city" and run.giant_for_lap(75).is_empty() and not tower.matches_route(run),
		"L’annonce de Michu remplace la tour du Papillon même quand le paysage reste la ville.")
	tower.free()
	run.start_level_test(84, 17)
	_check(run.biome == "snow" and run.giant_for_lap(85).id == "rabbit", "Le Lapin veille sur la Neige au tour 85")
	run.start_level_test(94, 17)
	_check(run.biome == "flowers" and run.giant_for_lap(95).id == "hen", "La Poule veille sur les Prairies fleuries au tour 95")
	run.start_level_test(104, 17)
	_check(run.biome == "canyon" and run.giant_for_lap(105).id == "butterfly", "Le Papillon attend dans le Canyon au tour 105")
	_check(not run.start_giant_debug("inconnu", 42) and run.course_seed == 17, "Un identifiant invalide ne relance pas le tour")
	var coop := CoopRun.new()
	coop.start(11)
	# Le taxi a retenu le tour 10 pendant deux kilomètres supplémentaires.
	coop.players[0].route._held_lap_markers = PackedInt32Array([11, 12])
	for player in coop.players:
		_check(player.giant_for_lap(15).is_empty() and player.giant_for_lap(17) == Run.Giants.for_level(15)
			and player.biome_for_lap(17) == "village",
			"Les deux pilotes retrouvent le Chat du Village après la prolongation du boss")
		_check(player.giant_for_lap(25).is_empty() and player.giant_for_lap(27) == Run.Giants.for_level(25)
			and player.biome_for_lap(27) == "forest",
			"Les deux pilotes retrouvent le Cerf de la Forêt après la prolongation du boss")
		_check(player.giant_for_lap(35).is_empty() and player.giant_for_lap(37) == Run.Giants.for_level(35)
			and player.biome_for_lap(37) == "mesa",
			"Les deux pilotes retrouvent la Tortue de la Mésa après la prolongation du boss")
		_check(player.giant_for_lap(45).is_empty() and player.giant_for_lap(47) == Run.Giants.for_level(45)
			and player.biome_for_lap(47) == "desert",
			"Les deux pilotes retrouvent le Fennec du Désert après la prolongation du boss")
		_check(player.giant_for_lap(55).is_empty() and player.giant_for_lap(57) == Run.Giants.for_level(55)
			and player.biome_for_lap(57) == "beach",
			"Les deux pilotes retrouvent le Bernard-l’ermite après la prolongation du boss")
		_check(player.giant_for_lap(65).is_empty() and player.giant_for_lap(67) == Run.Giants.for_level(65)
			and player.biome_for_lap(67) == "bridge",
			"Les deux pilotes retrouvent la Baleine du Pont après la prolongation du boss")
		_check(player.giant_for_lap(75).is_empty() and player.giant_for_lap(77) == Run.Giants.for_level(75)
			and player.biome_for_lap(77) == "city",
			"Les deux pilotes retrouvent le Papillon après la prolongation du boss")
		_check(player.giant_for_lap(85).is_empty() and player.giant_for_lap(87) == Run.Giants.for_level(85)
			and player.biome_for_lap(87) == "snow", "Le Lapin reste au bon endroit après la prolongation du boss")
		_check(player.giant_for_lap(95).is_empty() and player.giant_for_lap(97) == Run.Giants.for_level(95)
			and player.biome_for_lap(97) == "flowers", "La Poule reste au bon endroit après la prolongation du boss")
		_check(player.giant_for_lap(105).is_empty() and player.giant_for_lap(107) == Run.Giants.for_level(105)
			and player.biome_for_lap(107) == "canyon", "Le Papillon du Canyon suit la prolongation du boss")
