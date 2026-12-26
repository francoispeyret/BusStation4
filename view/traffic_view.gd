extends Node3D

const Daylight := preload("res://view/daylight.gd")
const Car := preload("res://view/traffic_car.gd")
const Traffic := preload("res://arcade/traffic.gd")
const RoadHazards := preload("res://arcade/road_hazards.gd")
const TrafficModels := preload("res://view/traffic_models.gd")
const TuningCar := preload("res://view/jackie_car.gd")
const BreakdownSmoke := preload("res://view/breakdown_smoke.gd")
const VehicleLights := preload("res://view/vehicle_lights.gd")
const Road := preload("res://arcade/road.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const TerrainGrid := preload("res://view/biomes/terrain_grid.gd")
const Snowplow := preload("res://view/snowplow.gd")
const EpicFauna := preload("res://view/epic_fauna.gd")
const FLEET := preload("res://view/arcade_meshes.res")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const NEAR_DISTANCE := 65.0

var _vehicles := {}
var _bus_windows: Dictionary[int, StandardMaterial3D] = {}
var _paints: Array[StandardMaterial3D] = []
var _headlights := StandardMaterial3D.new()
var _taillights := StandardMaterial3D.new()
var _front_lenses: StandardMaterial3D
var _rear_lenses: StandardMaterial3D
var _indicator_off := StandardMaterial3D.new()
var _indicator_on := StandardMaterial3D.new()

func _init() -> void:
	name = "Traffic"
	for color in Car.PALETTE:
		var paint := StandardMaterial3D.new()
		paint.albedo_color = color
		paint.roughness = 0.55
		PaintedMesh.apply_detail(paint)
		_paints.append(paint)
	for lens in [_headlights, _taillights]:
		lens.albedo_color = Color("#fff2c3") if lens == _headlights else Color("#ed5245")
		lens.emission = lens.albedo_color
		lens.emission_enabled = true
		lens.emission_energy_multiplier = 0.0
		lens.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Les optiques des GLB portent leurs teintes et leurs biseaux par sommet.
	_front_lenses = _headlights.duplicate()
	_rear_lenses = _taillights.duplicate()
	for lens in [_front_lenses, _rear_lenses]:
		lens.albedo_color = Color.WHITE
		lens.vertex_color_use_as_albedo = true
		lens.vertex_color_is_srgb = true
	_indicator_off.vertex_color_use_as_albedo = true
	_indicator_off.vertex_color_is_srgb = true
	_indicator_on.albedo_color = Color("#ff6010")
	_indicator_on.emission_enabled = true
	_indicator_on.emission = _indicator_on.albedo_color
	_indicator_on.emission_energy_multiplier = 1.6

func add_start_vehicle_previews(parent: Node3D, tree: SceneTree = null) -> void:
	var budget := preload("res://view/loading_budget.gd").new(tree)
	for kind in ["car"] + Traffic.EXTRA_TRAFFIC:
		if kind == "jackie_car":
			for variant in TuningCar.MODELS.get_item_list():
				parent.add_child(TuningCar.new(variant))
			continue
		for variant in (TrafficModels.CAR_COUNT if kind == "car" else 1):
			for nearby in [true, false]:
				var vehicle := _make_traffic_model(kind, variant, 0, true)
				vehicle.set_nearby(nearby)
				if kind == "car":
					_update_indicators(vehicle, -1)
				parent.add_child(vehicle)
	parent.add_child(make_breakdown({"type": "broken_car"}))
	parent.add_child(make_breakdown({"type": "broken_bus"}))
	for variant in 3:
		await budget.checkpoint()
		var bus := _make_bus(variant)
		bus.position = Vector3(3.0 * variant, 0, 4)
		bus.get_node("Headlights").hide()
		parent.add_child(bus)

func clear() -> void:
	for node: Node3D in _vehicles.values():
		remove_child(node)
		node.queue_free()
	_vehicles.clear()

func render_run(run, camera: Camera3D, night: float, reduced_motion := false, daylight: Daylight = null) -> void:
	_headlights.emission_energy_multiplier = 1.65 * night
	_taillights.emission_energy_multiplier = 0.88 * night
	_front_lenses.emission_energy_multiplier = _headlights.emission_energy_multiplier
	_rear_lenses.emission_energy_multiplier = _taillights.emission_energy_multiplier
	var seen := {}
	var traffic: Array = run.traffic
	var displaced := Snowplow.displaced(run, "traffic", reduced_motion)
	displaced.append_array(EpicFauna.displaced(run, "traffic", reduced_motion))
	if not displaced.is_empty():
		traffic = traffic + displaced
	for vehicle: Dictionary in traffic:
		if run.lanes.size() > 3 and vehicle.z > 245.0:
			continue
		var id: int = vehicle.id
		var node: Node3D = _vehicles.get(id)
		if not node:
			node = _make_vehicle(vehicle)
			add_child(node)
			_vehicles[id] = node
		var z: float = run.road_z + vehicle.z
		var offset: float = vehicle.lane * Road.LANE_WIDTH
		var ground := TerrainGrid.road_height(offset, z, run)
		node.position = Vector3(Road.road_x(z) + offset, ground + vehicle.get("height", 0.0), -vehicle.z)
		node.position.y += Biomes.ground_bend(node.position, camera)
		var forward := Vector3(Road.road_slope(z), 0, -1)
		forward = forward.rotated(Vector3.UP, -float(vehicle.get("yaw", 0.0))) * float(vehicle.direction)
		# La pente dans le sens de marche donne la tangente 3D de la voie.
		var gradient := Biomes.ground_bend_gradient(node.position, camera)
		forward.y = gradient.dot(forward)
		var road_frame := Basis.looking_at(forward, Vector3.UP - gradient)
		var tilt := Vector3(vehicle.get("pitch", 0.0), 0.0, vehicle.get("roll", 0.0))
		node.quaternion = road_frame.get_rotation_quaternion() * Quaternion.from_euler(tilt)
		var nearby := is_nearby(node, camera)
		if node is TrafficModels:
			node.set_nearby(nearby)
			if nearby:
				var steering := 0.0
				if vehicle.type == "car" and not vehicle.has("impact") and not reduced_motion:
					steering = clampf(-float(vehicle.get("yaw", 0.0)), -0.28, 0.28)
				node.roll(0.0 if reduced_motion else Road.metres_at_z(z) * float(vehicle.direction), steering)
			if vehicle.type == "car":
				update_car_indicators(node, vehicle, run.time, reduced_motion)
		# Un seul faisceau par véhicule, limité au voisinage de la caméra.
		if node is TuningCar:
			node.animate(run.time, Road.metres_at_z(z) * vehicle.direction, false, reduced_motion, night if nearby else 0.0)
		else:
			var light: SpotLight3D = node.get_node("Headlights")
			light.light_energy = 4.1 * night
			light.visible = night > 0.01 and nearby
		seen[id] = true
	# Trois matériaux partagés par tous les bus, y compris les remorques.
	if daylight:
		for layer: int in _bus_windows:
			daylight.tint_window(_bus_windows[layer], layer)
	for id: int in _vehicles.keys():
		if not seen.has(id):
			_vehicles[id].queue_free()
			_vehicles.erase(id)

static func is_nearby(node: Node3D, camera: Camera3D) -> bool:
	return camera.global_position.distance_squared_to(node.position) < NEAR_DISTANCE * NEAR_DISTANCE

func _make_vehicle(vehicle: Dictionary) -> Node3D:
	match vehicle.type:
		"bus":
			return _make_bus(vehicle.variant)
		"jackie_car":
			var tuning := TuningCar.new(vehicle.variant)
			_fit_vehicle(tuning, Traffic.SIZES.jackie_car * Vector3(2, 1, 2))
			return tuning
	return _make_traffic_model(vehicle.type, vehicle.variant, vehicle.color_index, true)


func _make_traffic_model(kind: String, variant: int, color_index: int, lit: bool) -> TrafficModels:
	var body := TrafficModels.new(kind, variant)
	for i in body.mesh.get_surface_count():
		var paint := body.mesh.surface_get_material(i)
		if paint.has_meta("enamel"):
			body.set_surface_override_material(i, _paints[posmod(color_index, _paints.size())])
		if lit and paint.has_meta("lens"):
			body.set_surface_override_material(i, _front_lenses if paint.get_meta("lens") == 1 else _rear_lenses)
	if lit:
		body.add_child(VehicleLights.traffic_beam(body.mesh.get_meta("beam")))
	return body


func make_breakdown(object: Dictionary) -> MeshInstance3D:
	var bus: bool = object.type == "broken_bus"
	var variant := int(object.get("variant", 0))
	var body := _make_bus(variant, false) if bus else _make_car(variant, int(object.get("color_index", 0)), false)
	if bus:
		_fit_vehicle(body, RoadHazards.visual_size(object.type))
	var bounds := body.mesh.get_aabb()
	var smoke := BreakdownSmoke.new()
	smoke.position = Vector3(0, bounds.end.y * 0.64, bounds.position.z + 0.18) if bus else body.mesh.get_meta("smoke")
	body.add_child(smoke)
	return body


static func _geometry_bounds(node: Node3D) -> AABB:
	var bounds := AABB()
	if node is MeshInstance3D:
		bounds = node.get_aabb()
	for child in node.get_children():
		if child is Node3D:
			var child_bounds := _geometry_bounds(child)
			if child_bounds.has_volume():
				child_bounds = child.transform * child_bounds
				bounds = bounds.merge(child_bounds) if bounds.has_volume() else child_bounds
	return bounds


static func _fit_vehicle(node: Node3D, size: Vector3) -> void:
	var bounds := node.transform * _geometry_bounds(node)
	node.scale *= size / bounds.size


func _make_car(variant_index: int, color_index: int, lit := true) -> MeshInstance3D:
	return _make_traffic_model("car", variant_index, color_index, lit)

func update_car_indicators(car: MeshInstance3D, vehicle: Dictionary, time: float, reduced_motion: bool) -> void:
	var hazard := vehicle.has("impact") and (reduced_motion or fmod(time, 0.84) < 0.42)
	_update_indicators(car, vehicle.get("indicator", 0), hazard)

func _update_indicators(car: MeshInstance3D, side: int, hazard := false) -> void:
	var left := _indicator_on if side < 0 or hazard else _indicator_off
	var right := _indicator_on if side > 0 or hazard else _indicator_off
	if car.get_surface_override_material(Car.LEFT_INDICATOR) != left:
		car.set_surface_override_material(Car.LEFT_INDICATOR, left)
	if car.get_surface_override_material(Car.RIGHT_INDICATOR) != right:
		car.set_surface_override_material(Car.RIGHT_INDICATOR, right)

func _make_bus(variant: int, lit := true) -> MeshInstance3D:
	var fleet: Array = FLEET.get_meta("fleet")
	var model: Dictionary = fleet[posmod(variant, fleet.size())]
	var bus := MeshInstance3D.new()
	_set_bus_mesh(bus, model.id, lit)
	for joint: Dictionary in model.get("joints", {}).values():
		var part := MeshInstance3D.new()
		_set_bus_mesh(part, joint.key, lit)
		bus.add_child(part)
	if model.has("trailer"):
		var trailer := MeshInstance3D.new()
		_set_bus_mesh(trailer, model.trailer, lit)
		bus.add_child(trailer)
	for axle: Dictionary in model.wheels:
		var wheel := MeshInstance3D.new()
		wheel.mesh = PaintedMesh.standard(FLEET.get_item_mesh(FLEET.find_item_by_name(axle.key)))
		wheel.position = Vector3(axle.x, axle.y, -axle.z)
		bus.add_child(wheel)
	bus.scale = Vector3(2.32 / model.width, 3.05 / model.height, 6.40 / model.length)
	if lit:
		_add_headlights(bus, model.headlamp[1], model.headlamp[2])
	return bus

func _set_bus_mesh(part: MeshInstance3D, key: String, lit: bool) -> void:
	part.mesh = PaintedMesh.standard(FLEET.get_item_mesh(FLEET.find_item_by_name(key)))
	if not lit:
		return
	for i in part.mesh.get_surface_count():
		var source := part.mesh.surface_get_material(i)
		var lens: int = source.get_meta("lens", 0)
		if source.has_meta("glass_layer"):
			var layer: int = source.get_meta("glass_layer")
			if not _bus_windows.has(layer):
				var glass := source.duplicate() as StandardMaterial3D
				glass.emission_enabled = true
				glass.emission_energy_multiplier = 0.0
				_bus_windows[layer] = glass
			part.set_surface_override_material(i, _bus_windows[layer])
		if lens == 1 or lens == 2:
			part.set_surface_override_material(i, _headlights if lens == 1 else _taillights)

func _add_headlights(vehicle: MeshInstance3D, height: float, front: float) -> void:
	vehicle.add_child(VehicleLights.traffic_beam(Vector3(0, height, -front - 0.08)))
