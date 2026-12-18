extends SceneTree
const Run = preload("res://arcade/run.gd")
const Road = preload("res://arcade/road.gd")
const Section = preload("res://view/biomes/road_section.gd")
const CoopRun := preload("res://arcade/coop_run.gd")
const RoadView = preload("res://view/road_view.gd")
const SkeletonCheck := preload("res://tests/skeleton_check.gd")
const Fennec := preload("res://view/giants/fennec.gd")
const Turtle := preload("res://view/giants/turtle.gd")
const HermitCrab := preload("res://view/giants/hermit_crab.gd")
const Whale := preload("res://view/giants/whale.gd")
const Tower := preload("res://view/giants/moth_tower.gd")
const RabbitHill := preload("res://view/giants/rabbit_hill.gd")
const GIANT_NODES := {5: "Bélier", 15: "Chat", 25: "Cerf", 35: "Tortue", 45: "Fennec",
	55: "Bernard-l’ermite", 65: "Baleine", 75: "Papillon", 85: "Lapin"}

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
	_check_wind_surfaces()
	_check_route(run)
	_check_giant_route()
	_check_first_marker(run)
	await _check_streaming(run)
	_check_ram_model()
	_check_cat_model()
	_check_stag_model()
	_check_whale_jump()
	_check_moth()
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
			_check(uv.has(Vector2(0, Section.Finish.ASPHALT)) and uv.has(Vector2(0, Section.Finish.MARKING)),
				"Le bitume mouillé et les lignes de voie ont des surfaces distinctes en " + biome)
			var sand := biome in ["desert", "beach"]
			var kind := Section.Finish.SNOW if biome == "snow" else Section.Finish.EARTH
			if biome in ["hills", "forest"]:
				kind = Section.Finish.GRASS
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			var sides := {}
			var dry_sides := {}
			var damp := false
			for i in vertices.size():
				var z := INDEX * Section.CHUNK - vertices[i].z
				var offset := vertices[i].x - Road.road_x(z)
				var sandy := uv[i].y >= Section.Finish.SAND and uv[i].y <= Section.Finish.SAND + 1
				if sandy:
					_check(sand and colors[i].a > 0.4, "Les grains de sable restent sur la terre ferme de la plage et du désert")
					if uv[i].y == Section.Finish.SAND + 1 and uv[i].x > 0.6:
						dry_sides[signf(offset)] = true
					elif uv[i].y == Section.Finish.SAND:
						damp = true
				var fraction := (absf(offset) - run.road_half_width) / Road.LANE_WIDTH
				if fraction <= 0.001 or fraction >= 0.999:
					continue
				# Chaque sommet de l'accotement doit porter le fondu, sans bande superposée.
				var correct_ground := sandy if sand else uv[i].y == kind
				if not correct_ground or absf(uv[i].x - fraction) > 0.001:
					sides.clear()
					break
				sides[signf(offset)] = true
			_check(sides.size() == 2, "%s / %d voies : fondu du terrain sur les deux accotements" % [biome, run.lanes.size()])
			if sand:
				_check(dry_sides.size() == 2, "Le sable sec prend le vent des deux côtés en " + biome)
				_check(biome != "beach" or damp, "Le sable reste immobile sur le rivage")
			section.free()


func _check_wind_surfaces() -> void:
	var paint := StandardMaterial3D.new()
	for wide: bool in [false, true]:
		var run := Run.new(false, false, wide)
		run.start(27)
		run.set_route(["village"])
		# Au premier carrefour, un seul côté est rural. Le centre du bourg est entièrement bâti.
		for index: int in [1, 5]:
			var section := Section.new()
			section.build(run, index, paint)
			var plan := section.population._grid.village
			var arrays := section.mesh.surface_get_arrays(0)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var blades := false
			var path := false
			for i in uv.size():
				if uv[i].x <= 1.0:
					continue
				if uv[i].y == Section.Finish.VILLAGE_GRASS:
					path = true
				if uv[i].y != Section.Finish.VILLAGE_GRASS + 1:
					continue
				blades = true
				var side := 1 if vertices[i].x > Road.road_x(index * Section.CHUNK - vertices[i].z) else -1
				_check(not plan.built_up(side) and not plan.in_path(side, -vertices[i].z),
					"Les herbes du village épargnent le bourg et les chemins")
			_check(path == (index == 1), "Le masque des chemins s'applique au carrefour rural")
			_check(blades == (index == 1), "Les bas-côtés ruraux du village portent les herbes")
			section.free()

		run.set_route(["forest", "desert"])
		var marker := Road.z_for_lap(2)
		var chunk := floori(marker / Section.CHUNK)
		var mixed := Section.new()
		mixed.build(run, chunk, paint)
		var data := mixed.mesh.surface_get_arrays(0)
		var finishes: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var grass := false
		var sand := false
		for i in finishes.size():
			var z := chunk * Section.CHUNK - points[i].z
			if finishes[i].y == Section.Finish.GRASS:
				grass = true
				_check(z <= marker + 0.001, "Les herbes s'arrêtent à la sortie de forêt")
			elif finishes[i].y >= Section.Finish.SAND and finishes[i].y <= Section.Finish.SAND + 1:
				sand = true
				_check(z >= marker - 0.001, "Le sable commence à l'entrée du désert")
		_check(grass and sand, "Le même tronçon porte les deux effets du vent de part et d'autre de la borne")
		mixed.free()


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
	for marker: int in GIANT_NODES:
		var expected: String = GIANT_NODES[marker]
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
	const ORDER := ["ram", "cat", "stag", "turtle", "fennec", "hermit_crab", "whale", "moth", "rabbit"]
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
	run.start_level_test(84, 17)
	_check(run.biome == "snow" and run.giant_for_lap(85).id == "rabbit", "Le Lapin veille sur la Neige au tour 85")
	_check(not run.start_giant_debug("inconnu", 42) and run.course_seed == 17, "Un identifiant invalide ne relance pas le tour")
	var coop := CoopRun.new()
	coop.start(11)
	# Le taxi a retenu le tour 10 pendant deux kilomètres supplémentaires.
	coop.players[0]._held_lap_markers = PackedInt32Array([11, 12])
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


func _check_hooved_model(mesh: Mesh, title: String) -> void:
	_check_facets(mesh, title)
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
	_check(feet == 4, title + " possède exactement quatre pattes")


func _check_ram_model() -> void:
	var ram := preload("res://view/giants/ram.gd").new()
	var rig := ram._rig
	var body := rig.get_node("Body") as MeshInstance3D
	_check_hooved_model(body.mesh, "Le bélier")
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


func _check_stag_model() -> void:
	var stag := preload("res://view/giants/stag.gd").new()
	var rig := stag._rig
	var body := rig.get_node("Body") as MeshInstance3D
	_check_hooved_model(body.mesh, "Le cerf")
	var arrays := body.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var ears := [false, false]
	var tips := [false, false]
	var tail_tip := false
	var nose := Vector3(19, 8, 3)
	var muzzle := false
	var rigid := true
	var planted := true
	for i in vertices.size():
		var point := vertices[i]
		if point.y > 27.0:
			tips[int(point.z > 0.0)] = true
		elif point.y > 13.0 and point.y < 17.0 and point.x > 7.0 and absf(point.z) > 4.5:
			ears[int(point.z > 0.0)] = true
		elif point.x < -17.8 and point.y > 14.0:
			tail_tip = true
		elif point.distance_squared_to(nose) < 1.0:
			muzzle = true
		# Aucun poids du cou ne doit déplacer les sabots, même à la levée.
		if point.y > 21.0 or point.y < 4.0:
			for j in range(4 * i, 4 * i + 4):
				if weights[j] > 0.0:
					if point.y > 21.0:
						rigid = rigid and body.skin.get_bind_name(joints[j]) == &"Head"
					else:
						planted = planted and body.skin.get_bind_name(joints[j]) == &"Root"
	_check(planted, "Les quatre sabots du Cerf restent fixes pendant toute l’animation")
	_check(ears[0] and ears[1] and tail_tip and muzzle, "Deux oreilles, une queue courte et le museau abaissé")
	_check(tips[0] and tips[1] and rigid, "Les deux bois sont solidaires de la tête")
	var trees := stag.get_node("Sapins") as MultiMeshInstance3D
	var lights := stag.get_node("Lucioles") as MultiMeshInstance3D
	var head := rig.find_bone("Head")
	var chest := rig.find_bone("Chest")
	var tail := rig.find_bone("Tail")
	stag.sample(0.0, false)
	var rest := SkeletonCheck.poses(rig)
	stag.sample(4.0, false)
	var raised := SkeletonCheck.poses(rig)
	var pivot := raised[head] * rig.get_bone_rest(head).affine_inverse()
	_check((pivot * nose).y > nose.y + 1.5 and trees.multimesh.instance_count > 1 and trees.transform.is_equal_approx(pivot),
		"Les sapins suivent les bois quand le cerf relève le museau")
	_check(raised[chest].basis.y.length() > rest[chest].basis.y.length() and raised[tail] != rest[tail] and lights.visible,
		"Le cerf inspire et remue la queue parmi les lucioles")
	for t: float in [1.0, 8.0, 9.0, 10.0]:
		stag.sample(t, false)
		_check(SkeletonCheck.poses(rig) == rest and trees.transform.is_equal_approx(Transform3D.IDENTITY),
			"Le cerf retrouve sa pose initiale et marque un temps de repos")
	stag.sample(14.0, false)
	_check(SkeletonCheck.poses(rig) == raised, "Le mouvement du cerf se répète après dix secondes")
	stag.sample(4.0, true)
	_check(SkeletonCheck.poses(rig) == rest and trees.transform.is_equal_approx(Transform3D.IDENTITY) and not lights.visible,
		"Les animations réduites immobilisent le cerf et masquent les lucioles")
	stag.free()


func _check_giant_scenery() -> void:
	var paint := StandardMaterial3D.new()
	for wide: bool in [false, true]:
		var run := Run.new(true, true, wide)
		run.start(27)
		# Deux cycles complets pour vérifier les mêmes décors sur des courbes différentes.
		var cycle := Run.Giants.INTERVAL * GIANT_NODES.size()
		for marker in range(Run.Giants.FIRST_LAP, 2 * cycle, Run.Giants.INTERVAL):
			var giant := run.giant_for_lap(marker)
			var expected: String = GIANT_NODES[marker % cycle]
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
				actors += plot.find_children(expected, "Node3D", true, false).size()
				if index == chunk:
					if giant.id == "cat":
						_check_cat_square(plot, center)
					elif giant.id == "stag":
						_check_stag_clearing(plot, center)
					elif giant.id == "turtle":
						_check_turtle_lake(plot, center)
					elif giant.id == "fennec":
						_check_fennec_oasis(plot, center)
					elif giant.id == "hermit_crab":
						_check_hermit_shore(plot, center)
					elif giant.id == "whale":
						var whale := plot.get_node_or_null("Baleine") as Node3D
						_check(whale != null and absf(plot.start - whale.position.z - center) < 0.001
							and absf(whale.position.x - Road.road_x(center)) < 0.001,
							"Le saut de la Baleine est centré sur le Pont à mi-parcours")
					elif giant.id == "moth":
						var tower := plot.get_node("TourPapillon") as Node3D
						_check(absf(plot.start - tower.position.z - center) < 0.001
							and tower.position.x > Road.road_x(center) + run.drivable_half_width
							and tower.basis.z.z < 0.0, "La façade regarde l’arrivée des bus, à droite à mi-parcours")
					elif giant.id == "rabbit":
						_check_rabbit(plot, center)
				var ram := plot.get_node_or_null("Bélier") as Node3D
				if ram:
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
			_check(actors == 1, "Un seul %s entre les tronçons du tour %d" % [expected, marker])
			if giant.id == "ram":
				_check(mills == 1, "Un seul moulin auprès du Bélier au tour %d" % marker)


func _check_rabbit(plot: Section.Population, center: float) -> void:
	var hill := plot._grid.giant_site as RabbitHill
	var rabbit := hill.rabbit
	_check(rabbit != null and absf(plot.start - rabbit.position.z - center) < 0.001,
		"Le Lapin est au milieu de la section Neige")
	if not rabbit:
		return
	var rig := rabbit._rig
	var skin := rig.get_node("Body") as MeshInstance3D
	_check_facets(skin.mesh, "Le Lapin")
	_check(skin.material_override.shader == preload("res://view/giants/cat.gdshader"),
		"Le pelage du Lapin conserve ses facettes après déformation")
	plot.animate(0.0, false)
	var rest := SkeletonCheck.poses(rig)
	var points := SkeletonCheck.vertices_at_pose(skin, rig, Transform3D.IDENTITY)
	plot.animate(2.7, false)
	var raised := SkeletonCheck.poses(rig)
	for bone in ["EarLeft", "EarRight", "Chest", "Head", "Muzzle"]:
		var joint := rig.find_bone(bone)
		_check(joint >= 0 and raised[joint] != rest[joint], "Articulation du Lapin en mouvement " + bone)
	var moved := SkeletonCheck.vertices_at_pose(skin, rig, Transform3D.IDENTITY)
	var feet := [false, false, false, false]
	var drift := 0.0
	var margin := INF
	for i in points.size():
		var vertex := points[i]
		var point := rabbit.transform * vertex
		var z := plot.start - point.z
		margin = minf(margin, point.x - Road.road_x(z) - plot.run.drivable_half_width)
		if vertex.y < 0.10:
			drift = maxf(drift, vertex.distance_to(moved[i]))
			var gap := point.y - plot._grid.height(point.x, z)
			if gap > -0.16 and gap < 0.02:
				feet[int(vertex.x > 4.0) * 2 + int(vertex.z > 0.0)] = true
	_check(not feet.has(false) and drift < 0.001 and margin > 0.0,
		"Quatre appuis dans la neige à droite de la route, même pendant le mouvement")
	for instant: float in [5.5, 7.0, 9.0]:
		plot.animate(instant, false)
		_check(SkeletonCheck.poses(rig) == rest, "Le Lapin se repose plusieurs secondes")
	plot.animate(2.7, true)
	var energy := rabbit._glow.light_energy
	plot.animate(6.5, true)
	_check(energy > 0.0 and energy == rabbit._glow.light_energy and SkeletonCheck.poses(rig) == rest,
		"Les animations réduites figent la lumière des oreilles et la pose du Lapin")


func _check_stag_clearing(plot: Section.Population, center: float) -> void:
	var stag := plot.get_node_or_null("Cerf") as Node3D
	_check(stag != null and plot._grid.giant_site != null and plot._grid.giant_site.stag == stag
		and absf(plot.start - stag.position.z - center) < 0.001, "Le Cerf occupe la clairière à mi-parcours")
	if not stag:
		return
	var body := stag.find_child("Body", true, false) as MeshInstance3D
	var clearance := Road.road_x(center) - stag.position.x
	# Les sabots peuvent se trouver de part et d’autre de la limite du tronçon.
	for vertex: Vector3 in body.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var point := stag.transform * vertex
		var z := plot.start - point.z
		if point.y < 4.2:
			clearance = minf(clearance, Road.road_x(z) - point.x)
		if vertex.y < 0.01:
			var gap := point.y - plot._grid.height(point.x, z)
			_check(gap > -0.3 and gap < 0.06, "Les sabots du Cerf reposent sur le relief de la clairière")
	_check(clearance > plot.run.drivable_half_width, "Le Cerf laisse la chaussée et l’accotement dégagés")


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


func _check_turtle_lake(plot: Section.Population, center: float) -> void:
	var turtle := plot.get_node_or_null("Tortue") as Turtle
	_check(turtle != null and absf(plot.start - turtle.position.z - center) < 0.001,
		"La Tortue apparaît à mi-parcours sur le tronçon central")
	if not turtle:
		return
	var rig := turtle._rig
	var body := rig.get_node("Body") as MeshInstance3D
	_check_facets(body.mesh, "La Tortue")
	plot.run.road_z = center
	plot.animate(0.0, false)
	var rest := SkeletonCheck.poses(rig)
	var points := SkeletonCheck.vertices_at_pose(body, rig, Transform3D.IDENTITY)
	plot.animate(4.0, false)
	var raised := SkeletonCheck.poses(rig)
	_check(turtle._water.visible and turtle._water._drops.visible_instance_count > 0
		and turtle._water._rings.visible_instance_count > 0, "Les gouttes forment des cercles sur le lac")
	var moved := SkeletonCheck.vertices_at_pose(body, rig, Transform3D.IDENTITY)
	var feet := [-1, -1, -1, -1]
	var beak := 0
	var rigid := true
	var margin := INF
	for i in points.size():
		var point := points[i]
		if point.x > points[beak].x:
			beak = i
		if point.x < 5.0 and point.y > 12.0 and point.distance_to(moved[i]) > 0.001:
			rigid = false
		# Le point le plus bas de chaque quadrant donne le dessous d’une patte.
		var foot := int(point.x > 0.0) + 2 * int(point.z > 0.0)
		var lowest: int = feet[foot]
		if lowest < 0 or point.y < points[lowest].y:
			feet[foot] = i
		for vertex: Vector3 in [point, moved[i]]:
			var world := turtle.transform * vertex
			margin = minf(margin, Road.road_x(plot.start - world.z) - plot.run.drivable_half_width - world.x)
	_check(margin > 0.0, "La Tortue reste à gauche de l’accotement pendant le mouvement")
	_check(rigid and moved[beak].y > points[beak].y + 0.1, "La Tortue lève le bec sans déformer sa carapace")
	_check(not feet.has(-1), "Quatre pattes distinctes sous la carapace")
	for foot in feet.size():
		var i: int = feet[foot]
		if i < 0:
			continue
		var sole := turtle.transform * points[i]
		var z := plot.start - sole.z
		var floor_y := plot._grid._facet_height(sole.x, z)
		var water := plot._grid.water_height("mesa", z)
		_check(water > floor_y + 1.0, "Le bassin s’étend sous les quatre pattes")
		if foot == 3:
			_check(sole.y > water and moved[i].distance_to(points[i]) > 0.1,
				"La patte avant proche du bus se déplace au-dessus du lac")
		else:
			_check(absf(sole.y - floor_y) < 0.06 and moved[i].distance_to(points[i]) < 0.001,
				"Les trois appuis restent fixes sur le fond du lac")
	for time: float in [11.0, 12.0]:
		plot.animate(time, false)
		_check(SkeletonCheck.poses(rig) == rest, "La Tortue revient au repos avant le cycle suivant")
	plot.animate(16.0, false)
	_check(SkeletonCheck.poses(rig) == raised, "Le mouvement de la Tortue est reproductible")
	plot.animate(4.0, true)
	_check(SkeletonCheck.poses(rig) == rest and not turtle._water.visible,
		"Les animations réduites immobilisent la Tortue et masquent ses remous")


func _check_fennec_oasis(plot: Section.Population, center: float) -> void:
	var fox := plot.get_node_or_null("Fennec") as Fennec
	_check(fox != null and absf(plot.start - fox.position.z - center) < 0.001,
		"Le Fennec arrive au centre du tour")
	if not fox:
		return
	var rig := fox._rig
	var body := rig.get_node("Body") as MeshInstance3D
	_check_facets(body.mesh, "Le Fennec")
	var material := body.material_override as ShaderMaterial
	_check(material and material.shader == preload("res://view/giants/cat.gdshader"),
		"Les facettes du Fennec suivent le squelette comme celles du Chat")
	plot.run.road_z = center
	plot.animate(0.0, false)
	var rest := SkeletonCheck.poses(rig)
	var points := SkeletonCheck.vertices_at_pose(body, rig, Transform3D.IDENTITY)
	plot.animate(3.0, false)
	var pose := SkeletonCheck.poses(rig)
	for bone: String in ["Head", "EarLeft", "EarRight"]:
		var joint := rig.find_bone(bone)
		_check(joint >= 0 and pose[joint] != rest[joint], "Articulation du Fennec en mouvement : " + bone)
	var moved := SkeletonCheck.vertices_at_pose(body, rig, Transform3D.IDENTITY)
	# Repères locaux du dessous des quatre pattes, loin du ventre et de la queue.
	var toes := [Vector2(-12.0, 3.3), Vector2(-10.1, 0.4), Vector2(5.7, -3.6), Vector2(8.1, -2.7)]
	var contacts := [0, 0, 0, 0]
	var margin := INF
	var drift := 0.0
	for i in points.size():
		var vertex := points[i]
		var point := fox.transform * vertex
		var z := plot.start - point.z
		margin = minf(margin, Road.road_x(z) - plot.run.drivable_half_width - point.x)
		if vertex.y > 0.03:
			continue
		drift = maxf(drift, vertex.distance_to(moved[i]))
		for foot in toes.size():
			if Vector2(vertex.x, vertex.z).distance_squared_to(toes[foot]) < 0.64:
				var gap := point.y - plot._grid._facet_height(point.x, z)
				if gap > -0.16 and gap < 0.05:
					contacts[foot] += 1
	_check(margin > 0.0 and drift < 0.001, "Le Fennec reste hors de la route, pattes et queue immobiles")
	_check(not contacts.has(0), "Les quatre pattes du Fennec reposent sur le sable : %s" % [contacts])
	for t: float in [5.8, 8.0, 10.0]:
		plot.animate(t, false)
		_check(SkeletonCheck.poses(rig) == rest, "Le Fennec se rendort plusieurs secondes")
	plot.animate(Fennec.CYCLE + 3.0, false)
	_check(SkeletonCheck.poses(rig) == pose, "Le cycle du Fennec se répète à l’identique")
	plot.animate(3.0, true)
	_check(SkeletonCheck.poses(rig) == rest, "Les animations réduites immobilisent le Fennec")


func _check_hermit_shore(plot: Section.Population, center: float) -> void:
	var crab := plot.get_node_or_null("Bernard-l’ermite") as HermitCrab
	_check(crab != null and absf(plot.start - crab.position.z - center) < 0.001,
		"Le Bernard-l’ermite se trouve à mi-parcours sur la Plage")
	if not crab:
		return
	var rig := crab._rig
	var body := rig.get_node("Body") as MeshInstance3D
	_check_facets(body.mesh, "Le Bernard-l’ermite")
	plot.run.road_z = center
	plot.animate(0.0, false)
	var lantern := crab._beacon.transform
	for turn in 4:
		plot.animate((turn + 1) * HermitCrab.BEACON_PERIOD / 4.0, false)
		var expected := lantern.basis.rotated(Vector3.UP, (turn + 1) * PI / 2.0)
		_check(crab._beacon.position == lantern.origin and crab._beacon.basis.is_equal_approx(expected),
			"Le faisceau balaie les quatre directions sans déplacer la lanterne")
	plot.animate(0.0, false)
	var rest := SkeletonCheck.poses(rig)
	var points := SkeletonCheck.vertices_at_pose(body, rig, Transform3D.IDENTITY)
	plot.animate(5.0, false)
	var lifted := SkeletonCheck.poses(rig)
	var moved := SkeletonCheck.vertices_at_pose(body, rig, Transform3D.IDENTITY)
	var rigid := true
	var margin := INF
	var tip := 0
	var feet := [-1, -1, -1, -1, -1, -1]
	for i in points.size():
		var p := points[i]
		if p.x > points[tip].x:
			tip = i
		if p.x < 6.0 or p.y > 19.0:
			rigid = rigid and moved[i].distance_to(p) < 0.001
		if p.y < 0.15 and p.x < 9.0:
			# Les trois appuis de chaque côté, hors de la grande pince.
			var leg := int(p.x > -6.0) + int(p.x > 2.0) + 3 * int(p.z > 0.0)
			if feet[leg] < 0 or p.y < points[feet[leg]].y:
				feet[leg] = i
		for point: Vector3 in [p, moved[i]]:
			var world := crab.transform * point
			margin = minf(margin, world.x - Road.road_x(plot.start - world.z) - plot.run.drivable_half_width)
	_check(margin > 0.0, "Les deux pinces restent à droite de la chaussée")
	_check(rigid and moved[tip].y > points[tip].y + 2.0, "La pince se lève sans déformer la coquille ni le phare")
	_check(crab._water.visible and crab._water._drops.visible_instance_count > 0
		and crab._water._rings.visible_instance_count > 0, "L’eau qui s’égoutte de la pince forme des cercles")
	_check(not feet.has(-1), "Six appuis distincts sous la coquille")
	for i: int in feet:
		if i < 0:
			continue
		var sole := crab.transform * points[i]
		var z := plot.start - sole.z
		var seabed := plot._grid._facet_height(sole.x, z)
		_check(absf(sole.y - seabed) < 0.06 and plot._grid.water_height("beach", z) > seabed + 1.0
			and moved[i].distance_to(points[i]) < 0.001, "Chaque patte reste posée sur le sable sous l’eau")
	for bone: String in ["EyeNear", "EyeFar", "FeelerNear", "FeelerFar"]:
		var joint := rig.find_bone(bone)
		_check(joint >= 0 and lifted[joint] != rest[joint], "Les pédoncules et antennes s’animent")
	plot.animate(HermitCrab.CYCLE - 0.5, false)
	_check(SkeletonCheck.poses(rig) == rest, "Le Bernard-l’ermite revient au repos avant la fin du cycle")
	plot.animate(HermitCrab.CYCLE + 5.0, false)
	_check(SkeletonCheck.poses(rig) == lifted, "Le mouvement du Bernard-l’ermite est reproductible")
	plot.animate(5.0, true)
	_check(SkeletonCheck.poses(rig) == rest and not crab._water.visible
		and crab._beacon.transform.is_equal_approx(lantern),
		"Le mode réduit immobilise le Bernard-l’ermite et le faisceau et masque les gouttes")


func _check_whale_jump() -> void:
	var whale := Whale.new()
	var center := Run.Giants.center_z(65)
	whale.configure(center)
	var skin := whale._rig.get_node("Body") as MeshInstance3D
	_check_facets(skin.mesh, "La Baleine")
	_check(skin.material_override.shader == preload("res://view/giants/cat.gdshader"),
		"Les normales de la Baleine suivent les déformations du squelette")
	# Éprouver le maillage déformé, y compris les pectorales et les deux
	# lobes de la queue, sur toute la largeur du tablier à cinq voies.
	var clearance := INF
	for i in range(-1, 42):
		var phase := i / 40.0
		whale.sample(Whale.EMERGENCE - Whale.SPAN * phase, false)
		var pose := whale._body.transform
		var points := SkeletonCheck.vertices_at_pose(skin, whale._rig, pose)
		var highest := -INF
		for p in points:
			highest = maxf(highest, p.y)
			if p.y < clearance and absf(p.x + Road.road_x(center) - Road.road_x(center - p.z)) < 14.5:
				clearance = p.y
		if i == -1 or i == 41:
			_check(highest < Whale.WATER_Y, "La Baleine commence et termine sa course sous l’eau")
		elif i == 5 or i == 35:
			var side := -1.0 if i == 5 else 1.0
			_check(side * pose.origin.x > 30.0 and side * pose.basis.x.y < -0.5
				and highest > Whale.WATER_Y, "Émergence à gauche puis plongée tête la première à droite")
			_check(side * whale._water.position.x > 30.0 and whale._water._drops.visible_instance_count > 0
				and whale._water._rings.visible_instance_count > 0, "Les gerbes et les remous suivent le bon côté du Pont")
		elif i == 20:
			_check(absf(pose.origin.x + Road.road_x(center) - Road.road_x(center - pose.origin.z)) < 0.01
				and pose.basis.x.x > 0.9, "La Baleine franchit l’axe du Pont vers la droite au sommet du saut")
	_check(is_finite(clearance) and clearance > 16.0, "La Baleine survole le tablier, les véhicules et leurs équipements")
	whale.sample(115.0, true)
	var rest := whale._body.transform
	var bones := SkeletonCheck.poses(whale._rig)
	whale.sample(10.0, true)
	_check(whale._body.visible and not whale._water.visible and whale._body.transform == rest
		and SkeletonCheck.poses(whale._rig) == bones and rest.origin.y > Whale.WATER_Y,
		"Les animations réduites gardent la Baleine émergée et immobile, sans gerbes")
	whale.free()


func _check_moth() -> void:
	var tower := Tower.Model.new()
	var moth := tower.moth
	var facade := tower.get_node("Façade") as MeshInstance3D
	var windows := facade.mesh.get_faces()
	for foot: Vector3 in moth.FEET:
		var point := moth.position + foot
		var touches := false
		for i in range(0, windows.size(), 3):
			if Geometry3D.segment_intersects_triangle(point + Vector3.FORWARD * 0.002, point + Vector3.BACK * 0.002,
					windows[i], windows[i + 1], windows[i + 2]) != null:
				touches = true
				break
		_check(touches, "Un appui manque sur la façade à " + str(point))
	var rig := moth._rig
	var body := rig.get_node("Body") as MeshInstance3D
	_check_facets(body.mesh, "Le Papillon")
	_check(body.material_override.shader == preload("res://view/giants/cat.gdshader"),
		"Les normales du Papillon suivent le mouvement des ailes")
	moth.sample(0.0, false)
	var rest := SkeletonCheck.poses(rig)
	for t: float in [0.55, 2.5, 4.0, 5.0, 8.5]:
		moth.sample(t, false)
		var pose := SkeletonCheck.poses(rig)
		_check((pose == rest) == (t >= 4.6), "Frémissement, ouverture des ailes puis pause du Papillon")
		var points := SkeletonCheck.vertices_at_pose(body, rig, Transform3D.IDENTITY)
		var contacts := {}
		var beyond := false
		for point in points:
			if point.z > 0.002:
				beyond = true
			if point.z > -0.003:
				for foot: Vector3 in moth.FEET:
					if point.distance_to(foot) < 0.01:
						contacts[foot] = true
		_check(not beyond and contacts.size() == 6, "Les six pattes touchent le verre sans traverser la façade")
		moth.sample(t, true)
		_check(SkeletonCheck.poses(rig) == rest, "Les animations réduites figent le Papillon au repos")
	tower.free()


func _check_giant_camera() -> void:
	for marker: int in GIANT_NODES:
		_check_giant_approach(marker, false)
		_check_giant_approach(marker, true)
		_check_giant_coop(marker)


func _check_giant_approach(marker: int, wide: bool) -> void:
	var id: String = Run.Giants.for_level(marker).id
	var stage := RoadView.Stage.new()
	root.add_child(stage)
	var whale := Whale.new() if id == "whale" else null
	var rabbit := RabbitHill.Model.new() if id == "rabbit" else null
	var coop: CoopRun = CoopRun.new() if wide else null
	var run := coop.camera_run() if wide else Run.new()
	for speed: float in [70.0, Run.BOOST_SPEED, Run.ROCKET_SPEED]:
		# Le raccourci des crédits et le tour réel empruntent des courbes différentes.
		if wide:
			coop.start(41)
			stage.companion = coop.players[1]
			run.road_z = Road.z_at_distance(Run.Giants.center_metres(marker) - 225.0)
		else:
			run.start_giant_debug(id, 41)
		if whale:
			whale.configure(Run.Giants.center_z(run.road_lap()))
		run.speed = speed
		var start := Road.metres_at_z(run.course_z())
		var previous := 0.0
		var maximum := 0.0
		var dt := 1.0 / 30.0
		for i in ceili(540.0 / (speed / 3.6 * dt)):
			var travel := i * dt * speed / 3.6
			run.road_z = Road.z_at_distance(start + travel)
			if wide:
				stage.companion.road_z = run.road_z
			run.boost = 1.0 if speed == Run.BOOST_SPEED else 0.0
			run.time = i * dt
			run.rocket_remaining = maxf(0.0, 400.0 - travel) if speed == Run.ROCKET_SPEED else 0.0
			stage.render_run(run)
			var amount := absf(stage._giant_shot)
			if id == "moth" and amount > 0.0:
				var camera := stage.camera.position
				var axis := Road.road_x(run.road_z - camera.z)
				_check(absf(camera.x - axis) < run.drivable_half_width + 3.0, "La caméra reste dans le boulevard")
			# À grande vitesse le recul est encore incomplet lorsque le
			# rostre arrive au point haut, un peu avant le centre du corps.
			if whale and absf(travel - 150.0) <= speed / 3.6 * dt * 0.5:
				_check_whale_frame(stage, run, whale)
			if rabbit and minf(absf(travel - 165.0), absf(travel - 225.0)) <= speed / 3.6 * dt * 0.5:
				_check_rabbit_frame(stage, run, rabbit)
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
	if wide:
		stage.companion.road_z = run.road_z
	run.time += 5.0
	stage.render_run(run)
	_check(is_equal_approx(absf(stage._giant_shot), 1.0), "Panorama complet à la hauteur du géant")
	stage.reduced_motion = true
	run.time += 5.0
	stage.render_run(run)
	_check(is_zero_approx(stage._giant_shot), "Les animations réduites conservent la caméra de conduite")
	if whale:
		whale.free()
	if rabbit:
		rabbit.free()
	stage.free()


func _check_rabbit_frame(stage, run: Run, rabbit: RabbitHill.Model) -> void:
	var center := Run.Giants.center_z(run.road_lap())
	var x := Road.road_x(center) + RabbitHill.DISTANCE + run.road_half_width - Road.ROAD_HALF_WIDTH
	var origin := Vector3(x, RabbitHill.BASE, run.road_z - center)
	rabbit.sample(run.time, false)
	var skin := rabbit._rig.get_node("Body") as MeshInstance3D
	var pose := Transform3D(Basis(Vector3.UP, RabbitHill.YAW), origin)
	var points := SkeletonCheck.vertices_at_pose(skin, rabbit._rig, pose)
	var framed := true
	for point in points:
		point.y += Section.Terrain.ground_bend(point, stage.camera)
		if not stage.camera.is_position_in_frustum(point):
			framed = false
			break
	_check(framed and stage.camera.is_position_in_frustum(stage.coach.global_position + Vector3.UP),
		"Les oreilles, les pieds et le bus sont cadrés à %d km/h" % run.speed)


func _check_whale_frame(stage, run: Run, whale: Whale) -> void:
	var center := Run.Giants.center_z(run.road_lap())
	whale.sample(Road.metres_at_z(center) - Road.metres_at_z(run.course_z()), false)
	var offset := Vector3(Road.road_x(center), 0.0, run.road_z - center)
	var skin := whale._rig.get_node("Body") as MeshInstance3D
	var points := SkeletonCheck.vertices_at_pose(skin, whale._rig, whale._body.transform)
	var framed := true
	for p in points:
		var point := offset + p
		point.y += Section.Terrain.ground_bend(point, stage.camera)
		if not stage.camera.is_position_in_frustum(point):
			framed = false
			break
	_check(framed, "La Baleine reste entière dans le cadre à %d km/h" % run.speed)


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
	_check(is_equal_approx(road._stage._giant_shot, Run.Giants.for_level(marker).side),
		"Les deux pilotes profitent du panorama au tour %d" % marker)
	var vehicle: Node3D = road._traffic._vehicles.get(car.id)
	_check(vehicle != null and road._stage.camera.is_position_in_frustum(vehicle.global_position + Vector3.UP),
		"La circulation reste visible pendant le panorama du tour %d" % marker)
	var chunk := floori(Run.Giants.center_z(marker) / Section.CHUNK)
	var section: Section = road._chunks[chunk]
	var giant := section.population.find_child(GIANT_NODES[marker], true, false) as Node3D
	_check(giant != null and road._stage.camera.is_position_in_frustum(giant.global_position + Vector3.UP * 10.0),
		"Le géant du tour %d est visible depuis les deux bus" % marker)
	for view in [road._stage, road._partner_stage]:
		_check(road._stage.camera.is_position_in_frustum(view.coach.global_position + Vector3.UP),
			"Le panorama cadre les deux pilotes en butée")
	road.free()
