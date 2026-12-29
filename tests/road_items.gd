extends SceneTree

const Contacts := preload("road_items/contacts.gd")
const SceneChecks := preload("road_items/scene.gd")

const Run := preload("res://arcade/run.gd")
const Hazards := preload("res://arcade/road_hazards.gd")
const Conifers := preload("res://view/biomes/painted_conifers.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const RoadView := preload("res://view/road_view.gd")

var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr(message)


func _sample_course(seed_value: int) -> Dictionary:
	# La génération ordinaire du bouclier est vérifiée sans condition de boss.
	var sampled := Run.new(true, false)
	var course := {}
	sampled.start(seed_value)
	for i in 480:
		for item in sampled.objects:
			if not course.has(item.id):
				var z := snappedf(sampled.road_z + float(item.z), 0.0001)
				course[item.id] = [item.type, item.lane, z, item.get("lane_count", 1), item.get("speed_limit", 0), Run.Median.factor(sampled, z)]
			item.passed = true
		sampled.traffic.clear()
		sampled.step(0.2, 0.0, false)
	return course


func _test_course() -> void:
	var course := _sample_course(41)
	_check(course == _sample_course(41), "Une même graine reproduit les objets, leurs voies et les limites des radars")
	_check(course != _sample_course(42), "Changer de graine modifie le placement des objets")
	var kinds := {}
	var rows := {}
	for entry: Array in course.values():
		var kind: String = entry[0]
		var lane: float = entry[1]
		var z: float = entry[2]
		var lane_count: int = entry[3]
		kinds[kind] = true
		if not rows.has(z):
			rows[z] = []
		for other: Vector2 in rows[z]:
			_check(absf(lane - other.x) >= (lane_count + other.y) * 0.5,
				"Deux éléments d’une même rangée occupent des voies distinctes")
		rows[z].append(Vector2(lane, lane_count))
		_check(not Run.Road.is_stop_clearway(z), "Le placement laisse libre l’approche du quai")
		var run_split: float = entry[5]
		if run_split > 0.0:
			_check(run_split == 1.0 and lane_count == 1 and (
				(absf(lane) == 1.5 and Run.is_pickup(kind))
				or (absf(lane) == 2.05 and kind in ["cone", Hazards.DELIVERY_BOX])),
				"Le terre-plein conserve la voie centrale de chaque branche pour les bonus")
			continue
		var offset := absf(lane) * Run.LANE_WIDTH
		if offset > Run.Road.ROAD_HALF_WIDTH:
			_check(kind in Run.RoadPatterns.SHOULDER.values() and lane_count == 1 and offset < Run.Road.DRIVABLE_HALF_WIDTH,
				"Les obstacles d’accotement occupent la bande extérieure accessible au bus")
			continue
		if kind == "radar":
			var limit: int = entry[4]
			_check(lane_count in [1, 2, 3] and limit >= 40 and limit <= 90 and limit % 5 == 0,
				"Chaque radar tire sa largeur et sa limite dans les plages prévues")
		if kind == "ramp":
			continue
		for i in lane_count:
			var covered_lane := lane + i - (lane_count - 1) * 0.5
			_check(covered_lane == roundf(covered_lane) and int(covered_lane) in Run.LANES,
				"Les objets occupent des voies contiguës de la chaussée")
	var positions: Array[float] = []
	for z: float in rows:
		positions.append(Run.Road.metres_at_z(z))
	positions.sort()
	for i in range(1, positions.size()):
		_check(positions[i] - positions[i - 1] >= Run.RoadDensity.ITEM_MIN_GAP - 0.001,
			"Les rangées successives gardent leur espacement longitudinal")
	# Un seul parcours peut désormais enchaîner des motifs sans aucun radar.
	for seed_value in range(42, 49):
		for entry: Array in _sample_course(seed_value).values():
			kinds[entry[0]] = true
	_check(["ticket", "radar", "rockfall", "broken_car", "broken_bus", "delivery_box"].all(func(kind): return kinds.has(kind)),
		"La route conserve les tickets, radars, éboulis, véhicules en panne et cartons")


func _test_difficulty_density() -> void:
	var counts: Array[int] = []
	var dangers: Array[int] = []
	var sampled := Run.new(true, false)
	for percent: int in [5, 25, 60, 350]:
		var count := 0
		var damage := 0
		# Échantillonner le départ avec sa séparation fixe et le tour suivant, dont le tracé varie.
		for completed in 2:
			# Avec dix destinations au deuxième tour, 48 graines ne suffisent plus
			# pour stabiliser la proportion de motifs avec ou sans terre-plein.
			for i in range(1, 513):
				var seed_value := (1640531527 * i) & 0x7fffffff
				# Fixer le niveau avant le premier tirage et mesurer la même longueur de route.
				sampled._reset_start(seed_value, false, 0.0, Run.LIGHT_NOON_SECONDS, completed)
				sampled.route._difficulty_percent = percent
				sampled.spawns.fill(700.0)
				for item in sampled.objects:
					if item.z > 700.0 or item.has("pickup_type") or item.type in ["ramp", "radar"]:
						continue
					count += 1
					if item.type in ["barrier", "pothole", "rockfall"] or Hazards.DEFINITIONS.get(item.type, {}).has("damage"):
						damage += 1
		counts.append(count)
		dangers.append(damage)
		sampled._traffic._next_spawn = sampled.road_z
		sampled._traffic.advance(sampled, 0.0, 0.0, true)
		var gap := Run.Road.metres_at_z(sampled._traffic._next_spawn) - Run.Road.metres_at_z(sampled.road_z)
		_check(gap > 0.0 and gap <= Run.RoadDensity.gaps(percent).y * 1.28 + 0.001,
			"La difficulté commune règle aussi les tirages de circulation")
	for i in range(1, counts.size()):
		_check(counts[i] > counts[i - 1] and dangers[i] > dangers[i - 1],
			"Chaque palier mesuré densifie les obstacles et les risques de dégâts")
	_check(counts[-1] > 3 * counts[0] and dangers[-1] > 4 * dangers[0],
		"Les routes extrêmes multiplient les obstacles et les risques de dégâts")


func _test_difficulty_tolls() -> void:
	for side: int in [-1, 1]:
		var sampled := Run.new(true, false)
		sampled.start(41)
		_check(sampled.difficulty_percent == 5 and sampled.peak_difficulty == 5, "Une partie commence à 5 %")
		var expected := 5
		var events: Array[String] = []
		sampled.event_happened.connect(func(kind: String, _points: int): events.append(kind))
		for level in range(2, 145 if side > 0 else 17):
			if level % 4 == 1:
				expected += 5
			var marker_z := Run.Road.z_for_lap(level)
			sampled.road_z = marker_z - 0.12
			_check(sampled.difficulty_at(marker_z) == expected,
				"Les tirages anticipent la difficulté du tour %d" % level)
			sampled.world_heading = atan(Run.Road.road_slope(sampled.road_z))
			sampled.objects.clear()
			sampled.traffic.clear()
			sampled.spawns._next_road_item_z = INF
			sampled._traffic._next_spawn = INF
			sampled.step(1.0 / 60.0, 0.0, false)
			_check(sampled.lap == level and sampled.difficulty_percent == expected,
				"Après %d tours terminés, le tour %d commence à %d %%" % [level - 1, level, expected])
			if level % Run.Toll.LAP_INTERVAL != 0:
				continue
			var gate := sampled.toll
			_check(gate != null and gate.marker == level, "Le péage s’ouvre au tour %d" % level)
			if gate == null:
				return
			_check(not sampled.spawns.add_object(0.0, gate.z - sampled.road_z, "cone"),
				"Les tirages ordinaires laissent la zone de choix libre")
			sampled.spawns._next_road_item_z = gate.z + Run.Toll.CLEAR_TO + 1.0
			sampled.spawns.fill(250.0)
			_check(sampled.objects.is_empty(), "La génération en sortie attend le paiement")
			sampled.road_z = gate.z + Run.Toll.FORK_FROM - 2.0
			sampled.lane_x = 0.0
			sampled.world_heading = atan(Run.Road.road_slope(sampled.road_z))
			for _frame in 450:
				sampled.step(1.0 / 60.0, float(side) if not gate.sides.has(0) else 0.0, false)
				if sampled.road_z >= gate.z + 2.0:
					break
			_check(gate.paid and gate.sides.get(0, 0) == side and gate.opening(side, sampled.time) >= 0.99
				and gate.opening(-side, sampled.time) == 0.0,
				"Seule la barrière choisie s’ouvre avant le passage au tour %d" % level)
			var before_toll := expected
			expected = maxi(5, expected + side * 10)
			_check(sampled.difficulty_percent == expected
				and events.count("toll_barrier") == level / 8 and events.count("toll_easy" if side < 0 else "toll_hard") == level / 8,
				"Le passage applique une seule fois le choix en respectant le minimum de 5 %")
			_check(sampled.peak_difficulty == maxi(before_toll, expected),
				"Le classement conserve le maximum atteint même après une baisse au péage.")
			_check(not sampled.objects.is_empty(), "La génération reprend derrière le péage dès le choix validé")
		_check(sampled.difficulty_percent == (360 if side > 0 else 5),
			"La difficulté peut rester à 5 % ou dépasser 350 % au fil d’une longue partie")
		sampled.start(42)
		_check(sampled.peak_difficulty == 5, "Le pic ne se transmet pas à la course suivante.")


func _test_rare_hazard_generation() -> void:
	var counts := {"hypnosis": 0, "stop_sign": 0}
	var common := 0
	# Seules les cases variables peuvent produire ces obstacles.
	for seed_value in range(1, 33):
		for entry: Array in _sample_course(seed_value).values():
			var lane: float = entry[1]
			var on_road := lane == roundf(lane) and int(lane) in Run.LANES
			if (entry[0] in Run.HAZARDS or Hazards.DEFINITIONS.has(entry[0]) or entry[0] == "rockfall") and on_road:
				common += 1
			elif counts.has(entry[0]):
				counts[entry[0]] += 1
				_check(on_road and entry[2] >= 250.0 and not Run.Road.is_stop_clearway(entry[2]),
					"Les obstacles rares occupent une voie et laissent le départ et les quais libres")
	for kind: String in counts:
		_check(counts[kind] > 0 and counts[kind] * 10 < common,
			"L’apparition de %s reste rare (%d pour %d obstacles courants)" % [kind, counts[kind], common])


func _test_biome_obstacles() -> void:
	var universal := ["broken_car", "broken_bus", Hazards.DELIVERY_BOX]
	var by_biome := {
		"flowers": ["tree_trunk", "boulder", "duck", "red_fox", "branch", Hazards.COW_PAT],
		"hills": ["tree_trunk", "boulder", "duck", "red_fox", "branch", Hazards.COW_PAT],
		"forest": ["tree_trunk", "fallen_fir", "boulder", "duck", "red_fox", "branch", Hazards.COW_PAT],
		"snow": ["tree_trunk", "fallen_fir", "boulder", "white_fox", "branch", Hazards.COW_PAT],
		"mesa": ["tree_trunk", "boulder", "duck", "sand_fox", "branch", Hazards.COW_PAT],
		"harbor": ["duck", "tuna", "trash_bin", "washing_machine"],
		"salines": ["duck"],
		"savanna": ["tree_trunk", "boulder", "sand_fox", "branch", Hazards.COW_PAT],
		"geode": ["boulder"],
		"caldera": ["boulder"],
		"canyon": ["tree_trunk", "boulder", "duck", "sand_fox", "branch", Hazards.COW_PAT],
		"desert": ["boulder", "sand_fox", "branch", "sand_pile"],
		"beach": ["tree_trunk", "boulder", "duck", "sand_fox", "tuna", "branch"],
		"bridge": ["duck", "tuna", "branch"],
		"city": ["trash_bin", "washing_machine"],
		"village": ["trash_bin", "washing_machine", Hazards.COW_PAT],
		"swamp": ["tree_trunk", "boulder", "duck", "branch"],
		"jungle": ["tree_trunk", "boulder", "duck", "branch"],
	}
	for biome: String in by_biome:
		var expected: Array = universal + by_biome[biome]
		for animal in [false, true]:
			var pool: Array = by_biome[biome].filter(func(kind): return Hazards.DEFINITIONS[kind].get("bumper", false) == animal)
			if pool.is_empty():
				pool.append(Hazards.DELIVERY_BOX)
			var themed := {}
			for roll in pool.size():
				themed[Hazards.themed(biome, roll, animal)] = true
			_check(pool.all(func(kind): return themed.has(kind)),
				"Les cases de décor et d’animaux utilisent toutes les variantes de " + biome)
		var draw_count := 100 * expected.size() * (expected.size() - Hazards.BREAKDOWNS.size())
		var seen: Dictionary[String, int] = {}
		for roll in draw_count:
			var kind := Hazards.pick(biome, roll)
			seen[kind] = seen.get(kind, 0) + 1
		_check(seen.size() == expected.size() and expected.all(func(kind: String): return seen.has(kind)),
			"Les obstacles autorisés apparaissent uniquement dans le paysage prévu : " + biome)
		for kind: String in Hazards.BREAKDOWNS:
			_check(seen.get(kind, 0) * expected.size() * 100 == 67 * draw_count,
				"%s conserve 67 %% de sa probabilité d’apparition dans le biome %s" % [kind, biome])

	var props := RoadView.Props.new()
	var compact := [Hazards.DELIVERY_BOX, "washing_machine", "trash_bin"]
	for kind: String in Hazards.DEFINITIONS:
		if kind in Hazards.BREAKDOWNS or kind in compact or kind in RoadView.RoadCreature.SCENES:
			continue
		for sample in 36:
			var appearance := Hazards.appearance(kind, "forest", sample * 257)
			var model := props.model(kind, appearance)
			_check(model != null and _projected_width(model, appearance.yaw) >= Hazards.MINIMUM_WIDTH - 0.001,
				"Le maillage de %s couvre 80 %% de la voie dans son orientation" % kind)
	for kind: String in compact:
		var size := props.model(kind).get_aabb().size
		_check(size.is_equal_approx(Hazards.visual_size(kind)) and size.x <= 1.2 and size.z <= 1.2,
			"Le gabarit réduit de %s correspond au modèle" % kind)
	for yaw: float in Hazards.WASHER_YAWS:
		_check(cos(yaw) < -0.8, "Le hublot de la machine à laver fait face au joueur")
	for tree: String in Hazards.TREES:
		var mesh := props.model(tree)
		var footprint: Vector2 = Hazards.DEFINITIONS[tree].footprint
		_check(absf(mesh.get_aabb().size.z - 6.0) < 0.01 and is_equal_approx(2.0 * footprint.y, 6.0),
			"Le maillage et l’empreinte de %s mesurent six mètres" % tree)
		var orientations := {}
		for roll in 12:
			orientations[Hazards.appearance(tree, "forest", roll).yaw] = true
		_check(orientations.size() == 3, "Les arbres ont trois orientations")
	var trunk_size := props.model("tree_trunk").get_aabb().size
	_check(trunk_size.x <= 1.0 and trunk_size.y <= 1.0, "Le diamètre du tronc reste inférieur à un mètre")
	var shapes := {}
	for variant in Hazards.ROCK_SHAPES:
		shapes[props.model("boulder", {"shape": variant, "biome": "mesa"}).get_aabb()] = true
	_check(shapes.size() == 6 and props.model("boulder", {"biome": "snow"}) != props.model("boulder", {"biome": "mesa"}),
		"Six silhouettes et plusieurs teintes de roche sont disponibles")


func _projected_width(mesh: Mesh, yaw: float) -> float:
	var left := INF
	var right := -INF
	var c := cos(yaw)
	var s := sin(yaw)
	for surface in mesh.get_surface_count():
		var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			var lateral := vertex.x * c - vertex.z * s
			left = minf(left, lateral)
			right = maxf(right, lateral)
	return right - left


func _test_forest_firs() -> void:
	var props := RoadView.Props.new()
	var definition: Dictionary = Hazards.DEFINITIONS.fallen_fir
	var footprint: Vector2 = definition.footprint
	var selected := {}
	for sample in Hazards.FIR_VARIANTS:
		var variant: int = Hazards.appearance("fallen_fir", "forest", sample << 8).variant
		selected[variant] = true
		var scenic := PaintedMesh.course(Conifers.make("forest", variant))
		var model := props.model("fallen_fir", {"variant": variant})
		var bounds := model.get_aabb()
		var native := scenic.surface_get_arrays(0)
		var fallen := model.surface_get_arrays(0)
		_check(fallen[Mesh.ARRAY_VERTEX].size() == native[Mesh.ARRAY_VERTEX].size()
			and fallen[Mesh.ARRAY_COLOR] == native[Mesh.ARRAY_COLOR]
			and fallen[Mesh.ARRAY_TEX_UV2] == native[Mesh.ARRAY_TEX_UV2]
			and model.surface_get_material(0) == scenic.surface_get_material(0),
			"Le sapin couché réutilise le maillage peint de la Forêt")
		_check(absf(bounds.position.y) < 0.001 and absf(bounds.size.z - 6.0) < 0.01
			and bounds.size.x * 0.5 <= footprint.x + 0.001 and bounds.size.y <= definition.height + 0.001,
			"Le sapin repose au sol dans son gabarit de collision")
	_check(selected.size() == Hazards.FIR_VARIANTS, "La génération utilise les trois sapins de la Forêt")


func _test_large_hazard_placement() -> void:
	for wide_road in [false, true]:
		var sampled := Run.new(true, false, wide_road)
		var rotated := 0
		var tuna := 0
		for seed_value in range(41, 49):
			sampled.start(seed_value)
			sampled.set_route(["forest", "forest", "beach", "beach", "bridge", "bridge"])
			sampled.spawns.fill(6200.0)
			for obstacle in sampled.objects:
				if not Hazards.DEFINITIONS.has(obstacle.type):
					continue
				var yaw: float = obstacle.yaw
				if obstacle.type in Hazards.TREES and yaw != 0.0:
					rotated += 1
				if obstacle.type == "tuna":
					tuna += 1
				var half_span := Hazards.lateral_half_span(obstacle.type, yaw)
				var spacing := Run.LANE_WIDTH * cos(atan(Run.road_slope(sampled.road_z + obstacle.z)))
				var accessible := false
				for lane: int in sampled.lanes:
					if absf(obstacle.lane - lane) * spacing > half_span + Run.BUS_HALF_WIDTH:
						accessible = true
						break
				_check(accessible, "Le placement de %s laisse au moins une voie libre" % obstacle.type)
		_check(rotated > 0, "Les arbres obliques et transversaux apparaissent sur la chaussée")
		_check(tuna > 0, "Les thons apparaissent sur la chaussée à %d voies" % sampled.lanes.size())


func _test_ramp_generation() -> void:
	for wide_road in [false, true]:
		var sampled := Run.new(true, false, wide_road)
		var counts := {1: 0, 2: 0, 3: 0, 5: 0}
		# Vérifier les 100 issues possibles indépendamment des tirages du catalogue.
		for roll in 100:
			counts[sampled.spawns._ramp_width(roll)] += 1
		var generated := {}
		for seed_value in range(1, 97):
			sampled.start(seed_value)
			sampled.spawns.fill(10000.0)
			for object in sampled.objects:
				if object.type != "ramp":
					continue
				var width := int(object.get("lane_count", 1))
				generated[width] = true
				if width > 1:
					var first: float = object.lane - (width - 1) * 0.5
					_check(first == roundf(first) and int(first) in sampled.lanes
						and int(first) + width - 1 in sampled.lanes,
						"Chaque tremplin large suit des voies contiguës sur la chaussée")
		var expected := {1: 65, 2: 20, 3: 10, 5: 5} if wide_road else {1: 65, 2: 20, 3: 15}
		for width: int in expected:
			_check(counts[width] == expected[width] and generated.has(width),
				"Le tirage réserve %d %% aux tremplins de %d voies sur %d" % [expected[width], width, sampled.lanes.size()])


func _test_ramp_view() -> void:
	var road := RoadView.new()
	root.add_child(road)
	var run := Run.new(true, false, true)
	for width in [2, 3, 5]:
		run.start(41, false, -2.0)
		run.road_z = 100.0
		var center: float = -2.0 + (width - 1) * 0.5
		var ramp := {"id": 1, "type": "ramp", "lane": center, "z": 2.0, "passed": false, "lane_count": width}
		run.objects.assign([ramp])
		road.render_run(run)
		var prop: MeshInstance3D = road._visible_props.get(ramp.id)
		_check(prop != null and is_equal_approx(prop.mesh.get_aabb().size.x * prop.scale.x, width * Run.LANE_WIDTH)
			and is_equal_approx(prop.position.x, Run.road_x(run.road_z + ramp.z) + center * Run.LANE_WIDTH),
			"Le maillage du tremplin de %d voies couvre les voies prévues" % width)
		var marked := false
		for i in prop.mesh.get_surface_count():
			var marking: bool = prop.mesh.surface_get_material(i).get_meta("lens", 0) == 3
			var paint := prop.get_active_material(i) as ShaderMaterial
			_check(paint != null and (paint.get_shader_parameter("ramp_marking") == true) == marking,
				"Le balisage est réservé aux chevrons et aux bords du tremplin")
			marked = marked or marking
		_check(marked, "Le tremplin possède une surface de balisage")
		_check(road._stage.coach.rotation.x > 0.1,
			"Le bus s’incline sur le bord du tremplin de %d voies avant de décoller" % width)
	road.free()


func _test() -> void:
	_test_course()
	_test_rare_hazard_generation()
	_test_biome_obstacles()
	_test_forest_firs()
	_test_large_hazard_placement()
	_test_difficulty_density()
	_test_difficulty_tolls()

	var contacts := Contacts.new(self, _check)
	contacts.check_hazards()
	_test_ramp_generation()
	_test_ramp_view()
	contacts.check_pickups_and_penalties()
	var scene := SceneChecks.new(self, _check)
	await scene.check_scene()
	if not _failed:
		print("Objets de route, contacts et HUD vérifiés.")
	quit(1 if _failed else 0)
