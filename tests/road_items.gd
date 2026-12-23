extends SceneTree

const SkeletonCheck := preload("res://tests/skeleton_check.gd")
const Run := preload("res://arcade/run.gd")
const CoopRun := preload("res://arcade/coop_run.gd")
const Hazards := preload("res://arcade/road_hazards.gd")
const Conifers := preload("res://view/biomes/painted_conifers.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const Audio := preload("res://audio/arcade_audio.gd")
const Scene := preload("res://arcade.tscn")
const Models := preload("res://view/road_item_models.gd")
const RoadView := preload("res://view/road_view.gd")
const FRAME := 1.0 / 60.0

var _run := Run.new()
var _events: Array = []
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
				course[item.id] = [item.type, item.lane, z, item.get("lane_count", 1), item.get("speed_limit", 0)]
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
		for seed_value in range(1, 49):
			# Fixer le niveau avant le premier tirage et mesurer la même longueur de route.
			sampled._reset_start(seed_value, false, 0.0, Run.LIGHT_NOON_SECONDS, 0)
			sampled._difficulty_percent = percent
			sampled._fill_road(700.0)
			for item in sampled.objects:
				if item.z > 700.0 or item.has("pickup_type") or item.type in ["ramp", "radar"]:
					continue
				count += 1
				if item.type in ["barrier", "pothole", "rockfall"] or Hazards.DEFINITIONS.get(item.type, {}).has("damage"):
					damage += 1
		counts.append(count)
		dangers.append(damage)
		sampled._traffic._next_spawn = 0.0
		sampled._traffic.advance(sampled, 0.0, 0.0, true)
		var gap := Run.Road.metres_at_z(sampled._traffic._next_spawn)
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
			sampled._next_road_item_z = INF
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
			_check(not sampled._add_object(0.0, gate.z - sampled.road_z, "cone"),
				"Les tirages ordinaires laissent la zone de choix libre")
			sampled._next_road_item_z = gate.z + Run.Toll.CLEAR_TO + 1.0
			sampled._fill_road(250.0)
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
		"hills": ["tree_trunk", "boulder", "duck", "red_fox", "branch", Hazards.COW_PAT],
		"forest": ["tree_trunk", "fallen_fir", "boulder", "duck", "red_fox", "branch", Hazards.COW_PAT],
		"snow": ["tree_trunk", "fallen_fir", "boulder", "white_fox", "branch", Hazards.COW_PAT],
		"mesa": ["tree_trunk", "boulder", "duck", "sand_fox", "branch", Hazards.COW_PAT],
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
			sampled._fill_road(6200.0)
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


func _test_new_obstacle_contacts() -> void:
	_reset()
	_run.lane_x = 1.0
	_run._add_object(0.0, 1.0, "tree_trunk", Hazards.appearance("tree_trunk", "forest", 0))
	_run.step(FRAME, 0.0, false)
	_check(_run.health == Run.MAX_HEALTH, "Le tronc légèrement oblique laisse libre la voie adjacente")
	for tree: String in Hazards.TREES:
		_reset()
		_run.lane_x = 1.0
		_run._add_object(0.0, 1.0, tree, {"yaw": PI * 0.5})
		_run.step(FRAME, 0.0, false)
		_check(_run.health == Run.MAX_HEALTH - 0.25, "Le bout de %s atteint la voie adjacente" % tree)

	_reset()
	_run.world_heading += 0.2
	_run._add_object(0.0, 1.0, "duck")
	var duck: Dictionary = _run.objects.front()
	_run.step(FRAME, 0.0, false)
	var origin := _run.lane_x
	_check(_run.dodging and absf(origin) < 0.05 and _run.health == Run.MAX_HEALTH and _run.objects.has(duck)
		and not duck.get("collected", false) and _events.has(["bumper_contact", 0]),
		"Le canard déclenche une esquive sans déplacement instantané et reste sur la route")
	_run.step(Run.DODGE_SECONDS * 0.5, 0.0, false)
	_check(is_equal_approx(_run.lane_x, origin - 0.5) and _run.heading < -0.15,
		"À mi-esquive, le bus se met en travers à l’opposé de son mouvement")
	_run.step(Run.DODGE_SECONDS * 0.5, 0.0, false)
	_check(not _run.dodging and is_equal_approx(_run.lane_x, origin - 1.0)
		and is_zero_approx(_run.heading) and is_zero_approx(_run.steer) and _events.count(["bumper_contact", 0]) == 1,
		"Le bus se redresse une voie plus loin après un seul rebond")

	var coop := CoopRun.new()
	coop.start(98)
	var driver := coop.players[0]
	var partner := coop.players[1]
	partner.lane_x = -2.0
	driver.world_heading += 0.2
	driver.objects.clear()
	driver._add_object(-1.0, 1.0, "red_fox")
	coop.step(FRAME, [Vector4.ZERO, Vector4.ZERO])
	_check(driver.dodging and not partner.dodging and driver.lane_x < -0.95,
		"Le renard déclenche le dérapage du seul bus touché")
	for frame in roundi(Run.DODGE_SECONDS / FRAME):
		coop.step(FRAME, [Vector4.ZERO, Vector4.ZERO])
	_check(not driver.dodging and absf(driver.lane_x) < 0.05 and partner.lane_x < -1.98 and driver.health == Run.MAX_HEALTH,
		"Le rebond change de côté si le deuxième bus occupe la voie préférée")

	_reset()
	_run._add_object(0.0, 1.0, Hazards.COW_PAT)
	_run._add_object(0.0, 1.0, Hazards.DELIVERY_BOX)
	_run.step(FRAME, 0.0, false)
	_check(_run.health == Run.MAX_HEALTH and _run.tire_tracks.remaining == 50.0
		and _events.has(["delivery_box_hit", 0]), "Le carton et la bouse sont inoffensifs et seule la bouse salit les pneus")
	for tick in 240:
		_run.step(FRAME, 0.12 if tick < 70 else -0.13, false)
		if _run.tire_tracks.remaining == 0.0:
			break
	var marked_metres := 0.0
	for mark: PackedVector2Array in _run.tire_tracks.marks:
		marked_metres += 0.5 * (mark[0].distance_to(mark[2]) + mark[1].distance_to(mark[3]))
	_check(_run.tire_tracks.remaining == 0.0 and absf(marked_metres - 50.0) < 0.15,
		"Les deux traces suivent les pneus pendant cinquante mètres et s’arrêtent")


func _test_road_creatures() -> void:
	var road := RoadView.new()
	root.add_child(road)
	_reset()
	for kind: String in Hazards.DEFINITIONS:
		if not Hazards.DEFINITIONS[kind].get("bumper", false):
			continue
		_run.objects.clear()
		_run._add_object(0.0, 12.0, kind, {"yaw": PI * 0.5})
		var item: Dictionary = _run.objects.front()
		_run.time = 0.35
		road.set_reduced_motion(false)
		road._update_props(_run)
		var prop := road._visible_props[item.id] as RoadView.RoadCreature
		_check(prop != null and prop.skin != null and prop.get_node(prop.skeleton) == prop.rig,
			"Le modèle de %s est articulé" % kind)
		if not prop or not prop.skin:
			continue
		var bounds := Transform3D(Basis.from_scale(prop.scale), Vector3.ZERO) * prop.mesh.get_aabb()
		var base := bounds.get_center() - Vector3.UP * 0.5 * bounds.size.y
		_check(prop.mesh == road._props.model(kind) and base.length() < 0.001
			and bounds.size.is_equal_approx(Hazards.visual_size(kind)), "Le gabarit au repos de %s correspond au contact" % kind)
		_check(bounds.size.z >= 0.25 * Run.LANE_WIDTH,
			"%s occupe au moins un quart de voie" % kind)
		var first := SkeletonCheck.poses(prop.rig)
		var place := prop.transform
		_run.time += 0.4
		road._update_props(_run)
		_check(prop.transform == place and first != SkeletonCheck.poses(prop.rig), "%s bouge sur place" % kind)
		_run.time = 0.35
		road._update_props(_run)
		_check(first == SkeletonCheck.poses(prop.rig), "La pose de %s se rejoue à temps égal" % kind)
		for yaw: float in [PI * 0.5, -PI * 0.5]:
			item.yaw = yaw
			if kind == "tuna":
				_check(is_equal_approx(bounds.size.z, Run.LANE_WIDTH)
					and is_equal_approx(2.0 * Hazards.lateral_half_span(kind, yaw), Run.LANE_WIDTH),
					"Le thon de profil et son empreinte occupent exactement une voie au repos")
			for distance: float in [12.0, 52.0]:
				item.z = distance
				road._update_props(_run)
				# Annuler seulement la tangente de la route, en conservant l’échelle et le sens de l’animal.
				var tangent := atan(_run.road_slope(_run.road_z + distance))
				var lateral := Basis(Vector3.UP, tangent) * prop.basis
				var pose := SkeletonCheck.bounds(prop, prop.rig, Transform3D(lateral, Vector3.ZERO))
				if kind == "tuna":
					_check(absf(pose.size.x - Run.LANE_WIDTH) <= 0.04 * Run.LANE_WIDTH,
						"Le battement de la queue du thon préserve la largeur de la silhouette")
				_check(pose.size.x >= Hazards.MIN_CREATURE_WIDTH and absf(pose.position.y) < 0.01,
					"%s couvre un quart de voie et garde un appui sur la chaussée" % kind)
		road.set_reduced_motion(true)
		road._update_props(_run)
		var still := SkeletonCheck.poses(prop.rig)
		_run.time += 1.0
		item.z = 8.0
		road._update_props(_run)
		_check(still == SkeletonCheck.poses(prop.rig) and still != first, "%s respecte les animations réduites" % kind)
	road.free()


func _test_creature_contacts() -> void:
	for kind: String in RoadView.RoadCreature.SCENES:
		var size := Hazards.visual_size(kind)
		for yaw: float in [PI * 0.5, -PI * 0.5]:
			_reset()
			var angle := atan(_run.road_slope(_run.road_z))
			_run.world_heading = angle
			_run._add_object(0.0, 0.0, kind, {"yaw": yaw})
			var item: Dictionary = _run.objects.front()
			var x := _run.road_x(_run.road_z)
			var edge := Run.BUS_HALF_WIDTH + 0.5 * size.z
			_run._check_contact(item, x + (edge + 0.01) / cos(angle), 0.0, 0.0)
			_check(not item.passed, "Le bus peut frôler %s sans rebondir" % kind)
			_run.jump_height = size.y + 0.01
			_run._check_contact(item, x, 0.0, 0.0)
			_check(not item.passed, "Le bus peut sauter au-dessus de %s" % kind)
			_run.jump_height = 0.0
			_run._check_contact(item, x + (edge - 0.01) / cos(angle), 0.0, 0.0)
			_check(item.passed and _events.has(["bumper_contact", 0]), "Le bord de %s déclenche le rebond" % kind)


func _test_cow_pat_flies() -> void:
	var pat := RoadView.Props.new().make_prop(Hazards.COW_PAT)
	var swarm := pat.get_node("CowPatFlies")
	var fly := swarm.get_child(0) as Node3D
	swarm.render_swarm(0.0, 17, false)
	var start := fly.position
	swarm.render_swarm(0.52, 17, false)
	_check(fly.position != start and fly.position.y > pat.mesh.get_aabb().end.y,
		"Les mouches volent au-dessus de la bouse")
	swarm.render_swarm(8.0, 17, true)
	_check(fly.position == start, "Le réglage d’animations réduites immobilise l’essaim")
	pat.free()


func _test_ramp_generation() -> void:
	for wide_road in [false, true]:
		var sampled := Run.new(true, false, wide_road)
		var counts := {1: 0, 2: 0, 3: 0, 5: 0}
		var total := 0
		for seed_value in range(1, 97):
			sampled.start(seed_value)
			sampled._fill_road(10000.0)
			for object in sampled.objects:
				if object.type != "ramp":
					continue
				var width := int(object.get("lane_count", 1))
				total += 1
				counts[width] += 1
				if width > 1:
					var first: float = object.lane - (width - 1) * 0.5
					_check(first == roundf(first) and int(first) in sampled.lanes
						and int(first) + width - 1 in sampled.lanes,
						"Chaque tremplin large suit des voies contiguës sur la chaussée")
		var expected := {1: 0.65, 2: 0.20, 3: 0.10, 5: 0.05} if wide_road else {1: 0.65, 2: 0.20, 3: 0.15}
		for width: int in expected:
			var rate := float(counts[width]) / total
			_check(absf(rate - float(expected[width])) < 0.025,
				"La fréquence des tremplins de %d voies sur %d est de %.1f %%" % [width, sampled.lanes.size(), rate * 100.0])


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


func _reset() -> void:
	_run.start(41)
	_run.objects.clear()
	_run.traffic.clear()
	_events.clear()


func _spawn(kind: String, z := 0.1, lane := 0.0) -> Dictionary:
	var object := {"id": _run.objects.size(), "type": kind, "lane": lane, "z": z, "passed": false}
	_run.objects.append(object)
	return object


func _test_pickups() -> void:
	_reset()
	_run.speed = 300.0
	_spawn("ticket", 7.0)
	_run.step(0.2, 0.0, false)
	_check(_run.objects.is_empty() and _events == [["ticket", 126]] and _run.score == floori(_run.distance) + 126,
		"Le ticket est collecté une seule fois à grande vitesse")
	_spawn("shield", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_check(_run.shield_active and _events.back() == ["shield", 55], "Le bouclier est équipé et rapporte 50 points à ×1,1")
	for i in 60:
		_run.objects.clear()
		_run.traffic.clear()
		_run.step(0.2, 0.0, false)
	_check(_run.shield_active, "Le bouclier reste équipé au fil de la course")
	_spawn("shield", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_run.rocket_grace = 1.0
	_spawn("pothole", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_check(_run.shield_active and not _run.flat and _run.health == 3.0, "La fusée protège en priorité")
	_run.rocket_grace = 0.0
	_spawn("pothole", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_check(not _run.shield_active and _run.health == 3.0 and not _run.flat and _events.back() == ["shield_used", 0],
		"Le bouclier empêche la perte de cœur et la crevaison")
	_spawn("barrier", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_check(_run.health == 2.75, "Deux boucliers ramassés donnent une seule protection")
	_reset()
	_spawn("shield")
	_run.step(FRAME, 0.0, false)
	_run.health = 0.5
	_run._traffic.add_vehicle("bus", -1, _run.lane_x, 1.0)
	_run.step(FRAME, 0.0, false)
	_check(not _run.shield_active and _run.health == 0.5 and _run.phase == "driving" and _events.back() == ["shield_used", 0],
		"Le bouclier absorbe aussi un choc de bus qui aurait terminé la course")
	_check(_run.combo_hundredths == 105, "Le bouclier préserve le combo avec les cœurs")
	_spawn("shield", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_run._traffic.add_vehicle("car", 1, _run.lane_x, 1.0)
	_run.step(FRAME, 0.0, false)
	_check(not _run.shield_active and _run.health == 0.5 and _events.back() == ["shield_used", 0],
		"Le bouclier absorbe aussi un accrochage avec une voiture")
	_spawn("shield", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_reset()
	_check(not _run.shield_active and _run.score == 0, "Rejouer réinitialise le bouclier")


func _test_radar() -> void:
	_reset()
	_run.distance = 250.0
	_run.speed = 95.0
	_run.combo_hundredths = 285
	_spawn("radar").speed_limit = 90
	_run.step(0.2, 0.0, false)
	_check(_events == [["speeding", -100]] and _run.score == floori(_run.distance) - 100
		and _run.health == 3.0 and _run.combo_hundredths == 135,
		"Un excès de vitesse retire 100 points et 1,5 au combo une seule fois")
	_reset()
	_run.speed = 92.0
	_spawn("radar", 23.0).speed_limit = 40
	for i in 16:
		_run.step(0.2, 0.0, true)
	_check(_events == [["radar_clear", 100]] and _run.score == floori(_run.distance) + 100
		and _run.combo_hundredths == 125, "Freiner avant le radar rapporte 80 points à ×1,25")
	_reset()
	_run.speed = 65.4
	_spawn("radar", 0.001)
	_run.step(0.001, 0.0, false)
	_check(_events == [["radar_clear", 100]], "Le radar suit la vitesse entière affichée au compteur")
	_reset()
	_run.speed = 92.0
	_spawn("radar", 0.1, 1.0)
	_run.step(0.2, 0.0, false)
	_check(_events.is_empty() and _run.score == floori(_run.distance) and _run.combo_hundredths == 100,
		"Le radar mesure la vitesse de sa propre voie")
	_reset()
	_run.distance = 33.0
	_run.speed = 94.0
	_run.combo_hundredths = 145
	_spawn("radar")
	_run.step(FRAME, 0.0, false)
	_check(_run.score == 0 and _events == [["speeding", -33]] and _run.combo_hundredths == 100,
		"Une amende respecte les planchers du score et du combo et signale les points réellement retirés")
	for lane_count in [2, 3]:
		for lane in Run.LANES:
			_reset()
			_run.lane_x = lane
			_run.speed = 65.0
			var radar := _spawn("radar", 0.1, -0.5 if lane_count == 2 else 0.0)
			radar.lane_count = lane_count
			radar.speed_limit = 70
			_run.step(0.2, 0.0, false)
			var expected := [["radar_clear", 100]] if lane_count == 3 or lane <= 0 else []
			_check(_events == expected, "Un radar de %d voies contrôle la voie %d si elle est couverte" % [lane_count, lane])


func _test_radar_jump() -> void:
	for spring in [false, true]:
		_reset()
		_run._next_road_item_z = INF
		_run._traffic._next_spawn = INF
		_run.distance = 500.0
		_run.speed = 80.0
		_run.target_speed = 80.0
		_run.spring_ready = spring
		_spawn("ramp")
		var radar := _spawn("radar", 16.0)
		radar.speed_limit = 70
		for tick in 60:
			_run.step(FRAME, 0.0, false)
			if radar.passed:
				break
		var radar_top := Models.model("radar", radar).get_aabb().end.y
		_check(radar.passed and _run.jump_height > 0.0 and (_run.jump_height > radar_top) == spring,
			"Le saut simple et le saut avec ressort passent de part et d’autre du haut du portique")
		var expected := [["spring_jump", 220]] if spring else [["jump", 110], ["speeding", -100]]
		_check(_events == expected, "Le radar sanctionne uniquement le bus qui passe sous le haut du portique")


func _test_rockfall() -> void:
	_reset()
	_run.health = 0.5
	var rock := _spawn("rockfall")
	_run.step(FRAME, 0.0, false)
	_check(_run.health == 0.0 and _run.phase == "stopping" and _events == [["rockfall", 0]],
		"Un éboulis coûte un demi-cœur et peut terminer la course")
	_check(rock.passed and not rock.collected, "L’éboulis reste sur la route après le choc")
	_reset()
	_run.speed = 93.0
	_spawn("ramp")
	rock = _spawn("rockfall", 14.0)
	for i in 12:
		_run.step(0.1, 0.0, false)
	_check(rock.passed and _run.health == 3.0 and ["jump", 110] in _events and ["dodge", 11] in _events
		and _run.combo_hundredths == 110, "Un saut assez haut franchit l’éboulis sans gain de combo supplémentaire")


func _test_hypnosis() -> void:
	_reset()
	_run._next_road_item_z = INF
	_run._traffic._next_spawn = INF
	_spawn("hypnosis")
	_run.step(FRAME, 0.0, false)
	var contact_distance := _run.distance
	_check(_events == [["hypnosis", 0]] and is_equal_approx(_run.hypnosis_distance_remaining, 150.0),
		"Le premier contact lance 150 mètres d’hypnose")
	_run.step(FRAME, 1.0, false, 1.0)
	_check(_run.steer < 0.0 and _run.depth_offset == 0.0 and _run.target_speed < 70.0 and _run.braking,
		"Droite et avant deviennent gauche et arrière avec freinage à la butée proche")
	var previous_target := _run.target_speed
	_run.step(0.2, -1.0, false, -1.0, true)
	_check(_run.steer > 0.0 and _run.depth_offset == Run.SOLO_DEPTH_OFFSET and _run.target_speed > previous_target
		and not _run.braking, "Gauche et arrière deviennent droite et avant avec hausse de la consigne en butée")
	previous_target = _run.target_speed
	_run.step(FRAME, 0.0, true)
	_check(_run.depth_offset == Run.SOLO_DEPTH_OFFSET and _run.target_speed > previous_target and not _run.braking,
		"Le bouton de frein commande l’avance et augmente la consigne en butée sous hypnose")
	_run.speed = 0.0
	_run.target_speed = 0.0
	var distance_left := _run.hypnosis_distance_remaining
	_run.step(0.2, 0.0, false)
	_check(_run.hypnosis_distance_remaining == distance_left, "Le compteur d’hypnose reste fixe à l’arrêt")
	_run.speed = 70.0
	_run.target_speed = 70.0
	_drive_until_distance(contact_distance + 149.0)
	_check(_run.hypnosis_distance_remaining > 0.0, "L’hypnose dure encore juste avant les 150 mètres")
	_drive_until_distance(contact_distance + 150.0)
	_run.step(FRAME, 1.0, false, 1.0)
	_check(_run.hypnosis_distance_remaining == 0.0 and _run.steer > 0.0 and _run.depth_offset == Run.SOLO_DEPTH_OFFSET
		and not _run.braking and _run.target_speed > 70.0,
		"Les commandes retrouvent leur sens après les 150 mètres")

	_reset()
	_spawn("hypnosis")
	_run.step(FRAME, 0.0, false)
	_run.road_z = Run.Road.stop_z(1) - 80.0
	_run.step(FRAME, 0.0, true, -1.0, true)
	_check(_run.phase == "driving", "Les commandes de frein inversées ne demandent pas l’arrêt au quai")
	_run.step(FRAME, 0.0, false, 1.0)
	_check(_run.phase == "pulling_in", "Sous hypnose, une pression sur l’accélérateur peut demander le quai")
	_reset()
	_check(_run.hypnosis_distance_remaining == 0.0, "Le départ suivant efface l’hypnose")


func _test_stop_sign() -> void:
	_reset()
	_run._next_road_item_z = INF
	_run._traffic._next_spawn = INF
	_run.speed = Run.ROCKET_SPEED
	_run.rocket_remaining = 100.0
	_spawn("stop_sign")
	_run.step(0.01, 0.0, false)
	_check(_events == [["stop_sign", 0]] and _run.rocket_remaining == 0.0 and _run.braking,
		"Le STOP annule la propulsion et enclenche immédiatement le freinage")
	for i in 119:
		_run.step(FRAME, 0.0, false, 1.0)
	_check(_run.speed > 0.0 and _run.braking, "Le bus roule encore juste avant les deux secondes")
	_run.step(FRAME, 0.0, false, 1.0)
	_check(is_zero_approx(_run.speed) and _run.health == Run.MAX_HEALTH and _run.phase == "driving",
		"Le STOP immobilise le bus en deux secondes même avec l’accélérateur enfoncé")
	_run.step(FRAME, 0.0, false)
	_check(_run.speed > 0.0 and not _run.braking and _events == [["stop_sign", 0]],
		"Le régulateur remet le bus en marche après l’arrêt complet")
	_reset()
	_spawn("stop_sign", 0.1, 1.0)
	_run.step(FRAME, 0.0, false)
	_check(not _run.braking and _events.is_empty(), "Le STOP laisse passer le bus dans une autre voie")


func _test_combo() -> void:
	_reset()
	_run.combo_hundredths = 105
	_spawn("barrier", -4.6, -1.0)
	_spawn("oil", -4.6, 1.0)
	_spawn("ticket", -4.6, 1.0)
	_run.step(FRAME, 0.0, false)
	_check(_run.combo_hundredths == 105 and _events == [["dodge", 22]],
		"Deux obstacles esquivés dans le même sous-pas rapportent chacun 11 points, sans gain de combo")
	_run.step(0.2, 0.0, false)
	_check(_run.combo_hundredths == 105 and _events.size() == 1 and _run.score == floori(_run.distance) + 22,
		"Chaque obstacle compte une fois et les mètres gardent leur valeur")
	_spawn("cone", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_check(_run.combo_hundredths == 105 and _events.back() == ["cone", 0], "Un cône sans perte de vie préserve le combo")

	_spawn("rocket", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_check(_run.rocket_remaining == 0.0 and _run.combo_hundredths == 110 and _events.back() == ["rocket", 0],
		"La fusée fait monter le combo au ramassage")
	_check(_run.release_spell() and _run.rocket_remaining == 400.0 and _events.back() == ["spell_rocket", 0],
		"La commande déclenche les 400 mètres sans nouveau gain")
	_run.rocket_remaining = 0.0
	_run._shoulder_metres = 8.0
	var earned_points := _run.score - floori(_run.distance)
	_spawn("barrier", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_check(_run.health == 2.75 and _run.combo_hundredths == 100 and _run._shoulder_metres == 0.0
		and _run.score - floori(_run.distance) == earned_points, "Un dégât réinitialise le combo et préserve les points acquis")
	_spawn("ticket", 0.1, _run.lane_x)
	_run.step(FRAME, 0.0, false)
	_check(_run.combo_hundredths == 105 and _events.back() == ["ticket", 126], "Le premier bonus après un choc repart de ×1,0")
	_reset()
	_check(_run.combo_hundredths == 100 and _run.score == 0, "Une nouvelle course repart à ×1,0")


func _test_lap_combo() -> void:
	for full_life in [true, false]:
		_reset()
		_run._next_road_item_z = INF
		_run._traffic._next_spawn = INF
		_run.health = Run.MAX_HEALTH if full_life else Run.MAX_HEALTH - 0.25
		_run.combo_hundredths = 125
		_run.road_z = Run.Road.z_for_lap(2) - 0.1
		_run.world_heading = atan(Run.road_slope(_run.road_z))
		_run.step(FRAME, 0.0, false)
		_run.step(FRAME, 0.0, false)
		var expected_combo := 135 if full_life else 125
		var expected_points := 338 if full_life else 313
		_check(_run.lap == 2 and _run.combo_hundredths == expected_combo and _events == [["lap", expected_points]],
			"La borne rapporte 250 points de base et 0,1 au combo seulement avec tous les cœurs")


func _test_grounded_props() -> void:
	_reset()
	var road := RoadView.new()
	root.add_child(road)
	var camera := road._stage.camera
	camera.look_at_from_position(Vector3(0, 5, 0), Vector3(0.3, 5, -1))
	for kind: String in ["cone", "barrier", "hypnosis", "stop_sign", "rockfall", "jackie_hotdog", "broken_bus", "broken_car"]:
		_run._add_object(0.0, 8.0, kind)
	_run._add_shoulder_hazard(1.0, 8.0, "barrier")
	for distance: float in [8.0, 90.0]:
		for object in _run.objects:
			object.z = distance
		road._update_props(_run)
		for object in _run.objects:
			var prop: MeshInstance3D = road._visible_props[object.id]
			var bounds := RoadView.TrafficView._geometry_bounds(prop)
			var foot := prop.to_global(Vector3.UP * bounds.position.y)
			var level := RoadView.TerrainGrid.GROUND_Y if object.get("shoulder", false) else 0.0
			var normal := Vector3.UP - RoadView.Biomes.ground_bend_gradient(foot, camera)
			_check(absf(foot.y - level - RoadView.Biomes.ground_bend(foot, camera)) < 0.001
				and prop.global_basis.y.angle_to(normal) < 0.001,
				"%s suit la chaussée à %.0f m" % [object.type, distance])
	road.free()


func _test_shoulder_hazard() -> void:
	_reset()
	var shoulder := (_run.road_half_width + _run.drivable_half_width) * 0.5 / Run.LANE_WIDTH
	_run._add_object(shoulder, -4.6, "barrier", {"shoulder": true})
	var barrier: Dictionary = _run.objects.back()
	_run.step(FRAME, 0.0, false)
	_check(barrier.get("shoulder", false) and barrier.passed and _events.is_empty() and _run.combo_hundredths == 100,
		"Rester sur la chaussée en passant un obstacle d’accotement préserve le combo")
	_run.lane_x = barrier.lane
	barrier.z = 0.1
	barrier.passed = false
	_run.step(FRAME, 0.0, false)
	_check(_run.health == 2.75 and _events == [["barrier", 0]], "Une collision sur l’accotement coûte un quart de cœur")


func _drive_until_distance(target: float) -> void:
	for tick in 600:
		if _run.distance >= target:
			return
		_run.step(FRAME, 0.0, false)
	_check(false, "Le bus atteint %.1f mètres" % target)


func _test_shoulder_combo() -> void:
	_reset()
	_run._next_road_item_z = INF
	_run._traffic._next_spawn = INF
	_run.combo_hundredths = 130
	_run.lane_x = 1.7
	_drive_until_distance(6.0)
	_check(_run.shoulder_contact > 0.0 and _run.combo_hundredths == 130, "Six mètres sur l’accotement ne suffisent pas")

	_run.lane_x = 0.0
	_run.world_heading = atan(Run.road_slope(_run.road_z))
	_drive_until_distance(_run.distance + 12.0)
	_check(_run.shoulder_contact == 0.0 and _run.combo_hundredths == 130, "Les mètres sur la chaussée ne sont pas comptés")

	_run.lane_x = 1.7
	_run.world_heading = atan(Run.road_slope(_run.road_z))
	_drive_until_distance(_run.distance + 5.0)
	_check(_run.combo_hundredths == 120 and _run.score == floori(_run.distance),
		"Les mètres d’accotement se cumulent et retirent un dixième sans toucher au score")
	_drive_until_distance(_run.distance + 33.0)
	_check(_run.combo_hundredths == 100, "Le combo s’arrête à ×1,0 après plusieurs tranches de dix mètres")

	_reset()
	_run.combo_hundredths = 120
	_run._shoulder_metres = 9.9
	_run.lane_x = 1.1
	_run.world_heading = atan(Run.road_slope(_run.road_z)) + 0.22
	_run.step(FRAME, 0.0, false)
	_check(_run.shoulder_contact > 0.0 and _run.shoulder_contact < 0.25
		and _run.rear_wheels.all(func(wheel: Dictionary) -> bool: return wheel.contact == 0.0)
		and _run.combo_hundredths == 110, "Un seul pneu avant qui mord sur l’accotement suffit")

	_reset()
	_run.lane_x = 1.7
	_run.speed = Run.ROCKET_SPEED
	_run.rocket_remaining = 100.0
	_run._take_off()
	_drive_until_distance(20.0)
	_check(_run.jump_height > 0.0 and _run.shoulder_contact == 0.0 and _run.combo_hundredths == 110,
		"Vingt mètres au-dessus de l’accotement ne coûtent aucun dixième")


func _test_scene() -> void:
	var arcade := Scene.instantiate()
	var temp := OS.get_temp_dir().path_join("bs4-road-items-%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(temp)
	arcade.storage_dir = temp
	root.add_child(arcade)
	arcade.set_physics_process(false)
	arcade.screen = arcade.Screen.DRIVING
	arcade._show_drive()
	var run: Run = arcade.run
	run.start(41)
	run.speed = 55.0
	run.objects.clear()
	var types := ["ticket", "shield", "radar", "rockfall"] + Run.RARE_HAZARDS + ["alien"]
	for i in types.size():
		run.objects.append({"id": i, "type": types[i], "lane": 0.0, "z": 24.0 + i * 12.0, "passed": false})
	run.objects[2].merge({"lane_count": 3, "speed_limit": 60})
	run.objects.append({"id": types.size(), "type": "radar", "lane": 0.5, "z": 108.0, "passed": false,
		"lane_count": 2, "speed_limit": 90})
	var oil_id := types.size() + 1
	run.objects.append({"id": oil_id, "type": Run.OIL_SPILL, "lane": 1.0, "z": 17.0, "passed": false})
	var road := arcade.get_node("Road")
	road.render_run(run)
	for kind: String in Run.FOOTPRINTS.keys() + ["ramp", "radar"]:
		var mesh: Mesh = road._props.model(kind)
		_check(mesh != null and mesh.get_surface_count() > 0 and mesh.get_aabb().size.length_squared() > 0.0,
			"Le modèle de route est disponible pour " + kind)
	var slick: MeshInstance3D = road._visible_props.get(oil_id)
	_check(slick != null and slick.mesh is ArrayMesh and slick.mesh != road._props.model("oil")
		and slick.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		and slick.mesh.get_aabb().size.y < 0.10, "La flaque d’huile a un maillage plat distinct de l’eau")
	var minimum_depth := {"shield": 0.35, "hypnosis": 0.5, "alien": 0.6, "stop_sign": 0.3}
	for i in types.size():
		var prop: MeshInstance3D = road._visible_props.get(i)
		var surfaces := 3 if types[i] == "radar" else 2
		_check(prop != null and prop.mesh != null and prop.mesh.get_surface_count() == surfaces,
			"Maillage et signalétique affichés pour " + types[i])
		if types[i] in minimum_depth and prop != null and prop.mesh != null:
			_check(_prop_body_depth(prop.mesh, types[i] == "stop_sign") > minimum_depth[types[i]],
				"Le corps présente du relief pour " + types[i])
	var radar: MeshInstance3D = road._visible_props[2]
	var other_radar: MeshInstance3D = road._visible_props[types.size()]
	var radar_mesh := radar.mesh
	var bounds := radar_mesh.get_aabb()
	_check(bounds.size.y > 4.0 and bounds.size.x > 3.0 * Run.LANE_WIDTH
		and is_equal_approx(bounds.size.x - other_radar.mesh.get_aabb().size.x, Run.LANE_WIDTH),
		"Le portique s’élargit d’une voie sans changer sa hauteur")
	var status := Models.RADAR_STATUS_SURFACE
	_check(radar.get_surface_override_material(status) != null, "Le radar est vert en dessous de sa limite")
	run.speed = 90.0
	road.render_run(run)
	_check(radar.get_surface_override_material(status) == null and radar.mesh == radar_mesh
		and other_radar.get_surface_override_material(status) != null,
		"À 90 km/h, le radar à 60 passe au rouge et celui à 90 reste vert")
	var flash := arcade.get_node("%RadarFlash") as ColorRect
	_check(not flash.visible, "Le radar ne flashe pas avant le franchissement")
	run.distance = 250.0
	run.objects[2].z = 0.1
	run.objects[2].lane = -1.0
	arcade._physics_process(FRAME)
	_check(arcade.get_node("%Notice").text == "Radar · Excès de vitesse · −100 pts", "Le HUD affiche le score retiré")
	_check(arcade.get_node("%ScoreGains").get_child_count() == 0,
		"Ni les mètres ni la pénalité du radar ne font apparaître de gain")
	var camera: Camera3D = road._stage.camera
	var projected := camera.unproject_position(radar.to_global(Vector3(0, Models.RADAR_PANEL_Y, 0.32)))
	var origin: Vector2 = flash.material.get_shader_parameter("origin")
	_check(flash.visible and origin.is_equal_approx((projected / flash.size).clamp(Vector2.ZERO, Vector2.ONE)),
		"L’éclair part du portique en excès, sur la gauche de la route")
	flash._process(0.0)
	flash._process(0.25)
	_check(not flash.visible, "L’éclair s’efface en moins d’un quart de seconde")
	arcade.get_node("%Notice").reset_notices()
	run.objects[1].z = 0.1
	arcade._physics_process(FRAME)
	_check(arcade.get_node("%Notice").text == "Bouclier activé · +53 pts"
		and arcade.get_node("%Effect").text == "Bouclier actif", "Le HUD annonce la protection dès le ramassage")
	var combo = arcade.get_node("%Combo")
	_check(combo.get_node("Value").text == "×1,05" and combo._gain_text == "+0,05",
		"Le ramassage actualise le multiplicateur et affiche le gain")
	_test_shield_effect(arcade, road, run)
	_test_bumper_feedback(arcade, run)
	_test_score_gains(arcade, run)
	var options := arcade.get_node("%CabinetOptions")
	options._change("reduced_motion", true)
	arcade.get_node("%Notice").reset_notices()
	run.start(41)
	run.distance = 250.0
	run.objects.assign([{"id": 0, "type": "radar", "lane": 0.0, "z": 0.1, "passed": false, "speed_limit": 40}])
	arcade._physics_process(FRAME)
	_check(not flash.visible and arcade.get_node("%Notice").text == "Radar · Excès de vitesse · −100 pts",
		"Les animations réduites conservent l’avis d’excès sans afficher l’éclair")
	run._encounter({"type": "ticket"})
	arcade._render_drive_road(run)
	var gain: Label = arcade.get_node("%ScoreGains").get_child(0)
	var position := gain.position
	run.time += 0.6
	arcade._render_drive_road(run)
	_check(gain.is_visible_in_tree() and gain.position.is_equal_approx(position) and gain.scale == Vector2.ONE,
		"Les animations réduites conservent le montant sans grossissement ni dérive")
	arcade.queue_free()
	await create_timer(0.35).timeout
	for filename in DirAccess.get_files_at(temp):
		DirAccess.remove_absolute(temp.path_join(filename))
	DirAccess.remove_absolute(temp)


func _test_score_gains(arcade: Node, run: Run) -> void:
	var gains := arcade.get_node("%ScoreGains")
	arcade._reset_run_ui()
	_check(gains.get_child_count() == 0, "Les gains de la course précédente sont effacés au départ")
	run.start(41)
	run.objects.clear()
	run._add_object(0.0, 0.1, "ticket")
	run._add_object(1.0, -4.6, "barrier")
	run._add_object(-1.0, -4.6, "oil")
	arcade._physics_process(FRAME)
	_check(gains.get_child_count() == 2, "Un ramassage et deux esquives groupées ont chacun leur montant")
	if gains.get_child_count() != 2:
		return
	var ticket: Label = gains.get_child(0)
	var dodge: Label = gains.get_child(1)
	_check(ticket.text == "+126pts" and dodge.text == "+22pts" and not ticket.get_rect().intersects(dodge.get_rect()),
		"Les deux gains intègrent le combo et apparaissent de part et d’autre du bus")
	_check(ticket.get_theme_color("font_color") == Color.WHITE and dodge.get_theme_color("font_color") == Color.WHITE,
		"Les petits et les gros gains s’affichent en blanc")
	gains.add_gain(run, 50)
	var medium: Label = gains.get_child(2)
	_check(dodge.get_theme_font_size("font_size") < medium.get_theme_font_size("font_size")
		and medium.get_theme_font_size("font_size") < ticket.get_theme_font_size("font_size")
		and ticket.get_theme_font_size("font_size") == 40,
		"La taille progresse de 22 à 50 points et conserve son maximum pour le ticket de 126 points")
	var road := arcade.get_node("Road")
	var side: int = ticket.side
	var start := run.time
	var initial: Vector2 = ticket.position + ticket.pivot_offset - road.score_anchor(run, side)
	run.lane_x = 1.0
	run.time = start + 0.75
	arcade._render_drive_road(run)
	var drift: Vector2 = ticket.position + ticket.pivot_offset - road.score_anchor(run, side)
	_check(initial.x * side > 0.0 and (drift.x - initial.x) * side > 0.0 and absf(drift.y) < 20.0,
		"Le gain suit le changement de voie et s’éloigne du flanc choisi")
	run.time = start + 1.3
	arcade._render_drive_road(run)
	_check(ticket.modulate.a > 0.0 and ticket.modulate.a < 1.0, "Le gain s’estompe en fin de parcours")
	run.time = start + 1.5
	arcade._render_drive_road(run)
	_check(gains.get_child_count() == 0, "Les gains disparaissent après 1,5 s de course")

	run.start(41)
	run.objects.clear()
	run.speed = 90.0
	run._take_off()
	run.step(0.15, 1.0, false)
	arcade._render_drive_road(run)
	_check(gains.get_child_count() == 2 and gains.get_child(0).text == "+110pts" and gains.get_child(1).text == "+58pts",
		"Le saut et le tonneau affichent chacun leur gain une seule fois")
	var coach: Node3D = road._stage.coach
	var pivot := coach.to_global(Vector3.UP * float(road._stage.model.height) * 0.5)
	var camera: Camera3D = road._stage.camera
	var middle: Vector2 = (road.score_anchor(run, -1) + road.score_anchor(run, 1)) * 0.5
	_check(absf(middle.x - camera.unproject_position(pivot).x) < 1.0,
		"Pendant le tonneau, les gains restent centrés sur l’axe de rotation du bus")
	arcade._reset_run_ui()


func _test_bumper_feedback(arcade: Node, run: Run) -> void:
	run.start(41)
	run.objects.clear()
	run.traffic.clear()
	var notice := arcade.get_node("%Notice")
	var hits := ["bumper", "barrier", "rockfall", "rockfall"]
	var protection := [1.0, 0.75, 0.25, 0.0]
	for i in hits.size():
		notice.reset_notices()
		run._add_object(run.lane_x, 1.0, hits[i])
		arcade._physics_process(FRAME)
		_check(run.bumper_health == protection[i], "Le pare-choc absorbe la part prévue du choc.")
		match i:
			1, 2:
				_check(run.health == Run.MAX_HEALTH and run.combo_hundredths == 105
					and notice.text.ends_with("Pare-choc touché"),
					"Un choc absorbé signale le pare-choc et préserve le combo.")
			3:
				_check(run.health == 2.75 and run.combo_hundredths == 100,
					"Seul le surplus de dégâts atteint les cœurs et réinitialise le combo.")
				notice.advance(notice._duration)
				_check(notice.text == "Éboulis · Pare-choc touché · −¼ cœur",
					"Le HUD affiche exactement la part du choc qui atteint les cœurs.")


func _prop_body_depth(mesh: Mesh, is_stop_sign: bool) -> float:
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var min_z := INF
	var max_z := -INF
	for vertex in vertices:
		# Mesurer l’octogone du STOP, à l’écart de son pied et de son support.
		if not is_stop_sign or (vertex.y > 0.9 and absf(vertex.x) > 0.5):
			min_z = minf(min_z, vertex.z)
			max_z = maxf(max_z, vertex.z)
	return max_z - min_z


func _test_shield_effect(arcade: Node, road: Node3D, run: Run) -> void:
	var shield: Node3D = road._effects._shield
	var panel: MeshInstance3D = shield._panel
	var coach: Node3D = road._stage.coach
	var camera: Camera3D = road._stage.camera
	var mount := coach.global_transform.affine_inverse() * panel.global_transform
	var top := panel.to_global(Vector3(0, 1.10, -0.46))
	_check(panel.is_visible_in_tree() and mount.origin.z < -float(road._stage.model.headlamp[2])
		and camera.is_position_in_frustum(top), "Le bouclier apparaît devant le bus, dans le cadre de la caméra")
	run.world_heading += 0.3
	run.heading += 0.3
	run.jump_height = 1.8
	road.render_run(run)
	_check(mount.is_equal_approx(coach.global_transform.affine_inverse() * panel.global_transform),
		"Le bouclier reste fixé à l’avant quand le bus pivote et décolle")
	run.jump_height = 0.0

	arcade.get_node("%Notice").reset_notices()
	run.objects.clear()
	run.objects.append({"id": -1, "type": "barrier", "lane": run.lane_x, "z": 0.1, "passed": false})
	arcade._physics_process(FRAME)
	_check(not panel.visible and shield._burst.is_visible_in_tree() and shield._shards.size() > 1
		and run.health == Run.MAX_HEALTH and arcade.get_node("%Notice").text == "Bouclier brisé · Choc absorbé",
		"Le choc remplace le bouclier par des éclats et préserve les cœurs")
	var first: MeshInstance3D = shield._shards[0]
	var offset := first.position
	for i in 8:
		arcade._physics_process(FRAME)
	_check(shield._burst.visible and not first.position.is_equal_approx(offset), "Les éclats s’écartent après le choc")
	var pose := first.global_transform
	road.render_run(run)
	_check(first.global_transform.is_equal_approx(pose), "Le rendu des éclats suit l’horloge de course")
	for i in ceili(Run.SHIELD_BREAK_SECONDS / FRAME):
		arcade._physics_process(FRAME)
	_check(not shield._burst.visible and not panel.visible, "Les éclats disparaissent après l’impact")
	var crack: AudioStreamWAV = arcade.get_node("Audio")._samples.get("shield_used")
	_check(crack == Audio.SHIELD_BREAK and crack.get_length() > 0.6 and crack.loop_mode == AudioStreamWAV.LOOP_DISABLED,
		"Le craquement importé est associé à la rupture du bouclier")


func _test() -> void:
	_run.event_happened.connect(func(kind: String, points: int): _events.append([kind, points]))
	_test_course()
	_test_rare_hazard_generation()
	_test_biome_obstacles()
	_test_forest_firs()
	_test_large_hazard_placement()
	_test_difficulty_density()
	_test_difficulty_tolls()
	_test_new_obstacle_contacts()
	_test_road_creatures()
	_test_creature_contacts()
	_test_cow_pat_flies()
	_test_ramp_generation()
	_test_ramp_view()
	_test_pickups()
	_test_radar()
	_test_radar_jump()
	_test_rockfall()
	_test_hypnosis()
	_test_stop_sign()
	_test_combo()
	_test_lap_combo()
	_test_grounded_props()
	_test_shoulder_hazard()
	_test_shoulder_combo()
	await _test_scene()
	if not _failed:
		print("Objets de route, contacts et HUD vérifiés.")
	quit(1 if _failed else 0)
