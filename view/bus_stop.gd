extends Node3D
## Origine au centre du bus garé, avant du bus vers -Z.
const Road = preload("res://arcade/road.gd")
const Terrain = preload("res://view/biomes/terrain.gd")
const PaintedMesh = preload("res://view/painted_mesh.gd")
const STATIONS := preload("res://view/stations.res")
const Passengers := preload("res://arcade/passengers.gd")
const Passenger := preload("res://view/passenger.gd")
const CURB_HEIGHT := 0.16
const PLATFORM_HALF_LENGTH := 4.70
const PLATFORM_WIDTH := 3.60
const PLATFORM_OFFSET := 3.40
const LAMP_HEIGHT := 2.15
# Partie découverte du quai, derrière le panneau et la file d’attente.
const EXIT_SPOTS := [Vector2(2.35, 2.52), Vector2(3.31, 3.18), Vector2(4.06, 2.21)]
const QUEUE_GAP := 1.10
const QUEUE_FRONT := -0.52

var passengers: Array[Passenger] = []
var alighting: Array[Passenger] = []
var _lap: int
var _side: int
var _door: Node3D
var _threshold: Vector3
var _lamp: OmniLight3D
static var _cube := BoxMesh.new()
static var _boxes: Dictionary[String, Mesh] = {}
static var _glass: ShaderMaterial
static var _fixtures: ShaderMaterial
static var _paint := PaintedMesh.COURSE_PAINT
static var _lit_paint: ShaderMaterial
static var _bus_letters: ArrayMesh

func build(run, lap: int, section_start: int) -> void:
	_lap = lap
	_side = run.stop_side(lap)
	var z := Road.stop_z(lap)
	position = Vector3(Road.road_x(z) + _side * run.stop_lane * Road.LANE_WIDTH, 0, section_start - z)
	rotation.y = -atan(Road.road_slope(z))
	if not _bus_letters:
		_lit_paint = _paint.duplicate()
		_lit_paint.set_shader_parameter("luminous", true)
		_fixtures = _lit_paint.duplicate()
		_lit_paint.set_shader_parameter("always_lit", true)
		_glass = ShaderMaterial.new()
		_glass.shader = preload("res://view/cabin_glass.gdshader")
		_glass.set_shader_parameter("on_course", true)
		_glass.set_shader_parameter("reflection", Color("#a5def8"))
		_glass.set_shader_parameter("opacity", 0.54)
		var label := TextMesh.new()
		label.text = "BUS"
		label.font = preload("res://assets/archivo-black.woff2")
		label.font_size = 48
		label.pixel_size = 0.008
		label.depth = 0.0
		_bus_letters = _colored_mesh(label.get_mesh_arrays(), "#ffeccc")
	var platform := _platform_part(z, Vector3(PLATFORM_WIDTH, 0.40, 2 * PLATFORM_HALF_LENGTH),
		PLATFORM_OFFSET, CURB_HEIGHT - 0.20, "#c7bca7")
	platform.name = "Platform"
	_platform_part(z, Vector3(0.15, 0.025, 8.8), 1.82, CURB_HEIGHT, "#f6c365").name = "CurbStripe"
	var biome: String = run.biome_for_lap(lap)
	if biome == "bridge":
		var foot := Terrain.water_level("bridge", z, run) - 0.82
		for along: float in [-3.23, 3.23]:
			_box(Vector3(0.83, -0.21 - foot, 0.92), 4.64, (foot - 0.21) * 0.5, along, "#819396")
	_make_shelter(biome)
	var group: Array[int] = run.passengers.waiting(run.course_seed, lap, run.stop_passengers(lap))
	for i in group.size():
		var waiting := Vector3(_side * 2.70, CURB_HEIGHT, QUEUE_FRONT - QUEUE_GAP * i)
		var rider := Passenger.new(group[i])
		add_child(rider)
		rider.position = waiting
		rider.rotation.y = _side * PI * 0.5
		passengers.append(rider)

## Intervalle du quai sur l’axe du parcours, pour interrompre les garde-corps du pont.
static func platform_span(stop_z: float, side: float) -> Vector2:
	var angle := atan(Road.road_slope(stop_z))
	var center := stop_z - side * PLATFORM_OFFSET * sin(angle)
	var radius := PLATFORM_HALF_LENGTH * cos(angle) + 0.5 * PLATFORM_WIDTH * absf(sin(angle))
	return Vector2(center - radius, center + radius)

func _platform_part(stop_z: float, size_: Vector3, offset: float, y: float, hex: String) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size_
	box.subdivide_depth = 7
	var arrays := box.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var center_x := Road.road_x(stop_z)
	# Les extrémités suivent la tangente de l’abri. Côté voie, quai et bande
	# jaune suivent la courbe. Côté fond, garder au moins l’appui sous les pieds.
	for i in vertices.size():
		var local := vertices[i] + Vector3(_side * offset, y, 0.0)
		var point := basis * local
		var z := stop_z - point.z
		var edge := Road.road_x(z) - center_x + local.x
		var outer := is_equal_approx(_side * local.x, PLATFORM_OFFSET + 0.5 * PLATFORM_WIDTH)
		var tangent := outer and _side * point.x > _side * edge
		if not tangent:
			point.x = edge
		if tangent or normals[i].x == 0.0:
			normals[i] = basis * normals[i]
		else:
			normals[i].z = Road.road_slope(z) * normals[i].x
			normals[i] = normals[i].normalized()
		vertices[i] = point
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var part := _part(PaintedMesh.course(_colored_mesh(arrays, hex), true), Vector3.ZERO)
	# Les sommets sont déjà exprimés dans le repère du tronçon.
	part.basis = basis.inverse()
	return part

func _make_shelter(biome: String) -> void:
	# La face ouverte regarde la voie. Le demi-quai vers +Z reste libre pour la sortie.
	var model := STATIONS.get_item_mesh(STATIONS.find_item_by_name(biome))
	var shelter := _part(model, Vector3(_side * 3.90, CURB_HEIGHT, -2.0))
	shelter.name = "Shelter"
	shelter.rotation.y = -_side * PI * 0.5
	_part(model.get_meta("Light"), Vector3.ZERO, _fixtures, shelter).name = "Fixtures"
	if model.has_meta("Glass"):
		var pane := _part(model.get_meta("Glass"), Vector3.ZERO, _glass, shelter)
		pane.name = "Glass"
		pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_lamp = OmniLight3D.new()
	_lamp.position = Vector3(-0.15, LAMP_HEIGHT, 0.42)
	_lamp.light_color = Color("#ffdc9c")
	_lamp.light_specular = 0.0
	_lamp.omni_range = 8.5
	_lamp.omni_attenuation = 0.85
	_lamp.distance_fade_enabled = true
	_lamp.distance_fade_begin = 40.0
	_lamp.distance_fade_length = 20.0
	shelter.add_child(_lamp)

	var mast := _part(STATIONS.get_item_mesh(STATIONS.find_item_by_name("sign")),
		Vector3(_side * 3.86, CURB_HEIGHT, 0.89))
	mast.name = "BusSign"
	_part(_bus_letters, Vector3(0, 2.59, 0.085), _lit_paint, mast)
	_part(_bus_letters, Vector3(0, 2.59, -0.085), _lit_paint, mast).rotation.y = PI

func _box(size_: Vector3, x: float, y: float, z: float, hex: String, parent: Node3D = self) -> void:
	if not _boxes.has(hex):
		var mesh := _colored_mesh(_cube.get_mesh_arrays(), hex)
		_boxes[hex] = PaintedMesh.course(mesh, true)
	var part := _part(_boxes[hex], Vector3(_side * x, y, z), _paint, parent)
	part.scale = size_

func _part(mesh_: Mesh, point: Vector3, paint: Material = _paint, parent: Node3D = self) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh_
	part.position = point
	part.material_override = paint
	part.extra_cull_margin = 48.0
	parent.add_child(part)
	return part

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
	var service: Passengers = run.passengers
	if service.marker != _lap:
		for rider in passengers:
			rider.pose(run.time, _side, 0.0, stage.reduced_motion)
		return
	if not _door:
		_make_door(stage.model)
	_door.visible = service.door_open > 0.0
	if _door.visible:
		_door.scale.z = 1.0 if stage.reduced_motion else maxf(0.01, service.door_open)
	_animate_exits(service, run.time, stage.reduced_motion)
	_animate_queue(service.boarded, run.time, stage.reduced_motion)

func _make_door(model: Dictionary) -> void:
	_door = Node3D.new()
	# La porte de service s’ouvre entre l’essieu avant et le suivant, y compris
	# sur les modèles à trois essieux et sur la caisse avant du bus articulé.
	var front := 0.0
	var behind := -INF
	for wheel: Dictionary in model.wheels:
		if wheel.front:
			front = wheel.z
		else:
			behind = maxf(behind, wheel.z)
	_threshold = Vector3(_side * (model.width * 0.5 - 0.30), 0.40, -0.5 * (front + behind))
	var joints: Dictionary = model.get("joints", {})
	if _side > 0 and joints.has("door_front"):
		_threshold.z = -0.5 * (joints.door_front.pivot[2] + joints.door_back.pivot[2])
	_door.position = Vector3(_side * (model.width * 0.5 + 0.045), 0.0, _threshold.z)
	add_child(_door)
	_box(Vector3(0.08, 2.16, 1.04), 0.0, 1.37, 0.0, "#162337", _door)
	_box(Vector3(0.05, 0.10, 0.96), 0.05, 2.36, 0.0, "#507488", _door)
	for z in [-0.46, 0.46]:
		_box(Vector3(0.04, 1.97, 0.055), 0.07, 1.34, z, "#7ca0a6", _door)
		_box(Vector3(0.035, 0.92, 0.045), 0.10, 1.12, z, "#ffbd41", _door)
	_box(Vector3(0.25, 0.11, 0.97), 0.09, 0.34, 0.0, "#364458", _door)
	_box(Vector3(0.04, 0.055, 0.94), 0.21, 0.38, 0.0, "#ffd269", _door)

func _animate_queue(boarded: float, time: float, reduced: bool) -> void:
	var start := Vector3(_side * 2.70, CURB_HEIGHT, QUEUE_FRONT)
	var path := Vector2(_threshold.x - start.x, _threshold.z - start.z)
	for i in passengers.size():
		var rider := passengers[i]
		var walk := clampf(boarded - i, 0.0, 1.0)
		rider.visible = walk < 1.0
		if not rider.visible:
			continue
		var forward := minf(i, boarded) * QUEUE_GAP
		rider.position = start.lerp(_threshold, walk)
		rider.position.z -= QUEUE_GAP * i - forward
		rider.position.y = lerpf(CURB_HEIGHT, _threshold.y, smoothstep(0.43, 0.77, walk))
		var turn := smoothstep(0.0, 0.30, forward)
		var facing := lerp_angle(_side * PI * 0.5, PI, turn)
		rider.rotation.y = lerp_angle(facing, atan2(-path.x, -path.y), smoothstep(0.0, 0.26, walk))
		rider.pose(time, _side, forward + walk * path.length(), reduced)

func _animate_exits(service: Passengers, time: float, reduced: bool) -> void:
	if service.leaving.is_empty():
		return
	if alighting.is_empty():
		for profile in service.leaving:
			var rider := Passenger.new(profile)
			add_child(rider)
			alighting.append(rider)
	# Après la marche, bifurquer vers l’arrière du quai pour dégager la porte.
	var curb := Vector3(_side * 1.72, CURB_HEIGHT, _threshold.z)
	var turn := Vector3(_side * 1.91, CURB_HEIGHT, 1.07)
	for i in alighting.size():
		var rider := alighting[i]
		var elapsed := service.alighted + service.boarded - i
		rider.visible = elapsed > 0.0
		if not rider.visible:
			continue
		var place := alighting.size() - 1 - i
		var spot: Vector2 = EXIT_SPOTS[place]
		var target := Vector3(_side * spot.x, CURB_HEIGHT, spot.y)
		var step := minf(1.0, elapsed / 0.42)
		var clear := clampf((elapsed - 0.42) / 0.58, 0.0, 1.0)
		var walk := clampf((elapsed - 1.0) / (0.95 + 0.25 * place), 0.0, 1.0)
		var settle := smoothstep(0.78, 1.0, walk)
		rider.position = _threshold.lerp(curb, step).lerp(turn, clear).lerp(target, walk)
		var distance := absf(curb.x - _threshold.x) * step + curb.distance_to(turn) * clear + turn.distance_to(target) * walk
		var facing := lerp_angle(-_side * PI * 0.5, atan2(curb.x - turn.x, curb.z - turn.z),
			smoothstep(0.29, 0.55, elapsed))
		facing = lerp_angle(facing, atan2(turn.x - target.x, turn.z - target.z), smoothstep(0.88, 1.12, elapsed))
		rider.rotation.y = lerp_angle(facing, PI + _side * 0.24, settle)
		rider.pose(time, -_side, distance, reduced, settle)
