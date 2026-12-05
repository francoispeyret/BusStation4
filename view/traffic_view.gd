extends Node3D

const Car := preload("res://view/traffic_car.gd")
const CoachShield := preload("res://view/coach_shield.gd")
const Road := preload("res://arcade/road.gd")
const Traffic := preload("res://arcade/traffic.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const Snowplow := preload("res://view/snowplow.gd")
const FLEET := preload("res://view/arcade_meshes.res")
const PaintedMesh := preload("res://view/painted_mesh.gd")

static var _cars: Array[Mesh] = []

var _vehicles := {}
var _paints: Array[StandardMaterial3D] = []
var _trim := StandardMaterial3D.new()
var _headlights := StandardMaterial3D.new()
var _taillights := StandardMaterial3D.new()
var _indicator_off := StandardMaterial3D.new()
var _indicator_on := StandardMaterial3D.new()

func _init() -> void:
	name = "Traffic"
	if _cars.is_empty():
		for variant in Car.PROFILES.size():
			_cars.append(PaintedMesh.standard(Car.new().build(variant), [Car.BODY, Car.TRIM]))
	for color in Car.PALETTE:
		var paint := StandardMaterial3D.new()
		paint.albedo_color = color
		paint.roughness = 0.55
		PaintedMesh.apply_detail(paint)
		_paints.append(paint)
	PaintedMesh.apply_detail(_trim)
	for lens in [_headlights, _taillights]:
		lens.albedo_color = Color("#fff2c3") if lens == _headlights else Color("#ed5245")
		lens.emission = lens.albedo_color
		lens.emission_enabled = true
		lens.emission_energy_multiplier = 0.0
		lens.cull_mode = BaseMaterial3D.CULL_DISABLED
	_indicator_off.albedo_color = Color("#693919")
	_indicator_on.albedo_color = Color("#ff6010")
	_indicator_on.emission_enabled = true
	_indicator_on.emission = _indicator_on.albedo_color
	_indicator_on.emission_energy_multiplier = 1.6

func add_start_vehicle_previews(parent: Node3D) -> void:
	var car := _make_car(0, 0)
	var bus := _make_bus(0)
	_update_indicators(car, -1)
	car.position = Vector3(-6, 0, 4)
	bus.position = Vector3(6, 0, 4)
	for vehicle in [car, bus]:
		vehicle.get_node("Headlights").hide()
		parent.add_child(vehicle)

func clear() -> void:
	for node: MeshInstance3D in _vehicles.values():
		remove_child(node)
		node.queue_free()
	_vehicles.clear()

func render_run(run, camera: Camera3D, night: float, reduced_motion := false) -> void:
	_headlights.emission_energy_multiplier = 1.7 * night
	_taillights.emission_energy_multiplier = 1.1 * night
	var seen := {}
	var traffic: Array = run.traffic
	var displaced := Snowplow.displaced(run, "traffic", reduced_motion)
	if not displaced.is_empty():
		traffic = traffic + displaced
	for vehicle: Dictionary in traffic:
		if run.lanes.size() > 3 and vehicle.z > 245.0:
			continue
		var id: int = vehicle.id
		var node: MeshInstance3D = _vehicles.get(id)
		if not node:
			node = _make_bus(vehicle.variant) if vehicle.type == "bus" else _make_car(vehicle.variant, vehicle.color_index)
			add_child(node)
			_vehicles[id] = node
		var shield := node.get_node_or_null("TrafficShield") as Node3D
		var shield_active: bool = vehicle.get("shield_active", false)
		if shield_active and shield == null:
			shield = _mount_shield(node, vehicle.type == "bus")
		if shield != null:
			shield.visible = shield_active
		var z: float = run.road_z + vehicle.z
		var offset: float = vehicle.lane * Road.LANE_WIDTH
		var ground := Biomes.height_at(offset, z, run) if absf(offset) > run.drivable_half_width else 0.0
		node.position = Vector3(run.road_center_at(z) + offset, ground + vehicle.get("height", 0.0), -vehicle.z)
		node.position.y += Biomes.ground_bend(node.position, camera)
		var forward := Vector3(run.road_slope_at(z), 0, -1)
		forward = forward.rotated(Vector3.UP, -float(vehicle.get("yaw", 0.0))) * float(vehicle.direction)
		# La pente dans le sens de marche donne la tangente 3D de la voie.
		var gradient := Biomes.ground_bend_gradient(node.position, camera)
		forward.y = gradient.dot(forward)
		var road_frame := Basis.looking_at(forward, Vector3.UP - gradient)
		var tilt := Vector3(vehicle.get("pitch", 0.0), 0.0, vehicle.get("roll", 0.0))
		node.quaternion = road_frame.get_rotation_quaternion() * Quaternion.from_euler(tilt)
		if vehicle.type == "car":
			_update_indicators(node, vehicle.indicator)
		var light: SpotLight3D = node.get_node("Headlights")
		# Un seul faisceau par paire de phares, limité au voisinage de la caméra.
		light.light_energy = 2.4 * night
		light.visible = night > 0.01 and camera.global_position.distance_squared_to(node.position) < 65.0 * 65.0
		seen[id] = true
	for id: int in _vehicles.keys():
		if not seen.has(id):
			_vehicles[id].queue_free()
			_vehicles.erase(id)

func _mount_shield(vehicle: MeshInstance3D, bus: bool) -> Node3D:
	var shield := Node3D.new()
	shield.name = "TrafficShield"
	# Le maillage du véhicule est remis à l'échelle indépendamment des deux panneaux.
	shield.scale = Vector3.ONE / vehicle.scale
	var width := 2.0 * (Traffic.BUS_HALF_WIDTH if bus else Traffic.CAR_HALF_WIDTH)
	var height := vehicle.get_aabb().size.y * vehicle.scale.y
	var half_length := Traffic.BUS_HALF_LENGTH if bus else Traffic.CAR_HALF_LENGTH
	var front := CoachShield.make_panel()
	front.material_override.albedo_color = Color("#84adff")
	front.scale = Vector3(width, height * 0.88, 0.7)
	front.position = Vector3(0, 0.10, -half_length - 0.18)
	var rear := front.duplicate() as MeshInstance3D
	rear.position.z = -front.position.z
	rear.rotation.y = PI
	shield.add_child(front)
	shield.add_child(rear)
	vehicle.add_child(shield)
	return shield

func _make_car(variant_index: int, color_index: int) -> MeshInstance3D:
	var variant := posmod(variant_index, _cars.size())
	var car := MeshInstance3D.new()
	car.mesh = _cars[variant]
	car.set_surface_override_material(Car.BODY, _paints[posmod(color_index, _paints.size())])
	car.set_surface_override_material(Car.TRIM, _trim)
	car.set_surface_override_material(Car.HEADLIGHTS, _headlights)
	car.set_surface_override_material(Car.TAILLIGHTS, _taillights)
	var profile: Array = Car.PROFILES[variant]
	car.scale.z = 1.95 / float(profile[0])
	_add_headlights(car, float(profile[1]) - 0.20, float(profile[0]))
	return car

func _update_indicators(car: MeshInstance3D, side: int) -> void:
	var left := _indicator_on if side < 0 else _indicator_off
	var right := _indicator_on if side > 0 else _indicator_off
	if car.get_surface_override_material(Car.LEFT_INDICATOR) != left:
		car.set_surface_override_material(Car.LEFT_INDICATOR, left)
	if car.get_surface_override_material(Car.RIGHT_INDICATOR) != right:
		car.set_surface_override_material(Car.RIGHT_INDICATOR, right)

func _make_bus(variant: int) -> MeshInstance3D:
	var fleet: Array = FLEET.get_meta("fleet")
	var model: Dictionary = fleet[posmod(variant, fleet.size())]
	var bus := MeshInstance3D.new()
	_set_bus_mesh(bus, model.id)
	if model.has("trailer"):
		var trailer := MeshInstance3D.new()
		_set_bus_mesh(trailer, model.trailer)
		bus.add_child(trailer)
	for axle: Dictionary in model.wheels:
		var wheel := MeshInstance3D.new()
		wheel.mesh = PaintedMesh.standard(FLEET.get_item_mesh(FLEET.find_item_by_name(axle.key)))
		wheel.position = Vector3(axle.x, axle.y, -axle.z)
		bus.add_child(wheel)
	bus.scale = Vector3(2.32 / model.width, 3.05 / model.height, 6.40 / model.length)
	_add_headlights(bus, model.headlamp[1], model.headlamp[2])
	return bus

func _set_bus_mesh(part: MeshInstance3D, key: String) -> void:
	part.mesh = PaintedMesh.standard(FLEET.get_item_mesh(FLEET.find_item_by_name(key)))
	for i in part.mesh.get_surface_count():
		var lens: int = part.mesh.surface_get_material(i).get_meta("lens", 0)
		if lens == 1 or lens == 2:
			part.set_surface_override_material(i, _headlights if lens == 1 else _taillights)

func _add_headlights(vehicle: MeshInstance3D, height: float, front: float) -> void:
	var light := SpotLight3D.new()
	light.name = "Headlights"
	light.light_color = Color("#ffe6b5")
	light.spot_range = 28.0
	light.spot_angle = 25.0
	light.spot_attenuation = 0.65
	light.rotation.x = deg_to_rad(-6.0)
	light.position = Vector3(0, height, -front - 0.08)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 45.0
	light.distance_fade_length = 20.0
	vehicle.add_child(light)
