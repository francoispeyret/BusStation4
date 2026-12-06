extends Node3D
## Les décors d'une section sont groupés par modèle et préparés hors écran.

const CrashSet := preload("res://view/boss_crash.gd")
const Lots := preload("res://view/biomes/city_lots.gd")
const Taxi := preload("res://arcade/bosses/taxi.gd")
const City := preload("res://view/biomes/city_layout.gd")
const CityBuildings := preload("res://view/biomes/city_buildings.gd")
const CityDecor := preload("res://view/biomes/city_decor.gd")
const Village := preload("res://view/biomes/village_layout.gd")
const VillageBuildings := preload("res://view/biomes/village_buildings.gd")
const VillageDecor := preload("res://view/biomes/village_decor.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const Grid := preload("res://view/biomes/terrain_grid.gd")
const Road := preload("res://arcade/road.gd")
const Actor := preload("res://view/biomes/inhabitants.gd")
const Wildlife := preload("res://view/biomes/wildlife_models.gd")
const Landforms := preload("res://view/biomes/painted_landforms.gd")
const Conifers := preload("res://view/biomes/painted_conifers.gd")
const Models := preload("res://view/biomes/scenery_models.gd")
const Placement := preload("res://view/biomes/scenery_placement.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const Shadows := preload("res://view/scenery_shadows.gd")
const MODELS := preload("res://view/biomes/models.res")
const ORIGINAL := preload("res://view/arcade_meshes.res")
const CHUNK := City.BLOCK_LENGTH
const ROAD := Road.DRIVABLE_HALF_WIDTH
const GROUPS_PER_STEP := 8
const CRASH_LOFT := "cityCrashLoft"
const CITY_FRONT := ["cityShop0", "cityLoft1", "cityOffice0", "cityCivic1", "cityLoft0",
	"cityShop1", "cityOffice1", "cityTowerNew0", "cityLoft1", "cityCivic0"]
const CITY_BACK := ["cityLoft0", "cityOffice0", "cityTowerNew0", "cityOffice1",
	"cityTowerNew1", "cityCivic0", "cityLoft1", "cityTowerNew1"]
const DETAIL_MODELS := ["meadow_bloom", "meadow_wheat", "heather", "fern_bank", "mushroom_ring", "mesa_scrub",
	"oasis_reeds", "dune_grass", "snow_grass", "seaFoam0", "villageWheat"]

class Stream:
	var state: int
	func _init(seed_value: int) -> void:
		state = (seed_value * 2654435761 + 12345) & 0xffffffff
	func next() -> float:
		state = (1664525 * state + 1013904223) & 0xffffffff
		return state / 4294967296.0
	func variant() -> int:
		return floori(next() * 3)

var index: int
var start: int
var run:
	set(course):
		run = course
		if _grid:
			_grid.run = course
var _road_expansion := 0.0
var _theme: String
var _themes: Array[String] = []
var _theme_index := 0
var _group_index := 0
var _group_keys: Array[String] = []
var _grid: Grid
var _layout: Placement
var _relief: SurfaceTool
var _crash_lofts: Dictionary[int, MultiMeshInstance3D] = {}
var _groups: Dictionary[String, Array] = {}
var _animated: Array[Actor] = []
var _shadows: Shadows
var _moving_shadows: Array[Actor] = []
var _footprints: Array[Transform3D] = []
var _shadow_poses: Array[Transform3D] = []
var _static_shadow_count := 0
var _rng: Stream
var _phases: Stream
static var _mesh_cache: Dictionary[String, Mesh] = {}
static var _rock_contacts: Dictionary[String, PackedVector3Array] = {}

func begin_build(course, chunk_index: int, grid: Grid) -> void:
	_grid = grid
	run = course
	_road_expansion = run.road_half_width - Road.ROAD_HALF_WIDTH
	index = chunk_index
	start = index * CHUNK
	_themes.append(Terrain.biome_at(start, run))
	var last := Terrain.biome_at(start + CHUNK - 0.000001, run)
	if _themes[0] != last:
		_themes.append(last)
	_layout = Placement.new(grid, CHUNK)
	_relief = SurfaceTool.new()
	_relief.begin(Mesh.PRIMITIVE_TRIANGLES)
	_relief.set_material(Landforms.PAINT)
	var extents: Array[AABB] = []
	for biome in _themes:
		Landforms.append_bank(_relief, grid, CHUNK, biome, extents)
	for extent in extents:
		_layout.reserve_landform(extent)

func advance_build() -> bool:
	if _theme_index < _themes.size():
		_theme = _themes[_theme_index]
		_rng = Stream.new(index + 911)
		_phases = Stream.new(index + 337)
		match _theme:
			"hills": _hills()
			"village": _village()
			"forest": _forest()
			"mesa": _mesa()
			"desert": _desert()
			"beach": _beach()
			"bridge": _bridge()
			"city": _city()
			"snow": _snow()
			Road.JUNCTION_BIOME: _junction()
		_theme_index += 1
		return false
	if _layout:
		_add_mesh(_relief.commit(), "ReliefPeint")
		if _layout.footing_count:
			_add_mesh(_layout.footing.mesh(), "Soubassements")
		_relief = null
		_layout = null
		_group_keys = _groups.keys()
		return false
	var deadline := mini(_group_index + GROUPS_PER_STEP, _group_keys.size())
	for i in range(_group_index, deadline):
		_add_group(_group_keys[i])
	_group_index = deadline
	if _group_index < _group_keys.size():
		return false
	_groups.clear()
	_group_keys.clear()
	_static_shadow_count = _shadow_poses.size()
	for actor in _animated:
		if actor.on_water or actor.elevation > 2.0:
			continue
		_moving_shadows.append(actor)
		var footprint := Shadows.footprint(actor.mesh)
		_footprints.append(footprint)
		_shadow_poses.append(actor.transform * footprint)
	_shadows = Shadows.new()
	_shadows.build(_shadow_poses)
	_shadow_poses.clear()
	add_child(_shadows)
	return true

func _add_mesh(mesh: Mesh, label: String) -> void:
	if not mesh or mesh.get_surface_count() == 0:
		return
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.extra_cull_margin = 48.0
	add_child(instance)

func _add_group(key: String) -> void:
	var transforms := _groups[key]
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = _mesh(key)
	multi.instance_count = transforms.size()
	for i in transforms.size():
		multi.set_instance_transform(i, transforms[i])
	var group := MultiMeshInstance3D.new()
	group.name = key
	group.multimesh = multi
	if key.begins_with(CRASH_LOFT):
		_crash_lofts[int(key.trim_prefix(CRASH_LOFT))] = group
	if key in DETAIL_MODELS:
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif key not in ["bridgePortal0", "bridge_pier"]:
		if key in CITY_FRONT or key in CITY_BACK or key.begins_with(CRASH_LOFT):
			for pose: Transform3D in transforms:
				var footprint := Shadows.footprint(multi.mesh, pose.basis.get_scale())
				_shadow_poses.append(Transform3D(pose.basis.orthonormalized(), pose.origin) * footprint)
		else:
			var footprint := Shadows.footprint(multi.mesh)
			for pose: Transform3D in transforms:
				_shadow_poses.append(pose * footprint)
	group.extra_cull_margin = 48.0
	add_child(group)

static func _mesh(key: String) -> Mesh:
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var original: Mesh
	if key.begins_with(CRASH_LOFT):
		original = CrashSet.intact_mesh()
	elif key.begins_with("city"):
		original = CityBuildings.mesh(key)
		if not original:
			original = CityDecor.mesh(key)
	elif key.begins_with("village"):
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
		"tree0": source = Conifers.make("hills", 0)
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

func matches_route(course) -> bool:
	return _themes.front() == Terrain.biome_at(start, course) \
		and _themes.back() == Terrain.biome_at(start + CHUNK - 0.000001, course)

func animate(time: float, reduced_motion: bool) -> void:
	if not _crash_lofts.is_empty():
		var boss = run.boss_for_scenery()
		if boss is Taxi and boss.crash_lot != null and boss.crash_lot.section_start == start:
			var loft: MultiMeshInstance3D = _crash_lofts.get(boss.crash_lot.row)
			if loft:
				loft.hide()
	if absf(run.road_z - (start + CHUNK * 0.5)) > 191.0:
		return
	for actor in _animated:
		actor.animate(0.0 if reduced_motion else time, _grid)
	for i in _moving_shadows.size():
		var actor := _moving_shadows[i]
		var flat_basis := Basis(Vector3.UP, actor.rotation.y).scaled(actor.scale)
		_shadows.multimesh.set_instance_transform(_static_shadow_count + i, Transform3D(flat_basis, actor.position) * _footprints[i])

func _add(key: String, local_z: float, x: float, size := 1.0, yaw := 0.0,
		support := Placement.Support.GROUND, motion := "", lift := 0.0, root_radius := 0.0) -> bool:
	var z := start + local_z
	if local_z < 0.0 or local_z > CHUNK or Terrain.biome_at(z, run) != _theme:
		return false
	var wildlife := Wildlife.get_model(key) if not motion.is_empty() else null
	var source := wildlife.body if wildlife else _mesh(key)
	var bounds := wildlife.bounds if wildlife else source.get_aabb()
	var model_scale := Vector3.ONE * size
	if key in ["bridgePortal0", "bridge_pier"]:
		model_scale.x *= 1.0 + _road_expansion / (6.34 + Road.LANE_WIDTH)
	var offset := x + signf(x) * _road_expansion
	var heading := yaw + atan(Road.road_slope(z)) if not motion.is_empty() else yaw
	var basis := Basis(Vector3.UP, -heading).scaled(model_scale)
	var excursion: Vector3 = Actor.EXCURSIONS.get(motion, Vector3.ZERO)
	var flex := float(source.get_meta(&"wind_reach", 0.0)) * 1.04
	if key.begins_with("seaCliff") or key == "beach_stones":
		var center := Vector3(Grid.center_at(z) + offset, 0.0, -local_z)
		lift = _beach_rock_lift(key, source, Transform3D(basis, center))
	var site := _layout.place(key, _theme, bounds, local_z, offset, basis, support, lift, excursion,
		motion in Actor.TURNING, root_radius, flex)
	if not site:
		return false
	if motion.is_empty():
		_group_pose(key, site.pose)
		return true
	var actor := Actor.new()
	actor.name = "%s_%d" % [key, _animated.size()]
	actor.mesh = source
	actor.extra_cull_margin = 48
	actor.body_scale = size
	actor.base = site.pose.origin
	actor.motion = motion
	actor.along = z
	actor.offset = offset
	actor.phase = _phases.next() * TAU
	actor.elevation = site.elevation
	actor.yaw = heading
	actor.on_water = support == Placement.Support.WATER
	if support == Placement.Support.AIR:
		actor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	actor.rig(wildlife)
	actor.animate(run.time, _grid)
	add_child(actor)
	_animated.append(actor)
	return true

func _patch(key: String, center: Vector2, span: Vector2, count: int, size := 1.0, root := 0.0) -> void:
	var spin := _rng.next() * TAU
	for i in count:
		var angle := spin + i * 2.399963
		var radius := 0.32 + 0.68 * _rng.next()
		var pos := center + Vector2(cos(angle), sin(angle)) * span * radius
		_add(key, pos.x, pos.y, size * (0.66 + 0.68 * _rng.next()), _rng.next() * TAU,
			Placement.Support.GROUND, "", 0.0, root)

func _hills() -> void:
	var side := -1.0 if index % 2 else 1.0
	for i in 4:
		_add("ewe", 16.0 + 4.3 * i + _rng.next() * 1.4, side * (13.7 + 3.1 * _rng.next()),
			0.76 + 0.38 * _rng.next(), _rng.next() * TAU, Placement.Support.GROUND, "graze")
	_add("hay_bales", 38.0 + _rng.next() * 13, -side * (14.3 + _rng.next() * 6), 1.07, 0.46 * side)
	if posmod(index, 2) == 1:
		_add("swallow", 42.0, side * 16.5, 1.35, 0.0, Placement.Support.AIR, "dart", 3.7)
	var wall_start := 6.7 + 1.3 * sin(index * 2.4)
	_field_wall(wall_start, wall_start + Models.WALL_LENGTH, -side * (ROAD + 2.3))
	if posmod(index, 3) == 1:
		_add("farm_barn", 48.0, -side * 14.43, 0.93, -side * PI * 0.39, Placement.Support.FOUNDATION)
	for i in 29:
		var s := -1 if i % 2 else 1
		var z := 3.8 + _rng.next() * 64.4
		var gap := 5.2 + _rng.next() * 7.5 if i < 10 else 13 + _rng.next() * 35.0
		var key := "tree%d" % _rng.variant()
		_add(key, z, s * (ROAD + gap), 3.5 + _rng.next() * 5.5, TAU * _rng.next(), Placement.Support.GROUND, "", 0.0, 0.25)
	for i in 8:
		var x := (ROAD + 2.0 + _rng.next() * 12.0) * (side if i % 3 else -side)
		var z := 5.0 + i * 8.6
		_patch("meadow_bloom" if i % 3 == 0 else "meadow_wheat", Vector2(z, x), Vector2(4.7, 2.4), 7, 1.12)
	for z in [4, 28, 52]:
		for s in [-1, 1]:
			_add("post", z, s * (ROAD + 0.99))

func _junction() -> void:
	for i in 14:
		var local := 3.8 + i * 4.7 + _rng.next() * 2.8
		var z := start + local
		var lap := Terrain.lap_at(z)
		var from_marker := z - Road.z_for_lap(lap)
		var edge := Road.junction_offset(z, lap) + ROAD
		var side := -1.0 if i % 2 == 0 else 1.0
		# Dégager l’approche du panneau.
		var margin := 5.7
		if absf(from_marker - (Road.JUNCTION_START - 20.0)) < 9.0:
			margin = 13.0
		var key := "tree0" if side < 0 else "fir%d" % _rng.variant()
		var offset := side * (edge + margin + 14.0 * _rng.next())
		var size := 4.6 + _rng.next() * 5.2
		var yaw := TAU * _rng.next()
		if absf(Terrain.junction_light(offset, z)) < 0.35:
			_add(key, local, offset, size, yaw, Placement.Support.GROUND, "", 0.0, 0.25)
		var detail := "meadow_bloom" if side < 0 else "snow_rocks"
		_add(detail, local, side * (edge + 1.2 + 3.0 * _rng.next()), 0.76 + _rng.next() * 0.45, TAU * _rng.next())

func _field_wall(from: float, to: float, offset: float) -> void:
	var length := to - from
	if length < 9.0:
		return
	# La travée suit le tracé et le niveau du sol, avec une emprise vérifiée par tronçon court.
	var source := _mesh("dry_wall") as ArrayMesh
	var profile := source.get_aabb()
	var steps := ceili(length / Grid.STEP)
	var anchors := PackedVector3Array()
	var parts: Array[AABB] = []
	for i in steps + 1:
		var z := lerpf(from, to, float(i) / steps)
		var x := Grid.center_at(start + z) + offset + signf(offset) * _road_expansion
		var anchor := Vector3(x, _grid.height(x, start + z) - 0.07, -z)
		if i > 0:
			var previous := anchors[i - 1]
			var low := previous.min(anchor) + Vector3(profile.position.x, profile.position.y, 0)
			var high := previous.max(anchor) + Vector3(profile.end.x, profile.end.y, 0)
			parts.append(AABB(low, high - low))
		anchors.append(anchor)
	if not _layout.reserve_ground_strip("dry_wall", _theme, parts):
		return
	var arrays := source.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in vertices.size():
		var vertex := vertices[i]
		var progress := clampf((0.5 - vertex.z / Models.WALL_LENGTH) * steps, 0.0, steps)
		var step := mini(floori(progress), steps - 1)
		vertices[i] = anchors[step].lerp(anchors[step + 1], progress - step) + Vector3(vertex.x, vertex.y, 0.0)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, source.surface_get_material(0))
	_add_mesh(mesh, "dry_wall_" + str(get_child_count()))
	var shadow := Shadows.footprint(source, Vector3(1.0, 1.0, length / (steps * Models.WALL_LENGTH)))
	for i in steps:
		var heading := Basis(Vector3.UP, -atan2(anchors[i + 1].x - anchors[i].x, length / steps))
		_shadow_poses.append(Transform3D(heading, anchors[i].lerp(anchors[i + 1], 0.5)) * shadow)

func _village() -> void:
	var plan := _grid.village
	for side: int in [-1, 1]:
		if plan.has_path(side):
			var z := start + Village.CROSS
			var edge: float = Grid.center_at(z) + side * run.road_half_width
			var tip: float = Grid.center_at(z) + side * (run.drivable_half_width + plan.path_depth(side))
			_layout.reserve_landform(AABB(Vector3(minf(edge, tip) - 1.4, -1.0, -Village.CROSS - Village.CROSS_HALF),
				Vector3(absf(tip - edge) + 2.8, 8.0, 2.0 * Village.CROSS_HALF)))
			_add("villageSign", Village.CROSS - Village.CROSS_HALF - 1.0, side * (ROAD + 1.25), 0.84, -side * 0.20)
		if plan.built_up(side):
			_village_streets(side, plan)
		else:
			_village_farm(side, plan)
		var hedge := plan.field_band(side).y + 3.2
		for span in plan.spans(side, 4.5, 3.4):
			for i in maxi(0, floori((span.y - span.x) / 8.0)):
				var z := span.x + 3.4 + i * 8.0 + _rng.next() * 2.1
				_add("tree%d" % (1 + _rng.variant() % 2), z, side * (ROAD + hedge + 3.0 * _rng.next()),
					5.2 + 3.0 * _rng.next(), _rng.next() * TAU)
		_village_wheat(side, plan)

func _village_streets(side: int, plan: Village) -> void:
	var square := plan.square(side)
	var town_hall := plan.quarter == 7 and side < 0
	var school := plan.quarter == 8 and side > 0
	if square:
		var church := plan.quarter == 5
		_add("villageChurch" if church else "villageMarket", 54.0, side * (ROAD + (23.0 if church else 18.2)),
			1.0, side * PI * 0.50, Placement.Support.FOUNDATION)
		_add("villageFountain", 54.0, side * (ROAD + 8.5))
		for z: float in [42.4, 65.2]:
			_add("street_tree", z, side * (ROAD + 10.8), 1.48)
			_add("cityBench0", z, side * (ROAD + 7.1), 0.96, side * PI * 0.53)
			_add("villagePlanter", z, side * (ROAD + 4.5), 1.0, side * PI * 0.50)
	elif town_hall or school:
		var kind := "mairie" if town_hall else "ecole"
		_add("%s%d_1" % [kind, side], 43.5, side * (ROAD + 9.4), 1.10, 0.0, Placement.Support.FOUNDATION)
	elif plan.quarter == 4 and side > 0:
		_add("villageLavoir", 52.0, side * (ROAD + 22.2), 1.0, side * PI * 0.50, Placement.Support.FOUNDATION)
	for span in plan.spans(side, 1.10, 0.8):
		var main := span
		if square:
			main.y = minf(main.y, Village.SQUARE_FROM - 0.2)
		if town_hall or school:
			_village_houses(side, Vector2(main.x, minf(main.y, 35.0)), 0, plan.quarter)
			main.x = maxf(main.x, 52.0)
		_village_houses(side, main, 0, plan.quarter)
		_village_houses(side, span, 1, plan.quarter)
		_village_houses(side, span, 2, plan.quarter)
	for z: float in [6.8, 19.0, 43.1, 65.8]:
		if not plan.in_path(side, z, 2.0):
			_add("villageLamp", z, side * (ROAD + 0.88))
	for z: float in [11.1, 25.5, 49.1, 60.2]:
		if not plan.in_path(side, z, 3.25) and (not square or z < Village.SQUARE_FROM):
			var key := "villagePlanter" if posmod(floori(z) + side, 3) == 0 else "villageWall"
			_add(key, z, side * (ROAD + 2.85), 1.0, PI * 0.5 if key == "villagePlanter" else 0.0)
	var walking_z := 51.0 if side > 0 else 17.4
	_add("walker%d" % _rng.variant(), walking_z, side * (ROAD + 1.5), 1.0, 0.0, Placement.Support.GROUND, "stroll")
	if posmod(index + side, 3) == 0:
		_add("village_cat", 55.0, side * (ROAD + 3.8), 1.14, 0.0, Placement.Support.GROUND, "prowl")

func _village_houses(side: int, span: Vector2, row: int, quarter: int) -> void:
	var length_ := span.y - span.x
	if length_ < 7.65:
		return
	var count := maxi(1, floori(length_ / (9.5 if row == 0 else 10.8)))
	var interval := length_ / count
	for i in count:
		var z := span.x + (i + 0.5) * interval
		var variation := posmod(index * 9 + i * 5 + side * 4 + row, 12)
		var road_gap := 7.0 + float(row) * 11.6 + 0.9 * _rng.next()
		var yaw := atan(Road.road_slope(start + z))
		var key := "home%d_%d" % [side, _rng.variant()]
		var size := 0.95 + 0.10 * _rng.next()
		if row == 0 and quarter >= 3 and quarter <= 8 and posmod(variation + side, 5) == 0 and interval >= 10.0:
			key = "shop%d_%d" % [side, _rng.variant()]
		elif row != 0 and variation % 3 != 0:
			key = "village_cottage"
			yaw += side * PI * 0.5
			size *= 1.17
		var available := interval - 0.55
		var rotated := Transform3D(Basis(Vector3.UP, -yaw), Vector3.ZERO) * _mesh(key).get_aabb()
		size = minf(size, available / rotated.size.z)
		_add(key, z, side * (ROAD + road_gap), size, yaw, Placement.Support.FOUNDATION)
		if row > 0:
			_add("street_tree" if variation % 2 == 0 else "village_garden",
				z + interval * 0.31, side * (ROAD + road_gap - 4.4), 1.28, yaw)

func _village_farm(side: int, plan: Village) -> void:
	if plan.farmyard(side):
		_add("villageBarn", 48.5, side * (ROAD + 15.1), 1.0, side * PI * 0.50, Placement.Support.FOUNDATION)
		_add("village_cottage", 62.0, side * (ROAD + 10.8), 1.34, side * PI * 0.48, Placement.Support.FOUNDATION)
		_add("village_well", 51.8, side * (ROAD + 7.6), 0.88)
		_add("hay_bales", 58.2, side * (ROAD + 16.4), 1.0, side * 0.63)
		var tractor := "villageTractorBlue" if plan.quarter == 10 else "villageTractor"
		_add(tractor, 39.9, side * (ROAD + 5.8), 1.0, -side * PI * 0.33)
	elif (plan.quarter in [0, 12] and side < 0) or (plan.quarter == 2 and side > 0):
		_add("villageTractorBlue", 22.0, side * (ROAD + 6.6), 1.0, side * PI * 0.26)
	var wall_offset := side * (ROAD + 4.5)
	# L'interruption entre les deux parcelles laisse le chemin transversal et l'accès à la ferme dégagés.
	_field_wall(maxf(2.8, plan.first + 1.0), minf(24.8, plan.last - 1.0), wall_offset)
	_field_wall(maxf(43.2, plan.first + 1.0), minf(67.6, plan.last - 1.0), wall_offset)
	for z: float in [5.0, 9.4, 13.8, 18.2, 22.6, 43.4, 47.8, 52.2, 56.6, 61.0, 65.4]:
		if not plan.in_path(side, z, 3.1) and posmod(floori(z) + index, 5) == 0:
			_add("street_tree", z, side * (ROAD + 2.05), 1.62)

func _village_wheat(side: int, plan: Village) -> void:
	var range_ := plan.field_band(side)
	var offset_base: float = run.drivable_half_width
	var bounds := _mesh("villageWheat").get_aabb()
	for span in plan.spans(side, 1.7, 1.8):
		var length_ := span.y - span.x
		if length_ < 4.0:
			continue
		var count := maxi(1, roundi(length_ / 9.4))
		var step := length_ / count
		# Les sillons restent rectilignes quand la chaussée tourne dans la parcelle.
		var edge := side * Grid.center_at(start + span.x)
		for z in range(ceili(span.x), ceili(span.y), Grid.STEP):
			edge = maxf(edge, side * Grid.center_at(start + z))
		edge = maxf(edge, side * Grid.center_at(start + span.y))
		var inside := edge + offset_base + range_.x
		var outside := side * Grid.center_at(start + 0.5 * (span.x + span.y)) + offset_base + range_.y
		var rows := floori((outside - inside) / 1.72)
		for row in rows:
			var x := side * (inside + (row + 0.5) * 1.72)
			for i in count:
				var z := start + span.x + (i + 0.5) * step
				var front_z := z - step * 0.47
				var back_z := z + step * 0.47
				var front_y := Terrain.height_at(x - Grid.center_at(front_z), front_z, run)
				var back_y := Terrain.height_at(x - Grid.center_at(back_z), back_z, run)
				var axis := Vector3(0, back_y - front_y, front_z - back_z)
				var size := Vector3(1.0, 0.92 + 0.13 * _rng.next(), axis.length() / bounds.size.z)
				var basis := Basis.looking_at(axis) * Basis.from_scale(size)
				var origin := Vector3(x, _grid.height(x, z, false) - 0.028, start - z) - basis * (bounds.get_center() * Vector3(1, 0, 1))
				var pose := Transform3D(basis, origin)
				if _layout.is_clear((pose * bounds).grow(0.10)):
					_group_pose("villageWheat", pose)

func _forest() -> void:
	var side := 1 if index % 2 else -1
	_add("stag", 24.0 + _rng.next() * 20.0, side * (ROAD + 4.1 + _rng.next() * 3.1),
		1.05, side * 0.81, Placement.Support.GROUND, "graze")
	if index % 3 == 0:
		_add("stag", 48, side * (ROAD + 7.1), 0.72, side * 1.1, Placement.Support.GROUND, "graze")
	_add("forest_log", 32.5, -side * (ROAD + 3.9), 1.30, side * 0.81, Placement.Support.GROUND, "", 0.0, 0.78)
	var clearing_side := -1 if posmod(index, 4) < 2 else 1
	for s: int in [-1, 1]:
		for row in 4:
			for i in 8:
				var z := (i + 0.20 + 0.60 * _rng.next()) * CHUNK / 8
				var x := s * (ROAD + 6.0 + row * 8.3 + _rng.next() * 4.4)
				var size := 10.1 + _rng.next() * 8.1
				if s == clearing_side and absf(z - 0.52 * CHUNK) < 9.0 + row * 2.5:
					if row % 2 == 1: continue
					size *= 0.49 + row * 0.089
				_add("fir%d" % _rng.variant(), z, x, size, TAU * _rng.next(), Placement.Support.GROUND, "", 0.0, 0.24)
		for i in 5:
			var center := Vector2(8.7 + i * 13.7, s * (ROAD + 2.7 + _rng.next() * 7.1))
			_patch("fern_bank", center, Vector2(4.9, 2.75), 6, 1.40)
			_patch("mushroom_ring" if i % 2 == 0 else "heather", center + Vector2(3.1, s * 0.75), Vector2(2.3, 1.8), 3, 1.1)

func _mesa() -> void:
	var side := 1 if index % 2 else -1
	var lizard_z := 23.8 + _rng.next() * 9.0
	if not _add("rock_lizard", lizard_z, side * (ROAD + 2.0), 1.22, 0.49 * side, Placement.Support.GROUND, "crawl"):
		_add("rock_lizard", lizard_z + 9.7, -side * (ROAD + 2.0), 1.22, -0.49 * side, Placement.Support.GROUND, "crawl")
	_add("condor", 43.5, -side * 22.0, 1.07, 0, Placement.Support.AIR, "soar", 7.6)
	for s: int in [-1, 1]:
		var z := CHUNK * (0.28 + _rng.next() * 0.38)
		_add("sandstoneButte%d" % _rng.variant(), z, s * (54 + _rng.next() * 15), 1.01 + _rng.next() * 0.26)
		for i in 3:
			var local := 12.4 + i * 21.6 + _rng.next() * 3.4
			var offset := s * (ROAD + 4.1 + _rng.next() * 13.5)
			_add("mesa_hoodoo", local, offset + 6.0 * s, 0.69 + 0.44 * _rng.next(), _rng.next() * TAU)
			_add("cactus%d" % _rng.variant(), local - 4.3, offset, 0.76 + _rng.next() * 0.46, 1.3 * _rng.next())
			_patch("mesa_scrub", Vector2(local, offset - 2.0 * s), Vector2(5.1, 3.3), 5, 1.26)
			_patch("sandstone_scree", Vector2(local + 5.7, offset + 3.3 * s), Vector2(4.3, 3.3), 3, 1.25)

func _desert() -> void:
	var side := -1 if index % 2 else 1
	var oasis_planted := false
	for i in 8:
		var z := 4.1 + 8.4 * i
		for s: int in [-1, 1]:
			for x: float in [15.9, 20.7, 29.7, 34.8, 39.9, 46.3]:
				var ring := Terrain.oasis(s * x, start + z)
				if ring > 1.43 and ring < 2.10:
					if _add("oasis_palm", z, s * x, 0.87 + _rng.next() * 0.29, _rng.next() * TAU, Placement.Support.GROUND, "", 0.0, 0.31):
						oasis_planted = true
					_patch("oasis_reeds", Vector2(z + 1.6, s * x), Vector2(3.7, 2.1), 4, 1.16)
	if posmod(index, 4) == 1:
		_add("pyramid0", 39.5, -side * 38.0, 0.65, 0.0, Placement.Support.FOUNDATION)
	if posmod(index, 3) != 0:
		_add("desert_ruin", 29.0, side * (15.8 + _rng.next() * 3.7), 1.01, 0.42 * side, Placement.Support.FOUNDATION)
	if posmod(index, 3) == 0:
		_add("dromedary", 38.5, side * 13.9, 1.04, 0.04, Placement.Support.GROUND, "desert_walk")
		_add("dromedary", 49.0, side * 16.0, 0.77, -0.36, Placement.Support.GROUND, "desert_walk")
	else:
		_add("fennec", 42.5, -side * (ROAD + 3.28), 1.28, 0.02, Placement.Support.GROUND, "prowl")
	for i in (5 if oasis_planted else 4):
		var z := 5.9 + i * 13 + _rng.next() * 4.7
		var offset := (ROAD + 2.4 + _rng.next() * 9.1) * (side if i % 2 == 0 else -side)
		_patch("dune_grass", Vector2(z, offset), Vector2(4.2, 2.6), 4, 1.07)
		if i % 2 == 0:
			_add("sandstone_scree", z + 2.3, offset + side * 8.1, 1.13, 1.71 * i)

func _beach() -> void:
	if posmod(index, 3) == 2:
		_add("lifeguard_station", 38.0, 12.63, 1.0, -PI * 0.43, Placement.Support.FOUNDATION)
	_add("shore_crab", 21.5 + 6.1 * _rng.next(), 15.9, 1.15, 0.18, Placement.Support.GROUND, "scuttle")
	_add("seaTurtle0", 54.0, 16.7, 1.08, 1.18, Placement.Support.GROUND, "crawl")
	for i in 3:
		_add("gull", 13.0 + i * 13.2, 19.4 + i * 2.7, 0.88 + i * 0.07, 0.0, Placement.Support.AIR, "glide", 5.0 + i * 1.2)
	for i in 5:
		var z := 7.9 + i * 13.8
		_add("seaCliff%d" % posmod(i + index, 3), z, -(ROAD + 12.0 + _rng.next() * 14), 0.76 + _rng.next() * 0.63, _rng.next() * TAU)
		_add("seaFoam0", z + 1.2, Terrain.tide(start + z) + 1.75 + _rng.next(), 0.82 + _rng.next() * 0.31, 0.09, Placement.Support.WATER)
		if i % 2 == 0:
			_add("oasis_palm", z, 12.2 + _rng.next() * 3.1, 0.94 + _rng.next() * 0.2, _rng.next() * TAU, Placement.Support.GROUND, "", 0.0, 0.30)
			_add("driftwood", z + 4.3, 15.9 + _rng.next(), 0.83, -0.62)
		_patch("dune_grass", Vector2(z + 3.7, 12.3 + 2.9 * _rng.next()), Vector2(4.8, 1.7), 6, 1.02)
		_patch("beach_stones", Vector2(z + 2.0, -(ROAD + 4.6 + _rng.next() * 5.0)), Vector2(4.5, 3.3), 5, 0.87)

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
	var center_y := _grid.height(pose.origin.x, start - pose.origin.z)
	var lift := 0.0
	# Enfoncer la base dans le talus, y compris du côté aval.
	for contact in _rock_contacts[key]:
		var point := pose * contact
		lift = minf(lift, _grid.height(point.x, start - point.z) - center_y - point.y - 0.05)
	return lift

func _bridge() -> void:
	var side := -1 if posmod(index, 2) else 1
	for i in [19.5, 55.0]:
		_add("bridge_pier", i, 0.0, 1.0, atan(Road.road_slope(start + i)), Placement.Support.DECK)
	if posmod(index, 2) == 0:
		_add("bridgePortal0", 36.0, 0.0, 1.0, atan(Road.road_slope(start + 36.0)), Placement.Support.DECK)
	for s: int in [-1, 1]:
		for i in 8:
			_add("bridgePost0", (i + 0.5) * CHUNK / 8, s * (6.34 + Road.LANE_WIDTH), 1.0, 0, Placement.Support.DECK)
		_add("bridge_pennant", 26.0 if s > 0 else 47.0, s * (6.37 + Road.LANE_WIDTH), 1.08, 0.0 if s > 0 else PI,
			Placement.Support.DECK, "", -0.01)
		_add("channel_buoy", 17.7 if s > 0 else 54.7, s * (18.9 + _rng.next() * 6.7), 1.10, 0.0, Placement.Support.WATER, "bob")
		_add("cormorant", 33.5 if s > 0 else 20.2, s * (19.8 + _rng.next() * 5.3), 1.12,
			0.0, Placement.Support.AIR, "glide", 7.0 + _rng.next() * 2.9)
	var boat := "fishingBoat" if posmod(index, 3) == 0 else "sailboat"
	_add("%s%d" % [boat, posmod(index, 3)], 34.0 + _rng.next() * 5.5, side * (29.0 + _rng.next() * 4.0),
		1.02 + _rng.next() * 0.15, side * (0.37 + _rng.next() * 0.5), Placement.Support.WATER, "sail")
	if posmod(index, 3) != 2:
		_add("humpback0", 45.0 + _rng.next() * 5, -side * (26.0 + _rng.next() * 7.0), 1.19,
			-side * 0.75, Placement.Support.WATER, "swim")
	for s: int in [-1, 1]:
		for i in 3:
			_add("seaFoam0", 9.5 + i * 23.6 + _rng.next() * 4.8, s * (17.3 + _rng.next() * 17.0),
				0.96 + _rng.next() * 0.40, 0.8, Placement.Support.WATER)

func _city() -> void:
	var from := 0.55
	var to := CHUNK - 0.55
	var first_lap := Terrain.lap_at(start)
	if Terrain.biome_at(start, run) != "city":
		from = maxf(from, Road.z_for_lap(first_lap + 1) - start + 0.65)
	if Terrain.biome_at(start + CHUNK - 0.000001, run) != "city":
		to = minf(to, Road.z_for_lap(first_lap + 1) - start - 0.65)
	var crossing := _grid.city_crossing
	var plaza_side := _grid.city_plaza
	var wide := City.widening(run)
	var limits := Lots.limits(crossing)
	var crash_rows: Dictionary[int, int] = {}
	for lot in Lots.crash_lots(start, run):
		var key := "%s%d" % [CRASH_LOFT, lot.row]
		var pose := lot.pose_at(start)
		var site := _layout.place(key, "city", _mesh(key).get_aabb(), lot.z - start,
			pose.origin.x - Grid.center_at(lot.z), pose.basis, Placement.Support.DECK,
			pose.origin.y, Vector3.ZERO, false, 0.0, 0.0)
		if site:
			_group_pose(key, site.pose)
			crash_rows[lot.row] = lot.side
	for side: int in [-1, 1]:
		_city_furniture(side, from, to, crossing, side == plaza_side)
		for row in range(limits.size() - 1):
			if crossing and row == 2:
				continue
			var near := maxf(from, limits[row] + Lots.LOT_MARGIN)
			var far := minf(to, limits[row + 1] - Lots.LOT_MARGIN)
			if far - near < 5.2:
				continue
			var front := Lots.frontage(side, start + near, start + far, run)
			if side == plaza_side and near < City.PLAZA_TO and far > City.PLAZA_FROM:
				front += City.PLAZA_FAR - City.BOULEVARD_SIDEWALK + 0.6
			var back := Lots.rear_edge(run)
			var inner := Lots.inner_edge(front, back)
			if crash_rows.get(row) != side:
				_city_building(side, near, far, front, inner, row, 0)
			if inner < back:
				_city_building(side, near, far, inner + 0.88, back, row, 1)
			for i in City.AVENUES.size():
				var avenue: float = City.AVENUES[i] + wide
				var next: float = City.AVENUES[i + 1] + wide if i + 1 < City.AVENUES.size() else City.EDGE + wide
				var back_curb := City.AVENUE_HALF_WIDTH + City.SIDEWALK_WIDTH if i + 1 < City.AVENUES.size() else 0.0
				_city_building(side, near, far, avenue + City.AVENUE_HALF_WIDTH + City.SIDEWALK_WIDTH + 0.60,
					next - back_curb - 0.65, row, i + 2)

func _city_building(side: int, from: float, to: float, front: float, back: float, row: int, belt: int) -> void:
	if back - front < 5.8:
		return
	var z := 0.5 * (from + to)
	var x := side * 0.5 * (front + back)
	var palette := CITY_FRONT if belt == 0 else CITY_BACK
	var seed := hash(Vector3i(index, row + 13 * belt, side))
	var key: String = palette[posmod(seed, palette.size())]
	var face_boulevard := belt == 0
	var yaw := side * PI * 0.5 if face_boulevard else (PI if belt % 2 == 0 else 0.0)
	var height := 0.91 + 0.20 * _rng.next()
	var dimensions := Vector3(to - from, height, back - front) if face_boulevard else Vector3(back - front, height, to - from)
	var basis := Basis(Vector3.UP, yaw) * Basis.from_scale(dimensions)
	var model := _mesh(key)
	var site := _layout.place(key, "city", model.get_aabb(), z, x - Grid.center_at(start + z), basis,
		Placement.Support.DECK, -0.07, Vector3.ZERO, false, 0.0, 0.0)
	if site:
		_group_pose(key, site.pose)

func _city_furniture(side: int, from: float, to: float, crossing: bool, plaza: bool) -> void:
	var curb: float = run.drivable_half_width
	if crossing:
		_city_prop("citySignal", 22.0 if side > 0 else 42.0, side * (curb + 1.28), PI if side > 0 else 0.0)
		_city_prop("cityStreetBlade", 41.4 if side > 0 else 22.0, side * (curb + 3.26), side * PI * 0.5)
	for z in [7.6, 48.5, 64.0]:
		_city_prop("cityStreetLamp", z, side * (curb + 0.66), PI if side > 0 else 0.0)
	for z in [12.4, 58.2]:
		_city_prop("cityTree", z, side * (curb + 2.45), side * PI * 0.5)
	_city_prop("cityHydrant", 18.5, side * (curb + 0.56))
	_city_prop("cityMailbox" if posmod(index + side, 2) else "cityNewspaper",
		15.7 if side < 0 else 65.8, side * (curb + 1.29), -side * PI * 0.5)
	_city_prop("cityBench0", 5.0, side * (curb + 3.10), -side * PI * 0.5)
	if not plaza and posmod(index + side, 4) == 1:
		_city_prop("metroEntrance0", 50.2, side * (curb + 2.7), side * PI * 0.5)
	if plaza:
		_city_prop("cityFountain", 55.8, side * (curb + 9.0))
		_city_prop("market_kiosk", 65.4, side * (curb + 10.7), side * PI * 0.5)
		_city_prop("cityTree", 44.8, side * (curb + 6.7))
		_city_prop("cityTree", 67.7, side * (curb + 6.7))
		for z in [45.4, 66.0]:
			_city_prop("cityBollard", z, side * (curb + 4.65))
		_add("pigeon", 48.0, side * (ROAD + 11.0), 1.06, 0.0, Placement.Support.GROUND, "walk")
	for z in [14.0, 58.0]:
		_add("walker%d" % _rng.variant(), z, side * (ROAD + 1.28), 1.0, 0.0,
			Placement.Support.GROUND, "walk")
	var wide := City.widening(run)
	for i in 2:
		var avenue: float = side * (City.AVENUES[i] + wide)
		for z in [8.4, 17.4, 47.4, 63.6]:
			if z < from + 2.5 or z > to - 2.5:
				continue
			var lane_side := 1 if posmod(index + floori(z) + i, 3) else -1
			var parked_x := avenue + lane_side * (City.AVENUE_HALF_WIDTH - 1.18)
			var curb_x := avenue + lane_side * (City.AVENUE_HALF_WIDTH + 0.38)
			var center := Grid.center_at(start + z)
			_city_prop("cityParkedCar%d" % posmod(index + floori(z) + side, 2),
				z, parked_x - center, 0.0 if lane_side < 0 else PI, 0.0)
			if i == 0:
				_city_prop("cityMeter", z, curb_x - center)
		for z in [19.9, 60.2]:
			var x := avenue + side * (City.AVENUE_HALF_WIDTH + 1.2) - Grid.center_at(start + z)
			_city_prop("cityStreetLamp", z, x, PI if side > 0 else 0.0)
	if crossing:
		for i in City.AVENUES.size():
			var avenue: float = side * (City.AVENUES[i] + wide)
			var z := 40.1 if i % 2 == 0 else 23.8
			var center := Grid.center_at(start + z)
			_city_prop("cityStreetBlade", z, avenue - center + side * (City.AVENUE_HALF_WIDTH + 0.9), PI * 0.5)

func _city_prop(key: String, local_z: float, offset: float, yaw := 0.0, elevation := City.SIDEWALK_TOP) -> void:
	var model := _mesh(key)
	var basis := Basis(Vector3.UP, yaw)
	var site := _layout.place(key, "city", model.get_aabb(), local_z, offset, basis,
		Placement.Support.DECK, elevation, Vector3.ZERO, false, 0.0, 0.0)
	if site:
		_group_pose(key, site.pose)

func _group_pose(key: String, pose: Transform3D) -> void:
	if not _groups.has(key):
		_groups[key] = []
	_groups[key].append(pose)

func _snow() -> void:
	var side := 1 if index % 2 == 0 else -1
	if posmod(index, 3) != 1:
		var cabin := "snowChalet%d" % _rng.variant()
		if not _add(cabin, 43.8, side * (ROAD + 6.48), 0.98, side * 0.19, Placement.Support.FOUNDATION):
			_add(cabin, 50.7, -side * (ROAD + 5.45), 0.94, -side * 0.12, Placement.Support.FOUNDATION)
		_add("snow_rack", 51.3, side * (ROAD + 3.05), 1.12, -side * 0.60, Placement.Support.FOUNDATION)
	for i in 2:
		_add("snow_hare", 19.7 + i * 8.5, -side * (ROAD + 3.2 + i * 1.3), 1.23 - 0.14 * i, 0.0, Placement.Support.GROUND, "hop")
	if index % 2 == 0:
		_add("skier%d" % _rng.variant(), 44.3, -side * (ROAD + 6.38), 1.0, 0.0, Placement.Support.GROUND, "ski")
	for s: int in [-1, 1]:
		for i in 7:
			var z := (i + 0.24 + _rng.next() * 0.55) * CHUNK / 7
			var offset := s * (ROAD + 5.5 + _rng.next() * (21.5 if i % 2 else 12.5))
			var size := 0.78 + _rng.next() * 0.72
			_add("snowSpruce%d" % _rng.variant(), z, offset, size, _rng.next() * TAU, Placement.Support.GROUND, "", 0.0, 0.30)
		for i in 2:
			_add("snowPole0", i * CHUNK * 0.5 + 7.0, s * (ROAD + 1.49))
		for i in 4:
			var center := Vector2(8.2 + i * 16.8, s * (ROAD + 2.45 + _rng.next() * 6.0))
			_patch("snow_grass", center, Vector2(4.3, 2.0), 5, 0.98)
			_patch("snow_rocks", center + Vector2(2.6, s * 2.5), Vector2(2.9, 2.4), 2, 1.18)
