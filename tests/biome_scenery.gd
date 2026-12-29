extends SceneTree

const SkeletonCheck := preload("res://tests/skeleton_check.gd")
const Run := preload("res://arcade/run.gd")
const Road := preload("res://arcade/road.gd")
const Section := preload("res://view/biomes/road_section.gd")
const City := preload("res://view/biomes/city_layout.gd")
const Village := preload("res://view/biomes/village_layout.gd")
const Grid := preload("res://view/biomes/terrain_grid.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const HermitShore := preload("res://view/giants/hermit_shore.gd")
const WhaleBridge := preload("res://view/giants/whale_bridge.gd")
const ButterflyGorge := preload("res://view/giants/butterfly_gorge.gd")
const RabbitHill := preload("res://view/giants/rabbit_hill.gd")
const Placement := preload("res://view/biomes/scenery_placement.gd")
const Actor := preload("res://view/biomes/inhabitants.gd")
const Wildlife := preload("res://view/biomes/wildlife_models.gd")
const PAINT := preload("res://view/biomes/course_paint.tres")
const LANDMARKS := {
	"hills": ["dry_wall", "hay_bales", "ewe", "windmill", "wild_rose", "tree1", "tree3",
		"oak", "cypresses", "paddock"],
	"flowers": ["poppies", "daisies", "cornflowers", "lavender", "sunflower", "tulip_red", "tulip_pink",
		"tulip_purple", "tulip_gold", "tulip_cream", "tulip_orange", "butterfly_blue", "butterfly_amber",
		"flower_cottage", "windmill", "oak", "cypresses"],
	"village": ["dry_wall", "village_well", "village_cottage", "village_cat", "street_tree", "villagePlanter",
		"villageArcadeEast", "villageArcadeWest", "villageChurch", "cypresses"],
	"forest": ["fern_bank", "forest_log", "stag", "bilberry", "mushroom_ring", "heather",
		"cedar0", "cedar1", "cedar2", "pine_copse", "fir_copse", "moss_bank", "foxglove", "sedge", "buttercups"],
	"mesa": ["mesa_hoodoo", "mesa_hoodoo_alt", "cactus0", "cactus1", "cactus2", "sandstone_scree", "rock_lizard",
		"mesa_mushroom"],
	"geode": ["Géode/Voûte", "Géode/Quartz", "Géode/Lanternes", "Géode/Perles"],
	"salines": ["Digues", "Camelles", "Râteaux", "Salorge", "Déversoir"],
	"savanna": ["baobab", "acacia", "termite_mound", "aloe", "savanna_grass", "savanna_butte", "rock_lizard"],
	"harbor": ["harbor_crane", "harbor_crane_high", "harbor_stack", "harbor_stack_blue", "harbor_shed",
		"harbor_city", "harbor_ship", "gull", "harbor_worker", "harbor_worker_helmet", "harbor_worker_vest",
		"harbor_worker_both", "harbor_cartons", "harbor_truck", "harbor_truck_blue"],
	"caldera": ["road_reflector", "Orgues", "Fumerolle"],
	"canyon": ["canyon_scree", "canyon_grass", "canyon_tree", "canyon_tree_vulture", "canyon_nest",
		"canyon_goat", "canyon_vulture", "cactus0", "cactus1", "cactus2", "canyon_bridge", "canyon_spire", "canyon_thorn"],
	"desert": ["oasis_palm", "desert_ruin", "dromedary", "pyramid0", "desert_jars", "oasis_reeds",
		"wind_arch", "oasis_cluster"],
	"beach": ["lifeguard_station", "driftwood", "shore_crab", "beach_parasol", "beach_palm", "sea_pink",
		"beach_twins", "sea_stacks"],
	"bridge": ["bridge_pier", "bridge_pennant", "cormorant", "bridgePortal0", "fishingBoat0", "sailboat1",
		"beacon_rock"],
	"city": ["market_kiosk", "cityTowerNew0", "citySignal", "cityParkedCar0", "cityFountain", "cityTree", "cityTreeBloom", "pigeon",
		"cityCafe", "cityHotel"],
	"snow": ["snow_rack", "snow_rocks", "snow_hare", "snow_bunny", "snow_grass",
		"frost_copse", "frost_fir"],
}
const DECK := ["bridge_pier", "bridgePortal0", "bridgePost0", "bridge_pennant"]
const SEAMS := ["flowers", "canyon", "harbor", "savanna", "salines", "geode", "caldera"]
const WATER := ["harbor_ship", "seaFoam0"]
const CANTILEVERS := ["citySignal", "cityStreetLamp", "canyon_bridge"]

var _errors := 0
var _sections := 0
var _models := {}

func _check(condition: bool, message: String) -> void:
	if not condition:
		_errors += 1
		if _errors <= 22:
			printerr(message)

func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Ce test lit les transformations MultiMesh sur le moteur de rendu. Lancer Godot avec une fenêtre.")
		quit(2)
		return
	Section.Population.prepare_models()
	var prepared := Section.Population._mesh_cache.size()
	for wide: bool in [false, true]:
		var run := Run.new(true, false, wide)
		for i in Run.BIOMES.size():
			var biome: String = Run.BIOMES[i]
			run.start(27 + i)
			run.set_route([biome, biome, biome])
			var seen := {}
			for index in range(2, 14):
				_audit_section(run, index, seen, index % 4 == 2)
			for model: String in LANDMARKS[biome]:
				_check(seen.has(model), "%s / %d voies : %s est absent" % [biome, run.lanes.size(), model])
			if biome == "flowers":
				_check(seen.get("wildflowers", 0) > 1600 and seen.get("fields", 0) >= 450,
					"Les massifs sauvages et les rangs cultivés couvrent la prairie")
				_check(seen.get("paired_mills", false), "Deux moulins peuvent partager un tronçon")
			if biome == "forest":
				_check(seen.get("cedars", 0) >= 55 and seen.get("copse_trees", 0) >= 500,
					"Forêt trop dégarnie sur %d voies" % run.lanes.size())
			if biome == "city":
				_check(not seen.has("street_tree") and not seen.has("oasis_palm"), "Un arbre exotique subsiste en ville")
			if biome == "harbor":
				var workers := 0
				for key: String in Section.Population.Harbor.Freight.WORKERS:
					workers += seen.get(key, 0)
				_check(workers >= 24 and seen.get("harbor_cartons", 0) >= 12
					and seen.get("harbor_truck", 0) + seen.get("harbor_truck_blue", 0) >= 6,
					"Les livraisons et les équipes de dockers sont fréquentes sur les quais")
			if biome == "canyon":
				_check(seen.get("canyon_bridge") == 1 and seen.get("canyon_spire") == 1,
					"Un seul pont et un seul piton jalonnent le premier Canyon")
			if biome in ["village", "city"]:
				var walkers: Vector2i = seen.get("walkers", Vector2i.ZERO)
				# Douze tronçons, avec une place et des réservations aux arrêts.
				var minimum := 74 if biome == "city" else 14
				_check(mini(walkers.x, walkers.y) >= minimum,
					"%s / %d voies : trop peu de piétons sur les deux trottoirs %s" % [biome, run.lanes.size(), walkers])
			if biome not in ["caldera", "salines", "geode"]:
				_check(seen.has("wind") and seen.has("articulation"), "%s : animation de végétation ou de faune absente" % biome)
			run.set_route([biome, Run.BIOMES[(i + 1) % Run.BIOMES.size()]])
			var seam := floori(Road.z_for_lap(2) / Section.CHUNK)
			for index in range(seam - 1, seam + 2):
				_audit_section(run, index, {}, index == seam)
		for pair in [["snow", "forest"], ["forest", "snow"], ["bridge", "forest"], ["snow", "bridge"],
				["bridge", "beach"], ["beach", "hills"]]:
			run.set_route(pair)
			var seam := floori(Road.z_for_lap(2) / Section.CHUNK)
			for index in [seam, seam + 1]:
				_audit_section(run, index, {}, true)
		# Contrôler les appuis des deux paysages dans les deux sens, y compris sans changement à la borne.
		for before: String in Run.BIOMES:
			for after: String in Run.BIOMES:
				if before not in SEAMS and after not in SEAMS:
					continue
				run.set_route([before, after])
				var seam := floori(Road.z_for_lap(2) / Section.CHUNK)
				for index in range(seam - 1, seam + 2):
					_audit_section(run, index, {}, true)
		_check_reservations(run)
		# Après treize cycles, la place tombe sur un virage serré près d’une couture.
		var cycle := Run.Giants.INTERVAL * Run.Giants.ALL.size()
		for marker: int in [15, 15 + cycle, 15 + 13 * cycle]:
			_check_square_houses(wide, marker)
		# L’accès des crédits emprunte le virage du tour 5. En course, le
		# centre du tour 25 se trouve presque à la fin de son tronçon.
		run.start_giant_debug("stag", 27)
		_check_clearing(run)
		run.start_level_test(24, 27)
		_check_clearing(run)
		run.start_giant_debug("turtle", 27)
		_check_lake(run)
		run.start_level_test(34, 27)
		_check_lake(run)
		run.start_giant_debug("fennec", 27)
		_check_oasis(run)
		run.start_level_test(44, 27)
		_check_oasis(run)
		run.start_giant_debug("hermit_crab", 27)
		_check_hermit_shore(run)
		run.start_level_test(54, 27)
		_check_hermit_shore(run)
		run.start_giant_debug("whale", 27)
		_check_whale_bridge(run)
		run.start_level_test(64, 27)
		_check_whale_bridge(run)
		run.start_giant_debug("moth", 27)
		_check_moth_avenue(run)
		run.start_level_test(74, 27)
		_check_moth_avenue(run)
		run.start_giant_debug("rabbit", 27)
		_check_rabbit_hill(run)
		run.start_level_test(84, 27)
		_check_rabbit_hill(run)
		run.start_giant_debug("hen", 27)
		_check_hen_field(run)
		run.start_level_test(94, 27)
		_check_hen_field(run)
		run.start_giant_debug("butterfly", 27)
		_check_butterfly_gorge(run)
		run.start_level_test(104, 27)
		_check_butterfly_gorge(run)
		for level in range(115, Run.Giants.ALL.size() * Run.Giants.INTERVAL, Run.Giants.INTERVAL):
			for preview in [true, false]:
				if preview:
					run.start_giant_debug(Run.Giants.for_level(level).id, 27)
				else:
					run.start_level_test(level - 1, 27)
				var middle := floori(Run.Giants.center_z(run.road_lap()) / Section.CHUNK)
				for index in range(middle - 1, middle + 2):
					_audit_section(run, index, {}, true)
	_check(Section.Population._mesh_cache.size() == prepared,
		"Tous les modèles statiques du parcours ont été préparés au garage")
	for key: String in Wildlife.SCENES:
		_check(_models.has(key), "Habitant absent du parcours : " + key)
	for i in Wildlife.WALKERS.size():
		_check(_models.has("walker%d" % i), "Modèle de piéton absent du parcours : %d" % i)
	if _errors == 0:
		print("%d sections et %d biomes, voies dégagées, appuis, rives, mouvement et raccords." % [_sections, Run.BIOMES.size()])
	else:
		printerr("%d écarts dans %d sections" % [_errors, _sections])
	quit(0 if _errors == 0 else 1)


func _check_butterfly_gorge(run: Run) -> void:
	var center := floori(Run.Giants.center_z(run.road_lap()) / Section.CHUNK)
	for index in range(center - 2, center + 3):
		_audit_section(run, index, {}, true)


func _check_hen_field(run: Run) -> void:
	var center := Run.Giants.center_z(run.road_lap())
	var chunk := floori(center / Section.CHUNK)
	var seen := {}
	for index in range(chunk - 1, chunk + 2):
		_audit_section(run, index, seen, true)
	_check(seen.has("windmill") and seen.has("daisies"), "Le moulin et les fleurs donnent l’échelle de la Poule")
	const Field := preload("res://view/giants/hen_field.gd")
	var x := Road.road_x(center) - Field.DISTANCE - (run.road_half_width - Road.ROAD_HALF_WIDTH)
	for z: float in [center - 13.0, center, center + 13.0]:
		var grid := Grid.new(run, floori(z / Section.CHUNK) * Section.CHUNK)
		for offset: float in [-13.0, 0.0, 13.0]:
			_check(absf(grid.height(x + offset, z) - Field.RIDGE) < 0.06, "La Poule repose sur un talus horizontal")


func _check_oasis(run: Run) -> void:
	var chunk := floori(Run.Giants.center_z(run.road_lap()) / Section.CHUNK)
	var seen := {}
	for index in range(chunk - 1, chunk + 2):
		_audit_section(run, index, seen, true)
	for model: String in ["Fennec", "oasis_palm", "oasis_reeds", "road_reflector"]:
		_check(seen.has(model), "Décor absent de l’oasis du Fennec : " + model)


func _check_hermit_shore(run: Run) -> void:
	var chunk := floori(Run.Giants.center_z(run.road_lap()) / Section.CHUNK)
	var seen := {}
	for index in range(chunk - 1, chunk + 2):
		_audit_section(run, index, seen, true)
	_check(seen.get("Bernard-l’ermite") == chunk and seen.get("shore") == 3,
		"Le rivage encadre le tronçon du Bernard-l’ermite sur %d voies" % run.lanes.size())


func _check_whale_bridge(run: Run) -> void:
	var chunk := floori(Run.Giants.center_z(run.road_lap()) / Section.CHUNK)
	var seen := {}
	for index in range(chunk - 1, chunk + 3):
		_audit_section(run, index, seen, true)
	_check(seen.has("Baleine") and seen.has("bridge_pier") and seen.has("bridgePost0"),
		"Le Pont de la Baleine conserve ses piles et ses poteaux")
	_check(seen.has("bridgePortal0") and not seen.has("humpback0"),
		"Une arche reste visible au-delà du saut et aucune autre baleine ne traverse la zone")
	_check(seen.has("beacon_rock"), "Le phare reste visible au large du Pont de la Baleine")


func _check_moth_avenue(run: Run) -> void:
	var chunk := floori(Run.Giants.center_z(run.road_lap()) / Section.CHUNK)
	var seen := {}
	for index in range(chunk - 2, chunk + 2):
		_audit_section(run, index, seen, true)
	var walkers: Vector2i = seen.get("walkers", Vector2i.ZERO)
	_check(seen.get("Papillon") == chunk and seen.has("cityStreetLamp") and mini(walkers.x, walkers.y) > 0,
		"Les lampadaires et les passants restent sur les trottoirs de la tour")


func _check_rabbit_hill(run: Run) -> void:
	var center := Run.Giants.center_z(run.road_lap())
	var chunk := floori(center / Section.CHUNK)
	var seen := {}
	for index in range(chunk - 1, chunk + 2):
		_audit_section(run, index, seen, true)
	_check(seen.get("Lapin") == chunk and seen.get("chalets") == 1 and seen.has("snow_rack"),
		"Un seul Lapin et un refuge avec ses skis sur %d voies" % run.lanes.size())
	_check(seen.has("snowPole0") and seen.has("snow_rocks") and seen.has("snow_hare")
		and (seen.has("snowSpruce0") or seen.has("snowSpruce1") or seen.has("snowSpruce2")),
		"Le talus conserve les balises, les rochers, les lièvres et les sapins")
	# Échantillonner les facettes sous le corps, y compris si l’assise
	# chevauche deux parcelles et si les cinq voies ont décalé le talus.
	var x := Road.road_x(center) + RabbitHill.DISTANCE + run.road_half_width - Road.ROAD_HALF_WIDTH
	for z: float in [center - 13.0, center, center + 13.0]:
		var grid := Grid.new(run, floori(z / Section.CHUNK) * Section.CHUNK)
		for offset: float in [-12.0, 0.0, 12.0]:
			_check(absf(grid.height(x + offset, z) - RabbitHill.RIDGE) < 0.05,
				"Le Lapin repose sur un talus horizontal jusque sous les pattes")


func _check_lake(run: Run) -> void:
	var chunk := floori(Run.Giants.center_z(run.road_lap()) / Section.CHUNK)
	var seen := {}
	for index in range(chunk - 1, chunk + 2):
		_audit_section(run, index, seen, true)
	_check(seen.has("Tortue"), "La Tortue se trouve sur le lac de la Mésa")


func _check_clearing(run: Run) -> void:
	var chunk := floori(Run.Giants.center_z(run.road_lap()) / Section.CHUNK)
	var seen := {}
	for index in range(chunk - 1, chunk + 2):
		_audit_section(run, index, seen, index == chunk)
	var firs := seen.has("fir0") or seen.has("fir1") or seen.has("fir2")
	_check(firs and seen.has("Cerf") and seen.has("fern_bank") and seen.has("road_reflector"),
		"La clairière du Cerf conserve les fougères, les sapins et les balises de la route")


func _check_square_houses(wide: bool, marker: int) -> void:
	var run := Run.new(true, true, wide)
	run.start(27)
	var section := Section.new()
	section.build(run, floori(Run.Giants.center_z(marker) / Section.CHUNK), PAINT)
	var plot := section.population
	var place := plot.get_node("PlaceHorloge") as Node3D
	var left := 0
	var right := 0
	var hillside := 0
	var highest := -INF
	for group: Node in plot.get_children():
		if not (group.name.begins_with("home-") or group.name.begins_with("shop-") or group.name == "village_cottage"):
			continue
		var units := (group as MultiMeshInstance3D).multimesh
		for i in units.instance_count:
			var pose := units.get_instance_transform(i)
			var local := place.transform.affine_inverse() * pose.origin
			if pose.origin.x < place.position.x - 50.0:
				hillside += 1
				highest = maxf(highest, pose.origin.y)
				var floor_y := plot.grid.height(pose.origin.x, plot.start - pose.origin.z)
				_check((pose * units.mesh.get_aabb()).position.y >= floor_y - 0.04, "Maison enfouie sur le coteau")
				continue
			if absf(local.z) > 34.0 or absf(local.x) > 45.0:
				continue
			if local.x < -18.0:
				left += 1
			elif local.x > 16.0:
				right += 1
			var box := pose * units.mesh.get_aabb()
			for depth in range(floori(box.position.z), ceili(box.end.z) + 1):
				_check(box.end.x < Road.road_x(plot.start - depth) - plot.run.drivable_half_width,
					"Les maisons laissent la route dégagée")
	_check(hillside >= 10 and highest > 6.0, "Les maisons du coteau s’étagent à gauche de la place")
	_check(left >= 8 and right >= 3, "Les maisons encadrent la place de part et d’autre du Chat")
	section.free()


func _check_sliced(run: Run, index: int, reference: Section) -> void:
	var staged := Section.new()
	staged.begin_build(run, index, PAINT)
	# Une échéance déjà dépassée impose chaque suspension possible, même sur un Mac rapide.
	for i in 2000:
		if staged.advance_build(1, 1):
			break
	_check(staged._course == null, "La construction progresse même avec un budget épuisé")
	_check(staged.mesh.surface_get_arrays(0) == reference.mesh.surface_get_arrays(0), "Même relief après découpage")
	var a := staged.population
	var b := reference.population
	_check(a.light_mounts == b.light_mounts and a._animated.size() == b._animated.size()
		and a.get_child_count() == b.get_child_count(), "Même éclairage, mêmes habitants et mêmes lots de décor")
	for group in b.get_children():
		if group is MultiMeshInstance3D:
			var copy := a.get_node_or_null(NodePath(group.name)) as MultiMeshInstance3D
			_check(copy != null and copy.multimesh.mesh == group.multimesh.mesh
				and copy.multimesh.buffer == group.multimesh.buffer, "Placements identiques pour " + group.name)
	if b.grid.giant_site is HermitShore or b.grid.giant_site is RabbitHill or b.grid.giant_site is ButterflyGorge:
		var cliff := b.get_node_or_null("ReliefPeint") as MeshInstance3D
		var staged_cliff := a.get_node_or_null("ReliefPeint") as MeshInstance3D
		_check(cliff != null and staged_cliff != null and cliff.mesh.get_faces() == staged_cliff.mesh.get_faces(),
			"Le relief peint reste identique après découpage")
		var label := "Lapin" if b.grid.giant_site is RabbitHill else "Bernard-l’ermite"
		if b.grid.giant_site is ButterflyGorge:
			label = "PapillonDuCanyon"
		var giant := b.get_node_or_null(label) as Node3D
		var staged_giant := a.get_node_or_null(label) as Node3D
		_check((not giant and not staged_giant) or (giant and staged_giant and giant.transform == staged_giant.transform),
			"Le chargement progressif conserve la position et l’orientation du " + label)
	staged.free()


func _audit_section(run: Run, index: int, seen: Dictionary, check_surface: bool) -> void:
	var section := Section.new()
	section.build(run, index, PAINT)
	var lake := section.population.has_node("Tortue")
	if lake:
		seen["Tortue"] = true
	var clearing := section.population.has_node("Cerf")
	if clearing:
		seen["Cerf"] = true
	var oasis := section.population.has_node("Fennec")
	if oasis:
		seen["Fennec"] = true
	var shore := section.population.grid.giant_site is HermitShore
	if shore:
		seen.shore = seen.get("shore", 0) + 1
		_check(Terrain.biome_at(index * Section.CHUNK + 32, run) == "beach", "Le rivage reste dans la Plage")
		if section.population.has_node("Bernard-l’ermite"):
			_check(not seen.has("Bernard-l’ermite"), "Le Bernard-l’ermite n’apparaît que sur un tronçon")
			seen["Bernard-l’ermite"] = index
	var bridge := section.population.has_node("Baleine")
	if bridge:
		seen["Baleine"] = true
		_check(not section.population.has_node("bridgePortal0"), "La travée centrale de la Baleine est dégagée")
	var moth := section.population.has_node("TourPapillon/Papillon")
	if moth:
		_check(not seen.has("Papillon"), "Une seule tour porte le Papillon")
		seen["Papillon"] = index
	var hill := section.population.grid.giant_site is RabbitHill
	if hill and section.population.has_node("Lapin"):
		_check(not seen.has("Lapin"), "Le Lapin n’apparaît que sur un tronçon")
		seen["Lapin"] = index
	if section.population.has_node("Poule") or section.population.grid.giant_site is ButterflyGorge \
			or moth or shore or oasis or clearing or lake or bridge or hill or index == 2 or index == floori(Road.z_for_lap(2) / Section.CHUNK):
		_check_sliced(run, index, section)
	_sections += 1
	var population := section.population
	if population.has_node("Déversoir"):
		_check(population.get_node("Déversoir").get_active_material(0) == section.get_active_material(0),
			"Le déversoir et les bassins partagent le matériau de la route")
	for landmark: String in LANDMARKS.geode + LANDMARKS.salines:
		if population.has_node(landmark):
			seen[landmark] = true
	if population.has_node("Orgues"):
		seen.Orgues = true
	if population.find_child("Fumerolle*", false, false):
		seen.Fumerolle = true
	var grid := population.grid
	var hint := "%s/%d/%d" % [Terrain.biome_at(grid.start + 32, run), run.lanes.size(), index]
	var footprint := Rect2(Grid.center_at(grid.start + 36) + 10, -38, 4, 4)
	var expected := Vector2(INF, -INF)
	for z in [-38, -36, -34]:
		for x: float in [footprint.position.x, footprint.get_center().x, footprint.end.x]:
			var height := grid.height(x, grid.start - z)
			expected = Vector2(minf(expected.x, height), maxf(expected.y, height))
	_check(grid.height_range(footprint) == expected, hint + " — les neuf appuis conservent leurs hauteurs")
	var cliffs := PackedVector3Array()
	if population.has_node("ReliefPeint") and "canyon" in population._themes:
		cliffs = population.get_node("ReliefPeint").mesh.get_faces()
	var supports := PackedVector3Array()
	var bottoms := PackedVector3Array()
	var bounds: Array[AABB] = []
	var keys: Array[String] = []
	var city_buildings := Vector2i.ZERO
	if population.has_node("windmill"):
		var mills: MultiMeshInstance3D = population.get_node("windmill")
		if mills.multimesh.instance_count == 2:
			seen.paired_mills = true
		_check(population._sails.size() == mills.multimesh.instance_count, "%s : moulin sans ailes" % hint)
	for sails in population._sails:
		_check_windmill(population, sails, hint)
	for child in population.get_children():
		if child is MultiMeshInstance3D and child.multimesh.mesh is ArrayMesh:
			var key: String = child.name
			var mesh: ArrayMesh = child.multimesh.mesh
			seen[key] = seen.get(key, 0) + child.multimesh.instance_count
			if key in Section.Population.Flowers.WILD:
				seen.wildflowers = seen.get("wildflowers", 0) + child.multimesh.instance_count
			if key in Section.Population.Flowers.CROPS:
				seen.fields = seen.get("fields", 0) + child.multimesh.instance_count
			if key.begins_with("cedar"):
				seen.cedars = seen.get("cedars", 0) + child.multimesh.instance_count
			if key in ["pine_copse", "fir_copse"]:
				seen.copse_trees = seen.get("copse_trees", 0) + 4 * child.multimesh.instance_count
			if mesh.has_meta(&"wind_reach"):
				seen.wind = true
			var local := mesh.get_aabb()
			var wind := Section.Population.wind_margin(mesh)
			var volume: AABB = child.multimesh.custom_aabb.grow(0.001)
			for i in child.multimesh.instance_count:
				var pose: Transform3D = child.multimesh.get_instance_transform(i)
				var extent: AABB = pose * local
				_check(volume.encloses(Terrain.bent_bounds(extent.grow(wind))), hint + " — courbure et vent pour " + key)
				_check_scene_extent(grid, key, extent, hint)
				if grid.giant_site is WhaleBridge and key == "beacon_rock":
					_check(grid.start - extent.end.z > grid.giant_site.center + 100.0,
						"%s : le rocher du phare laisse la zone de plongée de la Baleine dégagée" % hint)
				if hill and key.begins_with("snowChalet"):
					seen.chalets = seen.get("chalets", 0) + 1
					_check(pose.origin.x > Grid.center_at(grid.start - pose.origin.z)
						and grid.start - pose.origin.z < grid.giant_site.center and not population.light_mounts.is_empty(),
						"%s : le chalet éclairé se trouve à droite et devant le Lapin" % hint)
				if shore and key in ["lifeguard_station", "beach_palm", "seaFoam0"]:
					var z := grid.start - pose.origin.z
					var wet := grid.is_wet("beach", pose.origin.x, z)
					_check(pose.origin.x > Grid.center_at(z) and wet == (key in WATER),
						"%s : placement de %s sur le mauvais côté du rivage" % [hint, key])
				if key in ["sea_stacks", "beacon_rock"]:
					var z := grid.start - pose.origin.z
					var biome := Terrain.biome_at(z, run)
					var level := grid.water_height(biome, z)
					_check(grid.is_wet(biome, pose.origin.x, z) and extent.position.y < level and extent.end.y > level,
						"%s : le socle de %s doit émerger de l’eau" % [hint, key])
				if key in CANTILEVERS:
					_check_clearance(grid, mesh, pose, hint)
				if key.begins_with("city") and extent.size.y >= 8.0:
					if extent.get_center().x < Grid.center_at(grid.start - extent.get_center().z):
						city_buildings.x += 1
					else:
						city_buildings.y += 1
					if grid.city_crossing:
						_check(-extent.position.z <= City.CROSS_FROM or -extent.end.z >= City.CROSS_TO,
							"%s : un bâtiment empiète sur la rue transversale" % hint)
				bounds.append(extent)
				keys.append(key)
				if key == "canyon_bridge":
					_check(extent.position.y > 17.0, hint + " — le pont laisse passer le bus en saut")
					for x: float in [-26.0, 26.0]:
						for z: float in [-1.5, 1.5]:
							_check_ledge(cliffs, pose * Vector3(x, 0.0, z), hint + " — culée du pont")
				elif key.begins_with("harbor_worker") and pose.origin.x > Grid.center_at(grid.start - pose.origin.z):
					_check(is_equal_approx(extent.position.y, Section.Population.Harbor.QUAY_Y),
						hint + " — les pieds du docker reposent sur le quai")
				elif pose.origin.y > 2.0 and Terrain.biome_at(grid.start - pose.origin.z, run) == "canyon":
					_check_ledge(cliffs, pose.origin, hint + " — " + key)
				elif check_surface and key not in DECK and key not in WATER:
					supports.append(pose.origin)
					bottoms.append(Vector3(extent.get_center().x, extent.position.y, extent.get_center().z))
					if key.begins_with("seaCliff") or key == "beach_stones":
						_check_rock_base(grid, mesh, pose, "%s/%s" % [hint, key])
		elif child is MeshInstance3D and String(child.name).begins_with("dry_wall_"):
			seen.dry_wall = true
			_check_field_wall(grid, child.mesh, hint)
		elif child is Actor:
			var key := String(child.name).rsplit("_", false, 1)[0]
			seen[key] = true
			if key.begins_with("walker"):
				_check(key not in keys, "%s : %s apparaît deux fois sur le même tronçon" % [hint, key])
				var side := Vector2i(1, 0) if child.offset < 0 else Vector2i(0, 1)
				seen.walkers = seen.get("walkers", Vector2i.ZERO) + side
				_check_sidewalk(child, grid, hint)
			child.animate(12.5, grid)
			_check_paws(child, grid, hint)
			if child.puppet:
				if not _models.has(key):
					_check_reduced_motion(population, child, grid, key)
					_models[key] = true
				var first_pose: Transform3D = child.transform
				var first := SkeletonCheck.poses(child.puppet.rig)
				child.animate(13.71, grid)
				_check_paws(child, grid, hint)
				_check(first != SkeletonCheck.poses(child.puppet.rig), "%s : articulation immobile de %s" % [hint, key])
				child.animate(12.5, grid)
				_check(first_pose == child.transform and first == SkeletonCheck.poses(child.puppet.rig),
					"%s : la pose de %s dépend de l'image précédente" % [hint, key])
				seen.articulation = true
			elif child.motion == "flutter":
				if not _models.has(key):
					var saved_z: float = run.road_z
					run.road_z = grid.start + 36.0
					population.animate(2.0, true)
					var fixed: Transform3D = child.transform
					var still: Basis = child.body.basis
					population.animate(4.0, true)
					_check(fixed == child.transform and still == child.body.basis, hint + " — vol suspendu en animations réduites")
					run.road_z = saved_z
					child.animate(12.5, grid)
					_models[key] = true
				var pose: Transform3D = child.transform
				var wing: Basis = child.body.basis
				child.animate(13.71, grid)
				_check(pose != child.transform and wing != child.body.basis and child.get_child_count() == 2,
					hint + " — le papillon volette et bat des ailes")
				child.animate(12.5, grid)
				_check(pose == child.transform and wing == child.body.basis, hint + " — vol reproductible")
				seen.articulation = true
			var extent := _posed_bounds(child)
			_check_scene_extent(grid, key, extent, hint)
			bounds.append(extent)
			keys.append(key)
			if child.on_water:
				var z: float = grid.start - child.position.z
				var level := grid.water_height(Terrain.biome_at(z, run), z)
				_check(extent.position.y < level + 0.06, "%s : %s flotte au-dessus de l'eau" % [hint, key])
	for i in bounds.size():
		for j in range(i):
			var overlap := bounds[i].intersection(bounds[j]).size
			_check(minf(overlap.x, minf(overlap.y, overlap.z)) < 0.021, "%s : %s chevauche %s" % [hint, keys[i], keys[j]])
	if grid.city_crossing and Terrain.biome_at(grid.start, run) == "city" \
			and Terrain.biome_at(grid.start + Section.CHUNK - 0.001, run) == "city":
		_check(city_buildings.x >= 12 and city_buildings.y >= 12, "%s : îlot clairsemé" % hint)
	if check_surface:
		_check_ground(section, grid, supports, bottoms, hint)
	section.free()

func _check_ledge(faces: PackedVector3Array, point: Vector3, hint: String) -> void:
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		if absf(a.y - point.y) > 0.06 or a.y != b.y or b.y != c.y:
			continue
		if Grid._on_face(Vector2(point.x, point.z), a, b, c) != INF:
			return
	_check(false, hint + " sans appui sur la corniche")


func _check_sidewalk(actor: Actor, grid: Grid, hint: String) -> void:
	_check(actor.scale.is_equal_approx(Vector3.ONE), "%s : %s change de gabarit sur le trottoir" % [hint, actor.name])
	var pavement := City.SIDEWALK_TOP if actor.motion == "walk" else Village.WALK_TOP
	var near := INF
	var far := -INF
	# Couvrir un aller-retour entier, même sur la plus longue rue du Village.
	var duration := ceilf(4.0 * actor.walk_radius / 0.9 + 2.0)
	for second in int(duration) + 1:
		actor.animate(second, grid)
		var point := actor.position
		near = minf(near, point.z)
		far = maxf(far, point.z)
		_check(is_equal_approx(grid.height(point.x, grid.start - point.z), pavement),
			"%s : %s quitte le trottoir" % [hint, actor.name])
	_check(far - near > 4.4 and far - near > 2.0 * actor.walk_radius - 0.65,
		"%s : %s ne parcourt pas le trottoir" % [hint, actor.name])

func _check_windmill(population: Section.Population, sails: MeshInstance3D, hint: String) -> void:
	var road_z: float = population.run.road_z
	population.run.road_z = population.start + 36.0
	population.animate(2.0, false)
	var first := sails.transform
	population.animate(5.0, false)
	_check(first != sails.transform, "%s : les ailes du moulin restent figées" % hint)
	population.animate(2.0, false)
	_check(first.is_equal_approx(sails.transform), "%s : rotation non reproductible" % hint)
	population.animate(2.0, true)
	var rest := sails.transform
	population.animate(5.0, true)
	_check(rest.is_equal_approx(sails.transform), "%s : le moulin ignore les animations réduites" % hint)
	population.run.road_z = road_z

func _check_field_wall(grid: Grid, mesh: Mesh, hint: String) -> void:
	var extent := mesh.get_aabb()
	var first := ceili(-extent.end.z * 4.0)
	var last := floori(-extent.position.z * 4.0)
	_check(last - first >= 34, "%s : muret fragmenté" % hint)
	var covered := PackedByteArray()
	covered.resize(last - first + 1)
	var vertices := mesh.get_faces()
	var biome := Terrain.biome_at(grid.start + 0.125 * (first + last), grid.run)
	for i in range(0, vertices.size(), 3):
		var a := vertices[i]
		var b := vertices[i + 1]
		var c := vertices[i + 2]
		var along := grid.start - a.z
		var offset := a.x - Grid.center_at(along)
		if absf(offset) < grid.run.drivable_half_width or Terrain.biome_at(along, grid.run) != biome \
				or (biome == "village" and grid.village.in_path(int(signf(offset)), -a.z)):
			_check(false, "%s : muret hors de sa parcelle" % hint)
			return
		if a.y - grid.height(a.x, along) > 0.24:
			var from := ceili(-maxf(a.z, maxf(b.z, c.z)) * 4.0)
			var to := floori(-minf(a.z, minf(b.z, c.z)) * 4.0)
			for j in range(from, to + 1):
				covered[j - first] = 1
	# Les pierres d'extrémité peuvent dépasser de part et d'autre du corps du muret.
	for i in range(1, covered.size() - 1):
		if covered[i] == 0:
			_check(false, "%s : interruption dans le corps du muret" % hint)
			return

func _check_rock_base(grid: Grid, mesh: Mesh, pose: Transform3D, hint: String) -> void:
	var vertices := mesh.get_faces()
	for i in range(0, vertices.size(), 3):
		for edge in 3:
			var point := vertices[i + edge]
			var next := vertices[i + (edge + 1) % 3]
			if point.y > 0.001 or next.y > 0.001:
				continue
			for fraction in [0.0, 0.25, 0.5, 0.75]:
				var world := pose * point.lerp(next, fraction)
				if world.y > grid.height(world.x, grid.start - world.z) + 0.05:
					_check(false, "%s : le bord d'un rocher flotte" % hint)
					return

func _check_reduced_motion(population, actor: Actor, grid: Grid, key: String) -> void:
	var road_z: float = grid.run.road_z
	grid.run.road_z = grid.start + Section.CHUNK * 0.5
	population.animate(12.5, true)
	var still := actor.transform
	var pose := SkeletonCheck.poses(actor.puppet.rig)
	population.animate(13.71, true)
	_check(still == actor.transform and pose == SkeletonCheck.poses(actor.puppet.rig), key + " bouge en animations réduites")
	population.animate(12.5, false)
	_check(pose != SkeletonCheck.poses(actor.puppet.rig), key + " ne reprend pas son mouvement")
	grid.run.road_z = road_z

# Les bornes du maillage au repos ignorent par exemple le bout des ailes et les bois.
func _posed_bounds(actor: Actor) -> AABB:
	if actor.motion == "flutter":
		var wing := actor.body.mesh.get_aabb()
		return actor.transform * ((actor.body.transform * wing).merge(actor._second_wing.transform * wing))
	if not actor.puppet:
		return actor.transform * actor.body.mesh.get_aabb()
	return SkeletonCheck.bounds(actor.body, actor.puppet.rig, actor.transform)

func _check_paws(actor: Actor, grid: Grid, hint: String) -> void:
	if not actor.puppet or actor.on_water or actor.elevation > 0.25:
		return
	var lowest := INF
	for leg in actor.puppet.feet.legs:
		# Hors de l'arbre, Godot ne met pas encore à jour le cache des poses globales.
		var rig := actor.puppet.rig
		var chain := rig.get_bone_pose(0) * rig.get_bone_pose(leg.hip) * rig.get_bone_pose(leg.knee)
		var sole := actor.transform * chain * rig.get_bone_pose(leg.ankle) * leg.sole
		var gap := sole.y - grid.height(sole.x, grid.start - sole.z)
		lowest = minf(lowest, gap)
		_check(gap > -0.065, "%s : une patte de %s traverse le terrain" % [hint, actor.name])
	if lowest < INF and actor.motion != "hop":
		_check(lowest < 0.060, "%s : aucun appui au sol pour %s" % [hint, actor.name])

func _check_scene_extent(grid: Grid, key: String, extent: AABB, hint: String) -> void:
	var first := grid.start - extent.end.z
	var last := grid.start - extent.position.z
	_check(first >= grid.start - 0.025 and last <= grid.start + Section.CHUNK + 0.025,
		"%s : %s franchit la section" % [hint, key])
	if key in DECK:
		return
	_check(Terrain.biome_at(first, grid.run) == Terrain.biome_at(last, grid.run), "%s : %s franchit une borne" % [hint, key])
	if key in CANTILEVERS:
		return
	var x := Grid.center_at(0.5 * (first + last))
	var reach := (extent.position.x - x) if extent.get_center().x > x else (x - extent.end.x)
	_check(reach >= grid.run.drivable_half_width - 0.025, "%s : %s sur l'accotement roulable" % [hint, key])

func _check_clearance(grid: Grid, mesh: ArrayMesh, pose: Transform3D, hint: String) -> void:
	for surface in mesh.get_surface_count():
		var vertices: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			var point := pose * vertex
			var x := Grid.center_at(grid.start - point.z)
			if absf(point.x - x) <= grid.run.drivable_half_width and point.y < 4.2:
				_check(false, "%s : le mobilier en surplomb gêne les véhicules" % hint)
				return

func _check_ground(section: Section, grid: Grid, roots: PackedVector3Array, bottoms: PackedVector3Array, hint: String) -> void:
	var arrays := section.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var triangles: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var turtle := section.population.get_node_or_null("Tortue") as Node3D
	var fox := section.population.get_node_or_null("Fennec") as Node3D
	var spring := false
	var lake := false
	var crab := section.population.get_node_or_null("Bernard-l’ermite") as Node3D
	var sea := false
	var all_water := false
	for i in range(0, triangles.size(), 3):
		if colors[triangles[i]].a >= 0.4:
			continue
		var a := vertices[triangles[i]]
		var b := vertices[triangles[i + 1]]
		var c := vertices[triangles[i + 2]]
		if fox:
			var local := fox.transform.affine_inverse() * a
			if Vector2(local.x, local.z).distance_to(grid.giant_site.INNER) < 5.0:
				spring = spring or absf(a.y - grid.water_height("desert", grid.start - a.z)) < 0.003
		if crab and not sea:
			var sea_y := Grid._on_face(Vector2(crab.position.x, crab.position.z), a, b, c)
			sea = absf(sea_y - grid.water_height("beach", grid.start - crab.position.z)) < 0.003 \
				and uv[triangles[i]].x > uv[triangles[i]].y
		if turtle and a.distance_to(turtle.position) < 7.0:
			# Le masque de rive ne doit pas recouvrir le cœur du bassin d’écume.
			var shore := uv[triangles[i]]
			lake = lake or (shore.x > shore.y and shore.y > 0.0
				and absf(a.y - grid.water_height("mesa", grid.start - a.z)) < 0.003)
		var z := grid.start - (a.z + b.z + c.z) / 3.0
		var biome := Terrain.biome_at(z, grid.run)
		if not Terrain.WATER_LEVELS.has(biome):
			continue
		var plateau := true
		for point: Vector3 in [a, b, c]:
			var along := grid.start - point.z
			var lap := Terrain.lap_at(along)
			plateau = plateau and Terrain.biome_at(along, grid.run) == biome \
				and is_equal_approx(Terrain.terrain_scale(along, lap, biome, grid.run), 1.0)
		if plateau:
			all_water = true
			_check(maxf(absf(a.y - b.y), absf(a.y - c.y)) < 0.003,
				"%s : un triangle d'eau remonte sur la rive" % hint)
	for i in range(0, roots.size(), 4):
		var root := roots[i]
		var bottom := bottoms[i]
		var surface := -INF
		var z := grid.start - root.z
		for j in range(0, triangles.size(), 3):
			var h := Grid._on_face(Vector2(root.x, root.z), vertices[triangles[j]], vertices[triangles[j + 1]], vertices[triangles[j + 2]])
			if h != INF:
				surface = maxf(h, surface)
		_check(absf(surface - grid.height(root.x, z)) < 0.070, "%s : ancrage différent de la facette affichée" % hint)
		# Les socles conformes compensent le relief sous l'emprise du bâtiment.
		_check(bottom.y - surface < (1.05 if section.population.has_node("Soubassements") else 0.055),
			"%s : un objet est détaché du sol" % hint)
	if Terrain.biome_at(grid.start + 36.0, grid.run) == "bridge" and not section.sign:
		_check(all_water, "%s : section du pont sans surface d'eau" % hint)
	if fox:
		_check(spring, "%s : le Fennec entoure la source de l’oasis" % hint)
	if turtle:
		_check(lake, "%s : la Tortue baigne dans une eau dégagée au centre du bassin" % hint)
	if crab:
		_check(sea, "%s : le Bernard-l’ermite se tient dans l’eau au-delà de l’écume du rivage" % hint)

func _check_reservations(run: Run) -> void:
	run.set_route(["hills", "village"])
	var layout := Placement.new(Grid.new(run, 0), Section.CHUNK)
	var item := AABB(Vector3(-0.50, 0, -0.75), Vector3(1, 1.3, 1.5))
	var edge := run.drivable_half_width
	_check(layout.place("rock", "hills", item, 22.0, edge + 0.2, Basis.IDENTITY,
		Placement.Support.GROUND, 0, Vector3.ZERO, false, 0, 0) == null, "Une trace de décor déborde sur la route")
	_check(layout.place("rock", "hills", item, 0.45, edge + 4.0, Basis.IDENTITY,
		Placement.Support.GROUND, 0, Vector3.ZERO, false, 0, 0) == null, "Une trace déborde sur la section précédente")
	_check(layout.place("rock", "hills", item, 24.0, edge + 4.0, Basis.IDENTITY,
		Placement.Support.GROUND, 0, Vector3.ZERO, false, 0, 0) != null, "Un emplacement libre doit rester utilisable")
	_check(layout.place("rock", "hills", item, 24.1, edge + 4.2, Basis.IDENTITY,
		Placement.Support.GROUND, 0, Vector3.ZERO, false, 0, 0) == null, "L'emprise autorise deux décors au même emplacement")
