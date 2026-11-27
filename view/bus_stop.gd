extends Node3D
## Origine au centre du bus garé, avant du bus vers -Z.
const Road = preload("res://arcade/road.gd")
const Terrain = preload("res://view/biomes/terrain.gd")
const FURNITURE := preload("res://view/arcade_meshes.res")
const PEOPLE := preload("res://view/biomes/models.res")
const CURB_HEIGHT := 0.16

var passengers: Array[MeshInstance3D] = []
var _lap: int
var _side: int
var _waiting: Array[Vector3] = []
var _lamp := OmniLight3D.new()
static var _cube := BoxMesh.new()
static var _materials := {}
static var _flat_paint: ShaderMaterial
static var _bus_letters: TextMesh

func build(run, lap: int, section_start: int) -> void:
	_lap = lap
	_side = run.stop_side(lap)
	var z := Road.stop_z(lap)
	position = Vector3(Road.road_x(z) + _side * Road.STOP_LANE * Road.LANE_WIDTH, 0, section_start - z)
	rotation.y = -atan(Road.road_slope(z))
	if not _flat_paint:
		_flat_paint = preload("res://view/biomes/course_paint.tres").duplicate()
		_flat_paint.set_shader_parameter("curvature", 0.0)
		_bus_letters = TextMesh.new()
		_bus_letters.text = "BUS"
		_bus_letters.font = preload("res://assets/archivo-black.woff2")
		_bus_letters.font_size = 48
		_bus_letters.pixel_size = 0.012
		_bus_letters.depth = 0.0
	_make_shelter()
	for i in run.stop_passengers(lap):
		var rider := MeshInstance3D.new()
		var key := "walker%d" % posmod(lap + i, 3)
		rider.mesh = PEOPLE.get_item_mesh(PEOPLE.find_item_by_name(key))
		rider.material_override = _flat_paint
		rider.position = Vector3(_side * (2.7 + 0.14 * (i % 2)), CURB_HEIGHT, -1.55 + 1.12 * i)
		rider.rotation.y = _side * PI * 0.5
		add_child(rider)
		passengers.append(rider)
		_waiting.append(rider.position)

func _make_shelter() -> void:
	# Le quai en saillie porte aussi l'abri au-dessus de l'eau sur le pont.
	_box(Vector3(3.6, 0.40, 9.4), 3.4, CURB_HEIGHT - 0.20, 0, "#c7bca7")
	_box(Vector3(0.15, 0.025, 8.8), 1.82, CURB_HEIGHT, 0, "#f6c365")
	for z in [-3.85, -0.15]:
		_box(Vector3(0.14, 2.64, 0.14), 4.80, 1.42, z, "#28595a")
	_box(Vector3(2.42, 0.19, 4.5), 3.90, 2.83, -2.0, "#286b70")
	_box(Vector3(0.10, 0.08, 4.22), 2.74, 2.75, -2.0, "#ffda8b", true)
	_lamp.position = Vector3(_side * 2.85, 2.52, -0.50)
	_lamp.light_color = Color("#ffdc9c")
	_lamp.light_specular = 0.0
	_lamp.omni_range = 6.0
	add_child(_lamp)

	var pole := MeshInstance3D.new()
	pole.mesh = FURNITURE.get_item_mesh(FURNITURE.find_item_by_name("stop"))
	pole.material_override = _flat_paint
	pole.position = Vector3(_side * 3.86, CURB_HEIGHT, 0.89)
	add_child(pole)
	_box(Vector3(1.54, 0.64, 0.16), 3.86, 3.15, 0.89, "#23576a")
	var label := MeshInstance3D.new()
	label.mesh = _bus_letters
	label.material_override = _material("#ffeccc", true)
	label.position = Vector3(_side * 3.86, 3.15, 0.98)
	add_child(label)

func _box(size_: Vector3, x: float, y: float, z: float, hex: String, lit := false) -> void:
	var part := MeshInstance3D.new()
	part.mesh = _cube
	part.position = Vector3(_side * x, y, z)
	part.scale = size_
	part.material_override = _material(hex, lit)
	add_child(part)

static func _material(hex: String, lit: bool) -> StandardMaterial3D:
	if not _materials.has(hex):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color(hex)
		paint.roughness = 1.0
		paint.emission_enabled = lit
		if lit:
			paint.emission = paint.albedo_color
			paint.emission_energy_multiplier = 0.65
		_materials[hex] = paint
	return _materials[hex]

func animate(run, stage) -> void:
	position.y = Terrain.ground_bend(global_position, stage.camera)
	_lamp.visible = stage.night > 0.01
	_lamp.light_energy = 1.6 * stage.night
	var progress := 0.0
	if run.served_stop_lap == _lap:
		progress = 1.0
	# Une fin de partie demandée à quai fige aussi la file des voyageurs.
	elif run.lap == _lap:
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
