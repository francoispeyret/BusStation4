extends Node3D
## Une parcelle de décor partage la grille de terrain, les réservations et
## les tirages de ses bâtisseurs. Les accessoires fixes sont regroupés par
## modèle, les habitants sont instanciés et animés séparément.

# Reprise locale, jamais sur process_frame. Une téléportation peut terminer le
# travail immédiatement et une section abandonnée ne reçoit plus de signal.
signal placement_resumed

const CrashSet := preload("res://view/boss_crash.gd")
const City := preload("res://view/biomes/city_layout.gd")
const CityBuildings := preload("res://view/biomes/city_buildings.gd")
const CityDecor := preload("res://view/biomes/city_decor.gd")
const Village := preload("res://view/biomes/village_layout.gd")
const VillageBuildings := preload("res://view/biomes/village_buildings.gd")
const VillageDecor := preload("res://view/biomes/village_decor.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const Grid := preload("res://view/biomes/terrain_grid.gd")
const Road := preload("res://arcade/road.gd")
const RoadsideLights := preload("res://view/roadside_lights.gd")
const Actor := preload("res://view/biomes/inhabitants.gd")
const Sidewalk := preload("res://view/biomes/sidewalk.gd")
const Wildlife := preload("res://view/biomes/wildlife_models.gd")
const Landforms := preload("res://view/biomes/painted_landforms.gd")
const Conifers := preload("res://view/biomes/painted_conifers.gd")
const Harbor := preload("res://view/biomes/harbor.gd")
const Savanna := preload("res://view/biomes/savanna.gd")
const Woodland := preload("res://view/biomes/woodland.gd")
const Flowers := preload("res://view/biomes/flower_models.gd")
const Models := preload("res://view/biomes/scenery_models.gd")
const Placement := preload("res://view/biomes/scenery_placement.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const MODELS := preload("res://view/biomes/models.res")
const ORIGINAL := preload("res://view/arcade_meshes.res")
const CHUNK := City.BLOCK_LENGTH
const ROAD := Road.DRIVABLE_HALF_WIDTH
const CRASH_LOFT := "cityCrashLoft"
const CITY_FRONT := ["cityShop0", "cityLoft1", "cityOffice0", "cityCivic1", "cityLoft0",
	"cityShop1", "cityOffice1", "cityTowerNew0", "cityLoft1", "cityCivic0"]
const CITY_BACK := ["cityLoft0", "cityOffice0", "cityTowerNew0", "cityOffice1",
	"cityTowerNew1", "cityCivic0", "cityLoft1", "cityTowerNew1"]
const DETAIL_MODELS := ["meadow_bloom", "meadow_wheat", "heather", "fern_bank", "mushroom_ring", "mesa_scrub",
	"canyon_grass", "canyon_thorn", "oasis_reeds", "dune_grass", "sea_pink", "snow_grass", "seaFoam0",
	"villageWheat", "villageWheatFar", "cityShopLight"] + Flowers.WILD + Flowers.CROPS

class Stream:
	var state: int
	func _init(seed_value: int) -> void:
		state = (seed_value * 2654435761 + 12345) & 0xffffffff
	func next() -> float:
		state = (1664525 * state + 1013904223) & 0xffffffff
		return state / 4294967296.0
	func variant(count := 3) -> int:
		return floori(next() * count)
	func fork() -> Stream:
		return Stream.new(variant(0x7fffffff))

var index: int
var start: int
var run:
	set(course):
		run = course
		if grid:
			grid.run = course
var harbor_crane := Vector4.ZERO
var light_mounts := PackedVector4Array()
var road_expansion := 0.0
var _theme: String
var _deadline_usec := 0
var grid: Grid
var layout: Placement
var relief: SurfaceTool
var _groups: Dictionary[String, Array] = {}
var _animated: Array[Actor] = []
var _walkers: Array[int] = []
var _sails: Array[MeshInstance3D] = []
var rng: Stream
var _phases: Stream
static var _wall_arrays: Array = []
static var _mesh_cache: Dictionary[String, Mesh] = {}
static var _rock_contacts: Dictionary[String, PackedVector3Array] = {}

func budget_spent() -> bool:
	return _deadline_usec > 0 and Time.get_ticks_usec() >= _deadline_usec

func add_mesh(mesh: Mesh, label: String) -> void:
	if not mesh or mesh.get_surface_count() == 0:
		return
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.custom_aabb = Terrain.bent_bounds(mesh.get_aabb())
	add_child(instance)

## Les bibliothèques importées sont déjà en mémoire. Construire une fois les variantes
## procédurales du parcours, sans créer de tronçons ni consulter la graine du joueur.
static func prepare_models(tree: SceneTree = null) -> void:
	var keys := Harbor.MODELS + Savanna.MODELS + CITY_FRONT + CITY_BACK + Woodland.MODELS + DETAIL_MODELS + Flowers.WINGS + [
		"oak", "cypresses", "paddock", "villageArcadeEast", "villageArcadeWest", "cityCafe", "cityHotel",
		"hay_bales", "dry_wall", "windmill", "mill_sails", "farm_barn", "flower_cottage", "wild_rose", "road_reflector",
		"villageTractorBlue", "street_tree", "villageSign", "villageBarn", "village_cottage",
		"village_well", "villageTractor", "village_garden", "villageLamp", "villagePlanter", "villageWall",
		"villageLavoir", "villageChurch", "villageFountain", "villageMarket", "mairie-1_1", "ecole1_1",
		"forest_log", "bilberry", "mesa_hoodoo", "mesa_hoodoo_alt", "sandstone_scree",
		"canyon_tree", "canyon_tree_vulture", "canyon_goat", "canyon_nest", "canyon_vulture", "canyon_scree",
		"canyon_bridge", "canyon_spire",
		"mesa_mushroom", "wind_arch", "beach_twins", "oasis_cluster", "sea_stacks", "beacon_rock",
		"oasis_palm", "desert_ruin", "desert_jars", "pyramid0", "beach_parasol", "beach_stones",
		"beach_palm", "driftwood", "lifeguard_station", "bridge_pier", "bridgePortal0", "bridgePost0",
		"bridge_pennant", "channel_buoy", "sailboat1", "sailboat2", "fishingBoat0",
		"cityStreetLamp", "cityTreeBloom", "cityTree", "cityHydrant", "cityNewspaper", "citySignal",
		"cityStreetBlade", "cityMailbox", "cityParkedCar1", "cityMeter", "cityParkedCar0", "cityBench0",
		"metroEntrance0", "cityFountain", "market_kiosk", "cityBollard", CRASH_LOFT + "1", CRASH_LOFT + "4",
		"snow_rack", "snow_bunny", "snowPole0", "snow_rocks", "tree3",
	]
	for prefix in ["tree", "home1_", "home-1_", "shop1_", "shop-1_", "fir", "sandstoneButte",
			"cactus", "seaCliff", "snowSpruce", "snowChalet"]:
		for variant in 3:
			keys.append(prefix + str(variant))
	var budget := preload("res://view/loading_budget.gd").new(tree)
	for key in keys:
		mesh_for(key)
		await budget.checkpoint()

static func add_start_previews(parent: Node3D) -> void:
	# Les surfaces lumineuses et l'écume sont dessinées par lots, comme en course.
	for key in ["citySignal", "cityStreetLamp", "cityTowerNew0", "cityShopLight", "seaFoam0", "bridgePortal0"]:
		mesh_for(key)
	for source in _mesh_cache.values():
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = source
		batch.instance_count = 1
		batch.set_instance_transform(0, Transform3D.IDENTITY)
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = batch
		parent.add_child(instance)
	for kind in Wildlife.SCENES:
		parent.add_child(Wildlife.instantiate(kind))
	for i in Wildlife.WALKERS.size():
		parent.add_child(Wildlife.instantiate("walker%d" % i))

static func mesh_for(key: String) -> Mesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var original: Mesh
	if key in Flowers.WILD or key in Flowers.CROPS or key in Flowers.WINGS:
		original = Flowers.make(key)
	elif key in Harbor.MODELS:
		original = Harbor.make(key)
	elif key in Savanna.MODELS:
		original = Savanna.make(key)
	elif key in Woodland.MODELS:
		original = Woodland.make(key)
	elif key.begins_with(CRASH_LOFT):
		original = CrashSet.intact_mesh()
	elif key.begins_with("city"):
		original = CityBuildings.mesh(key)
		if not original:
			original = CityDecor.mesh(key)
	elif key.begins_with("village") or key.begins_with("home") or key.begins_with("shop"):
		original = VillageBuildings.make(key)
		if not original:
			original = VillageDecor.make(key)
	if not original:
		original = Models.make(key)
	if original:
		_mesh_cache[key] = original
		return original
	var source: Mesh
	match key:
		"tree0", "tree1", "tree2", "tree3": source = Conifers.make("hills", int(key.right(1)))
		"fir0", "fir1", "fir2": source = Conifers.make("forest", int(key.right(1)))
		"snowSpruce0", "snowSpruce1", "snowSpruce2": source = Conifers.make("snow", int(key.right(1)))
		_:
			var item := MODELS.find_item_by_name(key)
			if item >= 0:
				source = MODELS.get_item_mesh(item)
			else:
				source = ORIGINAL.get_item_mesh(ORIGINAL.find_item_by_name(key)).duplicate()
				for i in source.get_surface_count():
					source.surface_set_material(i, Landforms.PAINT)
	var painted := source if key.begins_with("seaFoam") else PaintedMesh.course(source)
	if source.has_meta(&"wind_reach"):
		painted.set_meta(&"wind_reach", source.get_meta(&"wind_reach"))
	_mesh_cache[key] = painted
	return painted

## Le vent déplace les sommets en espace monde, après la mise à l’échelle.
static func wind_margin(mesh: Mesh) -> float:
	return float(mesh.get_meta(&"wind_reach", 0.0)) * 1.04

## Les positions longitudinales sont locales à la parcelle. L’écart latéral
## est donné pour trois voies et s’élargit automatiquement en coopération.
func add_model(key: String, local_z: float, x: float, size := 1.0, yaw := 0.0,
		support := Placement.Support.GROUND, motion := "", lift := 0.0, root_radius := 0.0) -> bool:
	var z := start + local_z
	if local_z < 0.0 or local_z > CHUNK or Terrain.biome_at(z, run) != _theme:
		return false
	var living := not motion.is_empty() and Wildlife.scene(key) != null
	var source := null if living else mesh_for(key)
	var bounds := Wildlife.bounds(key) if living else source.get_aabb()
	var model_scale := Vector3.ONE * size
	if key == "windmill":
		# Réserver tout le disque parcouru par les ailes, même lorsqu'elles sont en diagonale.
		var radius := Vector3(Models.SAIL_RADIUS, Models.SAIL_RADIUS, 0.28)
		bounds = bounds.merge(AABB(Models.HUB - radius, 2.0 * radius))
	if key in ["bridgePortal0", "bridge_pier"]:
		model_scale.x *= 1.0 + road_expansion / (6.34 + Road.LANE_WIDTH)
	var offset := x + signf(x) * road_expansion
	var heading := yaw + atan(Road.road_slope(z)) if not motion.is_empty() else yaw
	if key.begins_with("fir") and _theme == "forest":
		model_scale.y *= 1.32
	var basis := Basis(Vector3.UP, -heading).scaled(model_scale)
	var excursion: Vector3 = Actor.EXCURSIONS.get(motion, Vector3.ZERO)
	var flex := 0.0 if living else wind_margin(source)
	if key.begins_with("seaCliff") or key == "beach_stones":
		var center := Vector3(Grid.center_at(z) + offset, 0.0, -local_z)
		lift = _beach_rock_lift(key, source, Transform3D(basis, center))
	var site := layout.place(key, _theme, bounds, local_z, offset, basis, support, lift, excursion,
		motion in Actor.TURNING, root_radius, flex)
	if not site:
		return false
	if motion.is_empty():
		add_pose(key, site.pose)
		if key == "windmill":
			var pivot := Node3D.new()
			pivot.transform = site.pose.translated_local(Models.HUB)
			add_child(pivot)
			var sails := MeshInstance3D.new()
			sails.mesh = mesh_for("mill_sails")
			sails.extra_cull_margin = 48.0
			pivot.add_child(sails)
			_sails.append(sails)
		return true
	var actor := Actor.new()
	actor.body_scale = size
	actor.base = site.pose.origin
	actor.motion = motion
	actor.along = z
	actor.offset = offset
	actor.elevation = site.elevation
	actor.yaw = heading
	actor.on_water = support == Placement.Support.WATER
	_add_actor(actor, key, source)
	return true

func _add_actor(actor: Actor, key: String, source: Mesh) -> void:
	actor.name = "%s_%d" % [key, _animated.size()]
	actor.phase = _phases.next() * TAU
	actor.setup(key, source)
	actor.animate(run.time, grid)
	add_child(actor)
	_animated.append(actor)

func add_patch(key: String, center: Vector2, span: Vector2, count: int, size := 1.0, root := 0.0) -> void:
	var spin := rng.next() * TAU
	for i in count:
		if budget_spent():
			await placement_resumed
		var angle := spin + i * 2.399963
		var radius := 0.32 + 0.68 * rng.next()
		var pos := center + Vector2(cos(angle), sin(angle)) * span * radius
		add_model(key, pos.x, pos.y, size * (0.66 + 0.68 * rng.next()), rng.next() * TAU,
			Placement.Support.GROUND, "", 0.0, root)

func add_field_wall(from: float, to: float, offset: float) -> void:
	var length := to - from
	if length < 9.0:
		return
	# La travée suit le tracé et le niveau du sol, avec une emprise vérifiée par tronçon court.
	var source := mesh_for("dry_wall") as ArrayMesh
	var profile := source.get_aabb()
	var steps := ceili(length / Grid.STEP)
	var anchors := PackedVector3Array()
	var parts: Array[AABB] = []
	for i in steps + 1:
		var z := lerpf(from, to, float(i) / steps)
		var x := Grid.center_at(start + z) + offset + signf(offset) * road_expansion
		var anchor := Vector3(x, grid.height(x, start + z) - 0.07, -z)
		if i > 0:
			var previous := anchors[i - 1]
			var low := previous.min(anchor) + Vector3(profile.position.x, profile.position.y, 0)
			var high := previous.max(anchor) + Vector3(profile.end.x, profile.end.y, 0)
			parts.append(AABB(low, high - low))
		anchors.append(anchor)
	if not layout.reserve_ground_strip("dry_wall", _theme, parts):
		return
	# Relire un maillage déjà envoyé au GPU bloque le rendu. Chaque tronçon
	# déforme sa copie des sommets et partage les autres données de surface.
	if _wall_arrays.is_empty():
		_wall_arrays = source.surface_get_arrays(0)
	var arrays := _wall_arrays.duplicate()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX].duplicate()
	for i in vertices.size():
		var vertex := vertices[i]
		var progress := clampf((0.5 - vertex.z / Models.WALL_LENGTH) * steps, 0.0, steps)
		var step := mini(floori(progress), steps - 1)
		vertices[i] = anchors[step].lerp(anchors[step + 1], progress - step) + Vector3(vertex.x, vertex.y, 0.0)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, source.surface_get_material(0))
	add_mesh(mesh, "dry_wall_" + str(get_child_count()))

func add_walkers(side: int, from: int, to: int, count: int, pedestrians: Stream) -> void:
	var city := _theme == "city"
	var height := City.SIDEWALK_TOP if city else Village.WALK_TOP
	for path in Sidewalk.paths(layout, side, from, to, city):
		var model := pedestrians.variant(Wildlife.WALKERS.size())
		if not layout.reserve_ground_strip("walker%d" % model, _theme, path.parts):
			continue
		# Dans une file, les demi-tours sont décalés de moins d'une seconde.
		# Même à 1,27 m/s, il reste plus d'un mètre entre les deux silhouettes.
		var length := float(path.parts.size())
		var pair := city and count >= 2 and length >= 9.0
		var gap := 2.1 + pedestrians.next() * 0.8 if pair else 0.0
		var start_phase := pedestrians.next() * TAU
		for i in (2 if pair else 1):
			if _walkers.size() == Wildlife.WALKERS.size():
				return
			while model in _walkers:
				model = (model + 1) % Wildlife.WALKERS.size()
			_walkers.append(model)
			var actor := Actor.new()
			actor.motion = "walk" if city else "stroll"
			actor.walk_radius = (length - gap) * 0.5
			actor.walk_phase = start_phase
			actor.walk_delay = 0.73 * i
			var local := path.first + actor.walk_radius + gap * i
			actor.along = start + local
			actor.yaw = atan(Road.road_slope(actor.along))
			actor.offset = path.offset
			actor.base = Vector3(Grid.center_at(actor.along) + path.offset, height, -local)
			_add_actor(actor, "walker%d" % model, null)
			count -= 1
			if count == 0:
				return

func _beach_rock_lift(key: String, mesh: Mesh, pose: Transform3D) -> float:
	if not _rock_contacts.has(key):
		var contacts := {}
		var vertices := mesh.get_faces()
		for i in range(0, vertices.size(), 3):
			for edge in 3:
				var point := vertices[i + edge]
				var next := vertices[i + (edge + 1) % 3]
				if point.y <= 0.001:
					contacts[point] = true
					if next.y <= 0.001:
						contacts[point.lerp(next, 0.5)] = true
		_rock_contacts[key] = PackedVector3Array(contacts.keys())
	var center_y := grid.height(pose.origin.x, start - pose.origin.z)
	var lift := 0.0
	# Enfoncer la base dans le talus, y compris du côté aval.
	for contact in _rock_contacts[key]:
		var point := pose * contact
		lift = minf(lift, grid.height(point.x, start - point.z) - center_y - point.y - 0.05)
	return lift

func add_pose(key: String, pose: Transform3D) -> void:
	if not _groups.has(key):
		_groups[key] = []
	_groups[key].append(pose)
	if RoadsideLights.MOUNTS.has(key):
		var mount: Vector4 = RoadsideLights.MOUNTS[key]
		var point := pose * Vector3(mount.x, mount.y, mount.z)
		light_mounts.append(Vector4(point.x, point.y, point.z, mount.w))
