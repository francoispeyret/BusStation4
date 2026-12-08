extends Node3D
## Origine au centre du bus garé, avant du bus vers -Z.
const Road = preload("res://arcade/road.gd")
const Terrain = preload("res://view/biomes/terrain.gd")
const PaintedMesh = preload("res://view/painted_mesh.gd")
const FURNITURE := preload("res://view/arcade_meshes.res")
const PEOPLE := preload("res://view/biomes/models.res")
const PAINT := preload("res://view/biomes/course_paint.tres")
const CURB_HEIGHT := 0.16
const PLATFORM_HALF_LENGTH := 4.70
const LAMP_HEIGHT := 2.52

var passengers: Array[MeshInstance3D] = []
var _lap: int
var _side: int
var _waiting: Array[Vector3] = []
var _lamp := OmniLight3D.new()
static var _cube := BoxMesh.new()
static var _boxes: Dictionary[String, Mesh] = {}
static var _models: Dictionary[String, Mesh] = {}
static var _lit_paint: ShaderMaterial
static var _bus_letters: ArrayMesh

func build(run, lap: int, section_start: int) -> void:
	_lap = lap
	_side = run.stop_side(lap)
	var z := Road.stop_z(lap)
	position = Vector3(Road.road_x(z) + _side * run.stop_lane * Road.LANE_WIDTH, 0, section_start - z)
	rotation.y = -atan(Road.road_slope(z))
	if not _bus_letters:
		_lit_paint = PAINT.duplicate()
		_lit_paint.set_shader_parameter("luminous", true)
		_lit_paint.set_shader_parameter("always_lit", true)
		var label := TextMesh.new()
		label.text = "BUS"
		label.font = preload("res://assets/archivo-black.woff2")
		label.font_size = 48
		label.pixel_size = 0.012
		label.depth = 0.0
		_bus_letters = _colored_mesh(label.get_mesh_arrays(), "#ffeccc")
	var platform := _platform_part(z, Vector3(3.6, 0.40, 2 * PLATFORM_HALF_LENGTH), 3.4, CURB_HEIGHT - 0.20, "#c7bca7")
	platform.name = "Platform"
	_platform_part(z, Vector3(0.15, 0.025, 8.8), 1.82, CURB_HEIGHT, "#f6c365").name = "CurbStripe"
	if run.biome_for_lap(lap) == "bridge":
		var foot := Terrain.water_level("bridge", z, run) - 0.82
		for along: float in [-3.23, 3.23]:
			_box(Vector3(0.83, -0.21 - foot, 0.92), 4.64, (foot - 0.21) * 0.5, along, "#819396")
	_make_shelter()
	for i in run.stop_passengers(lap):
		var key := "walker%d" % posmod(lap + i, 3)
		var waiting := Vector3(_side * (2.7 + 0.14 * (i % 2)), CURB_HEIGHT, -1.55 + 1.12 * i)
		var rider := _part(_painted_model(PEOPLE, key), waiting)
		rider.rotation.y = _side * PI * 0.5
		passengers.append(rider)
		_waiting.append(waiting)

func _platform_part(stop_z: float, size_: Vector3, offset: float, y: float, hex: String) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size_
	box.subdivide_depth = 7
	var arrays := box.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var center_x := Road.road_x(stop_z)
	# Chaque rangée du quai conserve le même écart au bord de la chaussée.
	for i in vertices.size():
		var z := stop_z - vertices[i].z
		vertices[i].x += Road.road_x(z) - center_x + _side * offset
		vertices[i].y += y
		normals[i].z += Road.road_slope(z) * normals[i].x
		normals[i] = normals[i].normalized()
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var part := _part(PaintedMesh.course(_colored_mesh(arrays, hex), true), Vector3.ZERO)
	# Annule la rotation héritée du bus pour raccorder le quai aux rangées de la route.
	part.basis = basis.inverse()
	return part

func _make_shelter() -> void:
	for z in [-3.85, -0.15]:
		_box(Vector3(0.14, 2.64, 0.14), 4.80, 1.42, z, "#28595a")
	_box(Vector3(2.42, 0.19, 4.5), 3.90, 2.83, -2.0, "#286b70")
	_box(Vector3(0.10, 0.08, 4.22), 2.74, 2.75, -2.0, "#ffda8b", true)
	_lamp.position = Vector3(_side * 2.85, LAMP_HEIGHT, -0.50)
	_lamp.light_color = Color("#ffdc9c")
	_lamp.light_specular = 0.0
	_lamp.omni_range = 8.5
	_lamp.omni_attenuation = 0.85
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 40.0
	_lamp.distance_fade_length = 20.0
	add_child(_lamp)

	_part(_painted_model(FURNITURE, "stop"), Vector3(_side * 3.86, CURB_HEIGHT, 0.89))
	_box(Vector3(1.54, 0.64, 0.16), 3.86, 3.15, 0.89, "#23576a")
	_part(_bus_letters, Vector3(_side * 3.86, 3.15, 0.98), _lit_paint)

func _box(size_: Vector3, x: float, y: float, z: float, hex: String, lit := false) -> void:
	var key := hex + str(lit)
	if not _boxes.has(key):
		var mesh := _colored_mesh(_cube.get_mesh_arrays(), hex)
		_boxes[key] = mesh if lit else PaintedMesh.course(mesh, true)
	var part := _part(_boxes[key], Vector3(_side * x, y, z), _lit_paint if lit else PAINT)
	part.scale = size_

func _part(mesh_: Mesh, point: Vector3, paint: Material = PAINT) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh_
	part.position = point
	part.material_override = paint
	part.extra_cull_margin = 48.0
	add_child(part)
	return part

static func _painted_model(library: MeshLibrary, key: String) -> Mesh:
	if not _models.has(key):
		_models[key] = PaintedMesh.course(library.get_item_mesh(library.find_item_by_name(key)), true)
	return _models[key]

static func _colored_mesh(arrays: Array, hex: String) -> ArrayMesh:
	arrays[Mesh.ARRAY_TEX_UV] = null
	arrays[Mesh.ARRAY_TANGENT] = null
	var colors := PackedColorArray()
	colors.resize(arrays[Mesh.ARRAY_VERTEX].size())
	colors.fill(Color(hex))
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func animate(run, stage) -> void:
	# Le shader courbe les maillages. La source lumineuse suit la même projection.
	_lamp.position.y = LAMP_HEIGHT + Terrain.ground_bend(_lamp.global_position, stage.camera)
	_lamp.visible = stage.night > 0.01
	_lamp.light_energy = 3.2 * stage.night
	var progress := 0.0
	if run.served_stop_lap == _lap:
		progress = 1.0
	# Une fin de partie demandée à quai fige aussi la file des voyageurs.
	elif run.road_lap() == _lap:
		progress = run.boarding_progress
	var door := Vector3(_side * (float(stage.model.width) * 0.5 - 0.30), 0.52, -0.28 * float(stage.model.length))
	for i in passengers.size():
		var rider := passengers[i]
		var walk := clampf(progress * passengers.size() - i, 0, 1)
		rider.visible = walk < 1.0
		if not rider.visible:
			continue
		var stride := smoothstep(0, 1, walk)
		var start := _waiting[i]
		rider.position = start.lerp(door, stride)
		rider.position.y = lerpf(CURB_HEIGHT, door.y, smoothstep(0.62, 1.0, stride)) + 0.05 * absf(sin(3 * PI * stride))
		var facing := atan2(start.x - door.x, start.z - door.z)
		rider.rotation.y = lerp_angle(_side * PI * 0.5, facing, smoothstep(0.0, 0.20, walk))
