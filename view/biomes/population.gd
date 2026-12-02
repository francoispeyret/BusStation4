extends Node3D
## Une section de 72 m. La géométrie statique est instanciée par modèle,
## les habitants animés utilisent les trajectoires de la version navigateur.

const Terrain = preload("res://view/biomes/terrain.gd")
const Road = preload("res://arcade/road.gd")
const Actor = preload("res://view/biomes/inhabitants.gd")
const Landforms = preload("res://view/biomes/painted_landforms.gd")
const Conifers = preload("res://view/biomes/painted_conifers.gd")
const Oil = preload("res://view/biomes/oil_pigment.gd")
const Shadows = preload("res://view/scenery_shadows.gd")
const MODELS := preload("res://view/biomes/models.res")
const ORIGINAL := preload("res://view/arcade_meshes.res")
const CHUNK := 72
const ROAD := Road.DRIVABLE_HALF_WIDTH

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
var run
var _road_expansion := 0.0
var _theme: String
var _groups: Dictionary[bool, Dictionary] = {false: {}, true: {}}
var _animated: Array[Actor] = []
var _shadows := Shadows.new()
var _moving_shadows: Array[Actor] = []
var _footprints: Array[Transform3D] = []
var _static_shadow_count := 0
var _rng: Stream
var _phases: Stream
static var _mesh_cache := {}
static var _hills_mesh_cache: Dictionary[String, Mesh] = {}

func build(course, chunk_index: int) -> void:
	run = course
	_road_expansion = run.road_half_width - Road.ROAD_HALF_WIDTH
	index = chunk_index
	start = index * CHUNK
	var first := Terrain.biome_at(start, run)
	var last := Terrain.biome_at(start + CHUNK - 0.000001, run)
	var relief := SurfaceTool.new()
	relief.begin(Mesh.PRIMITIVE_TRIANGLES)
	relief.set_material(Landforms.PAINT)
	var uses_oil := first == "hills" or last == "hills"
	for biome in ([first] if first == last else [first, last]):
		if uses_oil:
			relief.set_uv2(Vector2.ZERO)
		Landforms.append_bank(relief, run, start, CHUNK, biome)
		_theme = biome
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
	var relief_mesh := relief.commit()
	if relief_mesh and relief_mesh.get_surface_count() > 0:
		var banks := MeshInstance3D.new()
		banks.name = "ReliefPeint"
		banks.mesh = relief_mesh
		banks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		banks.extra_cull_margin = 48
		add_child(banks)
	var poses: Array[Transform3D] = []
	for oil: bool in _groups:
		var groups := _groups[oil]
		for key: String in groups:
			var transforms: Array = groups[key]
			var multi := MultiMesh.new()
			multi.transform_format = MultiMesh.TRANSFORM_3D
			multi.mesh = _mesh(key, oil)
			multi.instance_count = transforms.size()
			for i in transforms.size():
				multi.set_instance_transform(i, transforms[i])
			var group := MultiMeshInstance3D.new()
			group.multimesh = multi
			if key.begins_with("meadowPatch") or key.begins_with("meadowGrass") or key.begins_with("seaFoam"):
				group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif key not in ["fenceRail", "bridgePortal0"]:
				var footprint := Shadows.footprint(multi.mesh)
				for pose: Transform3D in transforms:
					poses.append(pose * footprint)
			group.extra_cull_margin = 48
			add_child(group)
		groups.clear()
	_static_shadow_count = poses.size()
	for actor in _animated:
		if actor.lift > 2.0:
			continue
		_moving_shadows.append(actor)
		var footprint := Shadows.footprint(actor.mesh)
		_footprints.append(footprint)
		poses.append(Transform3D(actor.basis, actor.base) * footprint)
	_shadows.build(poses)
	add_child(_shadows)

static func _mesh(key: String, oil := false) -> Mesh:
	if oil:
		if not _hills_mesh_cache.has(key):
			_hills_mesh_cache[key] = _oil_mesh(_mesh(key) as ArrayMesh)
		return _hills_mesh_cache[key]
	if not _mesh_cache.has(key):
		match key:
			"tree0": _mesh_cache[key] = Conifers.make("hills", 0)
			"fir0", "fir1", "fir2": _mesh_cache[key] = Conifers.make("forest", int(key.right(1)))
			"snowSpruce0", "snowSpruce1", "snowSpruce2": _mesh_cache[key] = Conifers.make("snow", int(key.right(1)))
		if _mesh_cache.has(key):
			return _mesh_cache[key]
		var item := MODELS.find_item_by_name(key)
		if item >= 0:
			_mesh_cache[key] = MODELS.get_item_mesh(item)
		else:
			var deco: Mesh = ORIGINAL.get_item_mesh(ORIGINAL.find_item_by_name(key)).duplicate()
			for i in deco.get_surface_count():
				deco.surface_set_material(i, preload("res://view/biomes/course_paint.tres"))
			_mesh_cache[key] = deco
	return _mesh_cache[key]

static func _oil_mesh(source: ArrayMesh) -> ArrayMesh:
	var painted := ArrayMesh.new()
	painted.resource_name = source.resource_name
	for i in source.get_surface_count():
		var primitive := source.surface_get_primitive_type(i)
		var material := source.surface_get_material(i) as ShaderMaterial
		var arrays := source.surface_get_arrays(i)
		if primitive == Mesh.PRIMITIVE_TRIANGLES and material and material.shader == Landforms.PAINT.shader \
				and not material.get_shader_parameter("luminous") and arrays[Mesh.ARRAY_COLOR] != null:
			# Une arête indexée pouvait appartenir à deux faces de même couleur.
			var surface := SurfaceTool.new()
			surface.create_from(source, i)
			surface.deindex()
			arrays = surface.commit_to_arrays()
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			var brush_uvs := PackedVector2Array()
			brush_uvs.resize(vertices.size())
			for j in range(0, vertices.size(), 3):
				var gradient := Oil.face_colors(vertices[j], vertices[j + 1], vertices[j + 2], colors[j], 0.7)
				var uvs := Oil.face_uvs(vertices[j], vertices[j + 1], vertices[j + 2])
				for corner in 3:
					colors[j + corner] = gradient[corner]
					brush_uvs[j + corner] = uvs[corner]
			arrays[Mesh.ARRAY_COLOR] = colors
			arrays[Mesh.ARRAY_TEX_UV2] = brush_uvs
		painted.add_surface_from_arrays(primitive, arrays)
		painted.surface_set_material(i, source.surface_get_material(i))
	return painted

func animate(time: float) -> void:
	for actor in _animated:
		actor.animate(time, run)
	for i in _moving_shadows.size():
		var actor := _moving_shadows[i]
		var flat_basis := Basis(Vector3.UP, actor.rotation.y).scaled(actor.scale)
		_shadows.multimesh.set_instance_transform(_static_shadow_count + i, Transform3D(flat_basis, actor.position) * _footprints[i])

static func near_bus_stop(x: float, z: float) -> bool:
	# Inclut les grands décors et l'excursion maximale des habitants animés.
	return absf(x) <= 30.0 and absf(z - Road.stop_z(Terrain.lap_at(z))) < 23.0

func _allowed(key: String, local_z: float, x: float, keep_near_sign: bool) -> bool:
	var z := start + local_z
	if Terrain.biome_at(z, run) != _theme or near_bus_stop(_expanded_offset(x), z):
		return false
	var encounter = run.boss_for_scenery()
	if encounter != null and encounter.replaces_scenery(key, _expanded_offset(x), z):
		return false
	if x < 0 or x > 16 + Road.LANE_WIDTH or keep_near_sign:
		return true
	var lap := Terrain.lap_at(z)
	var clearance := 4.0 if key in ["post", "fencePost"] else 32.0
	return Road.z_for_lap(lap + 1) - z > clearance and (lap == 1 or z - Road.z_for_lap(lap) > 7.0)

func _add(key: String, local_z: float, x: float, size := 1.0, yaw := 0.0, lift := 0.0, motion := "", on_road := false, keep_near_sign := false) -> void:
	var z := start + local_z
	var phase := _phases.next() * TAU
	if not _allowed(key, local_z, x, keep_near_sign):
		return
	x = _expanded_offset(x)
	var pos := Vector3(Road.road_x(z) + x, lift if on_road else Terrain.height_at(x, z, run) + lift, -local_z)
	var oil := _theme == "hills"
	if motion.is_empty():
		var groups := _groups[oil]
		if not groups.has(key):
			groups[key] = []
		var model_scale := Vector3.ONE * size
		if key == "bridgePortal0":
			model_scale.x *= 1.0 + _road_expansion / (6.34 + Road.LANE_WIDTH)
		groups[key].append(Transform3D(Basis(Vector3.UP, -yaw).scaled(model_scale), pos))
	else:
		var actor := Actor.new()
		actor.mesh = _mesh(key, oil)
		actor.extra_cull_margin = 48
		actor.scale = Vector3.ONE * size
		actor.base = pos
		actor.motion = motion
		actor.along = z
		actor.phase = phase
		actor.lift = lift
		actor.yaw = yaw
		add_child(actor)
		_animated.append(actor)

func _expanded_offset(x: float) -> float:
	return x + signf(x) * _road_expansion

func _hills() -> void:
	var side := -1.0 if index % 2 else 1.0
	for i in 3:
		var z := 14 + i * 4 + _rng.next() * 3
		var x := side * (11 + _rng.next() * 5)
		var yaw := _rng.next() * TAU
		_add("sheep%d" % i, z, x, 0.9 + _rng.next() * 0.21, yaw, 0, "graze")
	var detail := Stream.new(index + 843)
	for i in 32:
		side = 1.0 if i % 2 else -1.0
		var z := detail.next() * CHUNK
		var gap := 4.8 + detail.next() * 5 if i < 10 else 11 + detail.next() * 38
		if not _allowed("tree", z, side * (ROAD + gap), false):
			continue
		var size := 3 + detail.next() * 6
		var kind := 0 if detail.next() < 0.62 else 1 + floori(detail.next() * 2)
		_add("tree%d" % kind, z, side * (ROAD + gap), size)
		if kind == 0: detail.next() # Couleur du sapin choisie par BusCountryside.tree.
	for i in 36:
		var z := detail.next() * CHUNK
		side = 1.0 if detail.next() < 0.5 else -1.0
		var x := side * (ROAD + 0.96 + detail.next() * 27)
		var size := 0.3 + detail.next() * 1.6
		_add("meadowPatch%d" % (0 if i % 3 == 0 else 1), z, x, size, 0, -0.026, "", false, true)
	for i in 31:
		var z := detail.next() * CHUNK
		side = 1.0 if detail.next() < 0.5 else -1.0
		var x := side * (ROAD + 1.2 + detail.next() * 4)
		if Terrain.biome_at(start + z, run) != _theme:
			continue
		if i % 4 == 0:
			_add("meadowRock", z, x, 1, -i, 0, "", false, true)
		else:
			_add("meadowGrass%d" % (0 if i % 5 == 0 else 1), z, x, 1, 0, 0, "", false, true)
			for blade in 3: detail.next()
	var fence_x := (-1.0 if index % 4 < 2 else 1.0) * (ROAD + 2.2)
	for i in 6:
		var z := 6.0 + i * 4.0
		if not _allowed("fencePost", z, fence_x, false): continue
		_add("fencePost", z, fence_x)
		if i == 5: continue
		var x := _expanded_offset(fence_x)
		var a := Vector3(Road.road_x(start + z) + x, Terrain.height_at(x, start + z, run), -z)
		var b := Vector3(Road.road_x(start + z + 4) + x, Terrain.height_at(x, start + z + 4, run), -z - 4)
		var groups := _groups[true]
		if not groups.has("fenceRail"):
			groups["fenceRail"] = []
		for y in [0.43, 0.84]:
			groups["fenceRail"].append(Transform3D(Basis(Vector3.RIGHT, Vector3.UP, a - b), a + Vector3.UP * y))
	for z in [4, 28, 52]:
		for s in [-1, 1]:
			_add("post", z, s * (ROAD + 0.99))
	if posmod(index, 3) == 1:
		_add("chalet", 40, -22, 1, 0, 0, "", false, true)

func _village() -> void:
	for side: int in [-1, 1]:
		var pos := 12 + _rng.next() * 40
		_add("walker%d" % _rng.variant(), pos, side * (ROAD + 1.35), 1, 0, 0, "stroll")
	var lots := Stream.new(index + 2371)
	var depths := {"home":2.75,"shop":3.0,"mairie":3.5,"ecole":3.5}
	for side: int in [-1, 1]:
		for i in 3:
			var lot := posmod(index * 3 + i, 12)
			var z := i * 24 + (8 if side < 0 else 16) + lots.next() * 2
			var kind := "home"
			if side < 0 and lot == 2: kind = "mairie"
			elif side > 0 and lot == 7: kind = "ecole"
			elif (lot + (2 if side > 0 else 0)) % 4 == 0: kind = "shop"
			_add("%s%d_%d" % [kind, side, lots.variant()], z, side * (ROAD + depths[kind] + 5.15))
			if lot % 3 == 1:
				var gap := 4.3 + lots.next()
				var size := 4 + lots.next() * 2.5
				_add("tree%d" % (1 + lots.variant() % 2), z + (11 if side < 0 else -11), side * (ROAD + gap), size)
			if lot % 2 == 0:
				var extra_z := i * 24 + 3 + lots.next() * 17
				var extra_gap := 22 + lots.next() * 8
				_add("home%d_%d" % [side, lots.variant()], extra_z, side * (ROAD + extra_gap))

func _forest() -> void:
	var side := 1.0 if index % 2 else -1.0
	_add("deer0", 19 + _rng.next() * 25, side * (ROAD + 3.5 + _rng.next() * 2), 1, side * 0.8, 0, "graze")
	if index % 3 == 0:
		_add("deer1", 43, side * (ROAD + 6.5), 0.72, side * 1.1, 0, "graze")
	var trees := Stream.new(index + 2371)
	var clearing_side := -1 if posmod(index, 4) < 2 else 1
	for s: int in [-1, 1]:
		for row in 4:
			for i in 8:
				var z := (i + 0.15 + 0.7 * trees.next()) * CHUNK / 8
				var x := s * (ROAD + 5 + row * 8 + trees.next() * 5)
				var size := minf(12 + trees.next() * 7.5, 23.5 - Terrain.height_at(_expanded_offset(x), start + z, run))
				var kind := trees.variant()
				if s == clearing_side and posmod(index, 3) != 2 and absf(z - 0.52 * CHUNK) < 13.0 + row * 2.7:
					if row % 2 == 1:
						continue
					size *= 0.43 + row * 0.09
				_add("fir%d" % kind, z, x, size, TAU * i / 7)

func _mesa() -> void:
	for side: int in [-1, 1]:
		var z := CHUNK * (0.27 + _rng.next() * 0.44)
		var x := side * (31 + _rng.next() * 9)
		if Terrain.lake(x, start + z) > 2.6:
			_add("sandstoneButte%d" % posmod(index + (1 if side > 0 else 0), 3), z, x, 0.69 + _rng.next() * 0.39)
		z = CHUNK * (0.15 + _rng.next() * 0.7)
		x = side * (63 + _rng.next() * 21)
		var size := 1.12 + _rng.next() * 0.48
		_add("sandstoneButte%d" % _rng.variant(), z, x, size)
		for i in 2:
			z = CHUNK * (0.07 + 0.43 * i + _rng.next() * 0.29)
			x = side * (ROAD + 1.5 + _rng.next() * 9)
			if Terrain.lake(x, start + z) > 1.35:
				_add("cactus%d" % i, z, x, 0.58 + _rng.next() * 0.55)
	var side := -1 if posmod(index, 2) else 1
	_add("condor0", CHUNK * 0.58, side * (13 + _rng.next() * 6), 1.1, side * 0.81, 7 + _rng.next() * 3, "soar")

func _desert() -> void:
	if posmod(index, 6) == 2:
		var side := -1 if posmod(floori(index / 6.0), 2) else 1
		for p in [Vector2(0.24,14), Vector2(0.48,11.6), Vector2(0.78,16), Vector2(0.80,37), Vector2(0.30,39)]:
			var size := 0.83 + _rng.next() * 0.34
			_add("palm%d" % _rng.variant(), p.x * CHUNK, side * p.y, size)
	if posmod(index, 10) == 5:
		var side := 1 if posmod(floori(index / 10.0), 2) else -1
		_add("pyramid0", CHUNK * 0.55, side * 33, 1.06, 0, 0, "", true)
	if posmod(index, 3) == 0:
		var side := 1 if posmod(index, 2) else -1
		_add("dromedary0", CHUNK * 0.4, side * 13.4, 1, side * 0.83, 0, "desert_walk")
		_add("dromedary0", CHUNK * 0.51, side * 15.2, 0.77, side * 0.73, 0, "desert_walk")

func _beach() -> void:
	for i in 4:
		var z := CHUNK * (i + 0.25 + _rng.next() * 0.42) / 4
		_add("seaCliff%d" % posmod(i + index, 3), z, -(ROAD + 8 + _rng.next() * 9), 0.75 + _rng.next() * 0.54, _rng.next() * 2)
		if i % 2 == 0:
			_add("seaCliff%d" % posmod(i + index + 1, 3), z, -(33 + _rng.next() * 11), 1.45 + _rng.next() * 0.47)
		_add("seaFoam0", z, 21.9 + _rng.next() * 4, 0.7 + _rng.next() * 0.6, 0.2)
	for i in 2:
		_add("palm%d" % posmod(index + i, 3), CHUNK * (i * 0.5 + 0.16 + _rng.next() * 0.19), 10.8 + _rng.next() * 3.4, 0.84 + _rng.next() * 0.28)
	_add("seaTurtle0", CHUNK * 0.63, 16.2 + _rng.next(), 0.92 + _rng.next() * 0.33, 1.18, 0, "crawl")
	for i in 2:
		_add("gull0", CHUNK * (0.29 + 0.067 * i), 13 + i * 2.2, 1 + i * 0.08, -0.52, 3.7 + i * 0.9, "glide")

func _bridge() -> void:
	for side: int in [-1,1]:
		for i in 8:
			_add("bridgePost0", (i + 0.5) * CHUNK / 8, side * (6.34 + Road.LANE_WIDTH), 1, 0, 0, "", true, true)
	if posmod(index,2) == 0:
		_add("bridgePortal0", CHUNK * 0.52, 0, 1, 0, 0, "", true, true)
	var side := -1 if posmod(index, 2) else 1
	var boat := "fishingBoat" if posmod(index, 3) == 0 else "sailboat"
	_add("%s%d" % [boat, posmod(index, 3)], CHUNK * (0.26 + _rng.next() * 0.2), side * (18 + _rng.next() * 9), 0.96 + _rng.next() * 0.27, side * (0.53 + _rng.next() * 0.51), 0, "sail")
	if posmod(index, 3) != 2:
		_add("humpback0", CHUNK * (0.53 + _rng.next() * 0.16), -side * (17 + _rng.next() * 7), 1.09 + _rng.next() * 0.22, -side * (0.81 + _rng.next() * 0.38), 0, "swim")
	for bank: int in [-1,1]:
		for i in 3:
			_add("seaFoam0", CHUNK * (i + 0.2 + _rng.next() * 0.48) / 3, bank * (15 + _rng.next() * 23), 0.9 + _rng.next() * 0.67, 0.8)

func _city() -> void:
	for side: int in [-1, 1]:
		for i in 3:
			var z := (0.19 + i * 0.5) * CHUNK + _rng.next() * 4 if i < 2 else CHUNK * (0.36 + _rng.next() * 0.28)
			var x := side * (ROAD + 9.8 + _rng.next() * 1.6) if i < 2 else side * (ROAD + 23 + _rng.next() * 5)
			var variant := _rng.variant()
			var size := 0.94 + _rng.next() * 0.14 if i < 2 else 1.08 + _rng.next() * 0.18
			_add("cityTower%d" % variant, z, x, size)
		_add("cityLamp0", 25 if side < 0 else 51, side * (ROAD + 0.95), 1, PI if side < 0 else 0)
		_add("walker%d" % _rng.variant(), 29 if side < 0 else 45, side * (ROAD + 1.7), 1, 0, 0, "walk")
	var side := 1 if index % 2 == 0 else -1
	_add("cityBench0", 14, side * (ROAD + 2.45), 1, PI if side < 0 else 0)
	_add("metroEntrance0", 49, -side * (ROAD + 2.16))

func _snow() -> void:
	for side: int in [-1, 1]:
		for i in 4:
			var z := (i + 0.25 + _rng.next() * 0.55) * CHUNK / 4
			var x := side * (ROAD + 6.0 + _rng.next() * 19)
			var size := 0.90 + _rng.next() * 0.74
			_add("snowSpruce%d" % _rng.variant(), z, x, size, _rng.next() * 1.5)
		for i in 2:
			_add("snowPole0", i * CHUNK * 0.5 + 7, side * (ROAD + 1.49))
	var side := 1 if index % 2 == 0 else -1
	if index % 3 == 0:
		_add("snowChalet%d" % _rng.variant(), CHUNK * 0.65, side * (ROAD + 13), 1, side * 0.30)
	if index % 2 == 0:
		_add("skier%d" % _rng.variant(), CHUNK * 0.28, -side * (ROAD + 3.85), 1, 0, 0, "ski")
	else:
		_add("snowHare0", CHUNK * 0.52, side * (ROAD + 3.8), 1.18, 0, 0, "hop")
		_add("snowHare1", CHUNK * 0.52 + 1.7, side * (ROAD + 5.1), 0.92, 0, 0, "hop")
