extends SceneTree
const Run = preload("res://arcade/run.gd")
const Road = preload("res://arcade/road.gd")
const Section = preload("res://view/biomes/road_section.gd")
const CoopRun := preload("res://arcade/coop_run.gd")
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
	_check_giant_route()
	_check_first_marker(run)
	await _check_streaming(run)
	_check_ram_model()
	_check_cat_model()
	_check_giant_scenery()
	_check_giant_camera()
	if errors == 0:
		print("Paysages vérifiés : tracé, génération, bornes, tronçons, géants et caméra.")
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
	# Préparer les rencontres en roulant à portée minimale, sans passer par les crédits.
	road.set_detail(0)
	for marker: int in [5, 15]:
		var expected := "Bélier" if marker == 5 else "Chat"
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


func _check_giant_route() -> void:
	var run := Run.new()
	run.start(11)
	for entry: Dictionary in Run.Giants.ALL:
		_check(entry.biome in Run.BIOMES and RoadView.GiantScenery.BY_ID.has(entry.id),
			"Chaque géant possède un paysage et un décor")
	for marker in range(1, 106):
		var giant := run.giant_for_lap(marker)
		_check((not giant.is_empty()) == (marker % 10 == 5), "Cadence des géants au tour %d" % marker)
		if not giant.is_empty():
			_check(run.biome_for_lap(marker) == giant.biome, "Paysage du géant au tour %d" % marker)
			_check(absf(Road.progress_at(Run.Giants.center_z(marker)) - (marker - 0.5)) < 1e-8,
				"Le géant se trouve à 500 m de la borne")
	_check(run.giant_for_lap(5).id == "ram" and run.giant_for_lap(15).id == "cat"
		and run.giant_for_lap(25).id == "ram" and run.giant_for_lap(35).id == "cat",
		"Le Bélier et le Chat alternent à partir du tour 5")
	run.set_route(["forest", "city", "snow", "beach", "bridge"])
	_check(run.giant_for_lap(5).is_empty() and run.biome_for_lap(5) == "bridge", "Le benchmark conserve son pont")
	run.start_level_test(4, 17)
	_check(run.biome == "hills" and run.giant_for_lap(5).id == "ram", "Le bélier veille sur les Collines du tour 5")
	run.start_level_test(14, 17)
	_check(run.biome == "village" and run.giant_for_lap(15).id == "cat", "Le chat veille sur le Village du tour 15")
	_check(not run.start_giant_debug("inconnu", 42) and run.course_seed == 17, "Un identifiant invalide ne relance pas le tour")
	var coop := CoopRun.new()
	coop.start(11)
	# Le taxi a retenu le tour 10 pendant deux kilomètres supplémentaires.
	coop.players[0]._held_lap_markers = PackedInt32Array([11, 12])
	for player in coop.players:
		_check(player.giant_for_lap(15).is_empty() and player.giant_for_lap(17) == Run.Giants.for_level(15)
			and player.biome_for_lap(17) == "village",
			"Les deux pilotes retrouvent le Chat du Village après la prolongation du boss")


func _check_facets(mesh: Mesh, title: String) -> void:
	# Les trois sommets de chaque triangle partagent la normale de la face au repos.
	var arrays := mesh.surface_get_arrays(0)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var flat := not indices.is_empty()
	for i in range(0, indices.size(), 3):
		var normal := normals[indices[i]]
		if not normal.is_equal_approx(normals[indices[i + 1]]) or not normal.is_equal_approx(normals[indices[i + 2]]):
			flat = false
			break
	_check(flat, title + " conserve ses facettes low poly")


func _check_cat_model() -> void:
	const Square := preload("res://view/giants/clock_square.gd")
	var cat := preload("res://view/giants/cat.gd").new()
	var rig := cat._rig
	var body := rig.get_node("Body") as MeshInstance3D
	_check_facets(body.mesh, "Le chat")
	# La première patte touche le bord du cadran, les trois autres le rampant.
	var clock := Square.DIAL + Vector3.BACK * 0.30 - Vector3.UP * Square.RIDGE
	var nearest := INF
	var supports := [INF, INF, INF]
	var ears := [false, false]
	var tail := false
	for point: Vector3 in body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if point.x < -18.0:
			var radius := Vector2(point.x - clock.x, point.y - clock.y).length()
			nearest = minf(nearest, Vector2(radius - 2.45, point.z - clock.z).length())
		elif point.y > 8.6 and point.x < 1.0:
			ears[int(point.x > -4.0)] = true
		elif point.y < -7.0 and point.z > 8.0:
			tail = true
		else:
			var foot := -1
			if point.x < 0.0 and point.z > 7.5:
				foot = 0
			elif point.x > 7.0 and point.x < 9.5 and point.z > 2.5:
				foot = 1
			elif point.x > 11.0 and point.x < 14.0 and point.z > 3.5:
				foot = 2
			if foot >= 0:
				var fall := (Square.RIDGE - Square.EAVES) * (point.z + 1.5) / 9.5
				supports[foot] = minf(supports[foot], point.y + fall)
	_check(nearest < 0.15 and ears[0] and ears[1] and tail,
		"Patte au cadran, deux oreilles dressées et queue pendante")
	for gap: float in supports:
		_check(gap > -0.3 and gap < 0.06, "Les trois autres pattes reposent sur les tuiles")
	var chest := rig.find_bone("Chest")
	var tip := rig.find_bone("Tail")
	var head := rig.find_bone("Head")
	var foreleg := rig.find_bone("Foreleg")
	var paw := rig.find_bone("Paw")
	cat.sample(0.0, false)
	var down := rig.get_bone_pose(head)
	var whiskers := cat.get_node("Moustaches") as MeshInstance3D
	var reach := rig.get_bone_pose(foreleg) * rig.get_bone_pose(paw)
	var rest := rig.get_bone_pose(chest)
	var still := rig.get_bone_pose(tip)
	cat.sample(2.0, false)
	_check(rig.get_bone_pose(chest) != rest and rig.get_bone_pose(tip) != still,
		"Le chat respire et remue la queue")
	var bent := rig.get_bone_pose(foreleg) * rig.get_bone_pose(paw)
	_check(rig.get_bone_parent(paw) == foreleg and bent.origin.x > reach.origin.x + 1.5
		and bent.origin.y > reach.origin.y + 1.0 and rig.get_bone_pose_rotation(paw).get_angle() > 0.65,
		"Le chat soulève l’avant-bras et replie le poignet vers le museau")
	cat.sample(4.5, false)
	_check((rig.get_bone_pose(foreleg) * rig.get_bone_pose(paw)).is_equal_approx(reach), "La patte revient au bord du cadran")
	cat.sample(3.1, false)
	var up := rig.get_bone_pose(head)
	var muzzle := up * down.affine_inverse()
	var nose := Vector3(-7.12, 0.17, 7.18)
	_check(absf(rig.get_bone_pose_rotation(head).get_angle() - 0.16) < 0.001,
		"La tête du chat s’incline de 0,16 radian au maximum")
	_check((muzzle * nose).y > nose.y + 1.7 and whiskers.transform.is_equal_approx(muzzle),
		"Le chat relève la tête et les moustaches suivent le museau")
	for t: float in [5.0, 5.9, 6.8, 7.2]:
		cat.sample(t, false)
		_check(rig.get_bone_pose(head).is_equal_approx(down) and whiskers.transform.is_equal_approx(Transform3D.IDENTITY)
			and (rig.get_bone_pose(foreleg) * rig.get_bone_pose(paw)).is_equal_approx(reach),
			"Le chat retrouve sa pose initiale et garde la patte tendue pendant la pause")
	cat.sample(10.3, false)
	_check(rig.get_bone_pose(head).is_equal_approx(up), "Le chat relève la tête au cycle suivant")
	cat.sample(3.1, true)
	_check(rig.get_bone_pose(head).is_equal_approx(down) and whiskers.transform.is_equal_approx(Transform3D.IDENTITY)
		and rig.get_bone_pose(chest) == rest and rig.get_bone_pose(tip) == still
		and (rig.get_bone_pose(foreleg) * rig.get_bone_pose(paw)).is_equal_approx(reach),
		"Les animations réduites immobilisent le chat")
	cat.free()


func _check_ram_model() -> void:
	var ram := preload("res://view/giants/ram.gd").new()
	var rig := ram._rig
	var body := rig.get_node("Body") as MeshInstance3D
	var mesh := body.mesh
	_check_facets(mesh, "Le bélier")
	# Sous le ventre, compter les composantes du maillage en réunissant
	# les sommets de même position séparés par les coutures de la texture.
	var faces := mesh.get_faces()
	var edges := {}
	for i in range(0, faces.size(), 3):
		for j in 3:
			var a := faces[i + j]
			var b := faces[i + (j + 1) % 3]
			if a.y < 4.0 and b.y < 4.0:
				if not edges.has(a):
					edges[a] = []
				if not edges.has(b):
					edges[b] = []
				edges[a].append(b)
				edges[b].append(a)
	var feet := 0
	while not edges.is_empty():
		var pending: Array[Vector3] = [edges.keys()[0]]
		var bottom := INF
		while not pending.is_empty():
			var point: Vector3 = pending.pop_back()
			if edges.has(point):
				bottom = minf(bottom, point.y)
				pending.append_array(edges[point])
				edges.erase(point)
		_check(absf(bottom) < 0.01, "Chaque sabot touche le sol")
		feet += 1
	_check(feet == 4, "Le bélier possède exactement quatre pattes")
	var head := rig.find_bone("Head")
	var fleece := rig.find_bone("Fleece")
	var rest := rig.get_bone_pose(fleece)
	var wind := ram.get_node("Cou/Souffle") as MeshInstance3D
	ram.sample(4.0, false)
	_check(rig.get_bone_pose(head).is_equal_approx(ram.get_node("Cou").transform) and wind.visible,
		"Le souffle suit la tête du bélier")
	_check(not rig.get_bone_pose(fleece).is_equal_approx(rest), "La toison accompagne la respiration")
	ram.sample(4.0, true)
	_check(not wind.visible, "Les animations réduites masquent le souffle")
	ram.free()


func _check_giant_scenery() -> void:
	var paint := StandardMaterial3D.new()
	for wide: bool in [false, true]:
		var run := Run.new(true, true, wide)
		run.start(27)
		for marker: int in [5, 15, 25, 35, 45]:
			var giant := run.giant_for_lap(marker)
			if giant.id not in ["ram", "cat"]:
				continue
			var center := Run.Giants.center_z(marker)
			var chunk := floori(center / Section.CHUNK)
			var actors := 0
			var mills := 0
			for index in range(chunk - 1, chunk + 2):
				var section := Section.new()
				section.begin_build(run, index, paint)
				# Épuiser le budget, puis finir sans échéance comme lors d’un saut de position.
				for step in 40:
					if section.advance_build(1, 1) or (section.population and section.population._placing):
						break
				var plot := section.population
				_check(plot != null and plot._placing, "Le placement du décor peut être suspendu")
				for step in 25:
					if section.advance_build():
						break
				_check(section._course == null and not plot._placing, "Le placement du décor reprend et s’achève")
				if giant.id == "cat":
					actors += plot.find_children("Chat", "Node3D", true, false).size()
					if index == chunk:
						_check_cat_square(plot, center)
					section.free()
					continue
				var ram := plot.get_node_or_null("Bélier") as Node3D
				if ram:
					actors += 1
					_check(absf(plot.start - ram.position.z - center) < 0.001
						and ram.position.x < Road.road_x(center) - run.drivable_half_width, "Bélier au milieu et hors chaussée")
					var neck := ram.get_node("Cou") as Node3D
					run.road_z = center
					plot.animate(0.0, false)
					var idle := neck.transform
					plot.animate(4.0, false)
					_check(neck.transform != idle, "Le bélier lève la tête")
					plot.animate(0.0, false)
					_check(neck.transform == idle, "Le temps de course suffit pour rejouer la pose")
				if plot._sails:
					mills += 1
				section.free()
			if giant.id == "cat":
				_check(actors == 1, "Un seul Chat entre les tronçons du tour %d" % marker)
			else:
				_check(actors == 1 and mills == 1, "Un seul bélier et son moulin entre les tronçons du tour %d" % marker)


func _check_cat_square(plot: Section.Population, center: float) -> void:
	_check(plot._grid.giant_site != null and plot._grid.village.quarter >= 0
		and plot.find_child("Chat", true, false) != null, "Le tronçon central accueille le Chat au Village")
	var place := plot.get_node("PlaceHorloge") as Node3D
	_check(absf(plot.start - place.position.z - center) < 0.001, "Place à mi-parcours")
	# Inclure le débattement de la queue et contrôler la chaussée dans les virages.
	var cat := place.get_node("Chat") as Node3D
	var body := cat.find_child("Body", true, false) as MeshInstance3D
	var tower := place.get_node("Beffroi") as MeshInstance3D
	# La place est oblique. Transformer les sommets avant de calculer les
	# limites évite d’inclure un coin vide entre le chêne et le parvis.
	var support := Vector2(20.5, 4.6)
	var treetop := -INF
	var crown := -INF
	var tail := INF
	var footprint := (place.transform * cat.transform) * body.mesh.get_aabb().grow(1.2)
	for surface in tower.mesh.get_surface_count():
		for point: Vector3 in tower.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			footprint = footprint.expand(place.transform * point)
			if point.x > 23.0:
				treetop = maxf(treetop, point.y)
			if Vector2(point.x, point.z).distance_to(support) < 0.6:
				crown = maxf(crown, point.y)
	for point: Vector3 in body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if Vector2(point.x, point.z).distance_to(support) < 0.6:
			tail = minf(tail, point.y + cat.position.y)
	_check(treetop > 12.0 and crown > 8.0 and absf(crown - tail) < 0.3, "La couronne du chêne soutient la queue")
	for depth in range(floori(footprint.position.z), ceili(footprint.end.z) + 1):
		_check(footprint.end.x < Road.road_x(plot.start - depth) - plot.run.drivable_half_width,
			"La place et le chat restent à gauche de la chaussée")
	plot.run.road_z = center
	plot.animate(4.0, false)
	var walkers := 0
	for actor in plot._animated:
		if actor.motion == "stroll":
			walkers += 1
			var z := plot.start - actor.position.z
			_check(absf(actor.position.x - Road.road_x(z)) > plot.run.drivable_half_width,
				"Les piétons restent sur le trottoir devant le Chat")
	_check(walkers > 0, "La place du Chat conserve ses piétons")


func _check_giant_camera() -> void:
	for id: String in ["ram", "cat"]:
		_check_giant_approach(id)
	for marker: int in [5, 15]:
		_check_giant_coop(marker)


func _check_giant_approach(id: String) -> void:
	var stage := RoadView.Stage.new()
	root.add_child(stage)
	var run := Run.new()
	for speed: float in [70.0, Run.BOOST_SPEED, Run.ROCKET_SPEED]:
		run.start_giant_debug(id, 41)
		run.speed = speed
		var start := Road.metres_at_z(run.course_z())
		var previous := 0.0
		var maximum := 0.0
		var dt := 1.0 / 30.0
		for i in ceili(540.0 / (speed / 3.6 * dt)):
			var travel := i * dt * speed / 3.6
			run.road_z = Road.z_at_distance(start + travel)
			run.boost = 1.0 if speed == Run.BOOST_SPEED else 0.0
			run.time = i * dt
			run.rocket_remaining = maxf(0.0, 400.0 - travel) if speed == Run.ROCKET_SPEED else 0.0
			stage.render_run(run)
			var amount := absf(stage._giant_shot)
			_check(absf(amount - previous) <= stage.GIANT_SHOT_RATE * dt + 1e-7, "Vitesse de transition plafonnée")
			maximum = maxf(maximum, amount)
			previous = amount
			if i % 30 == 0:
				var pose := stage.camera.transform
				stage.render_run(run)
				_check(stage.camera.transform == pose, "En pause, le même instant conserve le cadrage")
			if absf(travel - 225.0) < 1.5:
				_check(stage.camera.position.z > 26.0 and signf(stage._giant_shot) == Run.Giants.find(id).side,
					"La caméra recule et se tourne vers %s même en fusée" % id)
				_check(stage.camera.is_position_in_frustum(stage.coach.global_position + Vector3.UP),
					"Le bus reste cadré devant %s" % id)
		_check(is_zero_approx(previous) and maximum > 0.5, "Panorama puis retour complet à la conduite")
		_check(maximum < 0.95 if speed == Run.ROCKET_SPEED else is_equal_approx(maximum, 1.0),
			"La fusée ne force pas la fin de la transition")
	run.road_z = Run.Giants.center_z(run.road_lap())
	run.time += 5.0
	stage.render_run(run)
	_check(is_equal_approx(absf(stage._giant_shot), 1.0), "Panorama complet à la hauteur du géant")
	stage.reduced_motion = true
	run.time += 5.0
	stage.render_run(run)
	_check(is_zero_approx(stage._giant_shot), "Les animations réduites conservent la caméra de conduite")
	stage.free()


func _check_giant_coop(marker: int) -> void:
	var coop := CoopRun.new()
	coop.start(14)
	var road := RoadView.new()
	root.add_child(road)
	road.set_partner(coop.players[1], "lagon")
	for player in coop.players:
		player.lane_x = -2.0 if player.player_index == 0 else 2.0
		player.depth_offset = Run.MAX_DEPTH_OFFSET * player.player_index
		player.road_z = player._road_z_at_course(Run.Giants.center_z(marker))
		player.world_heading = atan(Road.road_slope(player.road_z))
	var driver := coop.camera_run()
	var car := driver._traffic.add_vehicle("car", -1, -1.0, 25.0)
	road.render_run(driver)
	var vehicle: Node3D = road._traffic._vehicles.get(car.id)
	_check(vehicle != null and road._stage.camera.is_position_in_frustum(vehicle.global_position + Vector3.UP),
		"La circulation reste visible pendant le panorama du tour %d" % marker)
	for view in [road._stage, road._partner_stage]:
		_check(road._stage.camera.is_position_in_frustum(view.coach.global_position + Vector3.UP),
			"Le panorama cadre les deux pilotes en butée")
	road.free()
