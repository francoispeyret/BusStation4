extends Node3D

const Road := preload("res://arcade/road.gd")
const Run := preload("res://arcade/run.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const THROW_SECONDS := 0.66
const BLADE_LEAD := 5.65
const BLADE_ANGLE := 0.26
const BODY_WIDTH := 2.0 * Road.LANE_WIDTH
const REAR_BUMPER_Z := 4.48
const WHEEL_HUB_WIDTH := 0.94
const FLIGHT_CLIMB := 135.0
const FLIGHT_DRIFT := 18.0
const BEACON_TURNS_PER_SECOND := 1.4

var _paints: Array[StandardMaterial3D] = []
var _paint_colors: Array[Color] = []
var _beacons: Array[SpotLight3D] = []
var _wings: Array[Node3D] = []
var _flashing := false
var lamp_level := 0.0
var _work_lights: Array[SpotLight3D] = []


func _ready() -> void:
	name = "Snowplow"
	var orange := _paint("#eb5d23")
	var safety_orange := _paint("#ff8136")
	var steel := _paint("#344a59")
	var rubber := _paint("#24272c")
	var glass := _paint("#253c51")
	var white := _emissive("#fff4cb", 0.65)
	var red := _emissive("#f23827", 0.85)
	var dome := _emissive("#ff8619", 0.68)
	var lens := _emissive("#ffdd48", 2.0)
	_box(Vector3(0, 1.12, 0.28), Vector3(BODY_WIDTH - 0.85, 0.72, 8.26), steel)
	_box(Vector3(0, 2.48, 1.53), Vector3(BODY_WIDTH - 0.14, 2.35, 5.18), orange)
	_box(Vector3(0, 3.69, 1.53), Vector3(BODY_WIDTH, 0.16, 5.30), safety_orange)
	_box(Vector3(0, 2.51, 4.16), Vector3(BODY_WIDTH - 0.03, 1.63, 0.18), safety_orange)
	_box(Vector3(0, 1.24, REAR_BUMPER_Z), Vector3(BODY_WIDTH, 0.50, 0.48), steel)
	_box(Vector3(0, 2.91, -2.41), Vector3(BODY_WIDTH - 0.06, 3.85, 2.87), orange)
	_box(Vector3(0, 3.89, -3.86), Vector3(BODY_WIDTH - 0.55, 1.21, 0.05), glass)
	_box(Vector3(0, 0.73, -4.50), Vector3(2.95, 0.50, 2.32), steel)
	var half_body_width := 0.5 * BODY_WIDTH
	var wing_width := Road.ROAD_HALF_WIDTH / cos(BLADE_ANGLE)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * (half_body_width - 0.02), 3.84, -2.65), Vector3(0.04, 1.12, 1.97), glass)
		_box(Vector3(side * (half_body_width - 0.64), 2.04, -3.87), Vector3(0.61, 0.40, 0.08), white)
		_box(Vector3(side * (half_body_width - 0.62), 1.28, 4.74), Vector3(0.78, 0.30, 0.07), red)
		for x: float in [0.82, 1.64, 2.46]:
			_box(Vector3(side * x, 2.50, 4.26), Vector3(0.35, 1.61, 0.035), rubber).rotation.z = side * 0.67
		for z: float in [-2.80, 1.38, 3.39]:
			_wheel(Vector3(side * (half_body_width - 0.5 * WHEEL_HUB_WIDTH), 0.92, z), rubber, steel)
		_beacon(Vector3(side * (half_body_width - 0.86), 5.12, -2.31), dome, lens, rubber)
		var point := Vector3(side * (half_body_width - 0.64), 2.04, -3.96)
		var work := preload("res://view/vehicle_lights.gd").traffic_beam(point)
		work.rotation_degrees = Vector3(-8.0, -side * 7.0, 0.0)
		add_child(work)
		_work_lights.append(work)
		var wing := Node3D.new()
		wing.position.z = -BLADE_LEAD
		wing.rotation.y = -side * BLADE_ANGLE
		add_child(wing)
		_wings.append(wing)
		_box(Vector3(side * wing_width * 0.5, 1.19, 0), Vector3(wing_width, 2.14, 0.34), safety_orange, wing).rotation.x = 0.23
		_box(Vector3(side * wing_width * 0.5, 0.20, -0.24), Vector3(wing_width, 0.32, 0.40), steel, wing)
	hide()


func render_run(run: Run, sweep: Dictionary, camera: Camera3D, showroom: bool, reduced_motion: bool) -> void:
	if showroom or sweep.is_empty():
		hide()
		return
	var elapsed := float(run.time) - float(sweep.start)
	var duration: float = sweep.duration
	var airtime := elapsed - duration
	visible = elapsed >= 0.0 and airtime < Run.SNOWPLOW_FLIGHT_SECONDS
	if not visible:
		return
	for wing in _wings:
		wing.scale.x = run.road_half_width / Road.ROAD_HALF_WIDTH
	var z := lerpf(sweep.z, sweep.end_z, minf(elapsed / duration, 1.0)) - BLADE_LEAD
	position = Vector3(Road.road_x(z), 0.0, run.road_z - z)
	position.y = Biomes.ground_bend(position, camera)
	var forward := Vector3(Road.road_slope(z), 0, -1)
	var gradient := Biomes.ground_bend_gradient(position, camera)
	forward.y = gradient.dot(forward)
	basis = Basis.looking_at(forward, Vector3.UP - gradient)
	# Le camion apparaît à mesure que son pare-chocs arrière libère le bus.
	var opacity := smoothstep(-1.4, 5.3, -position.z - REAR_BUMPER_Z)
	if airtime > 0.0:
		opacity = 1.0
		var flight := airtime / Run.SNOWPLOW_FLIGHT_SECONDS
		var speed := (float(sweep.end_z) - float(sweep.z)) / duration
		# Prolonger la tangente au point de décollage pendant la montée.
		position += forward * speed * airtime
		transform = flight_pose(transform, flight, reduced_motion)
	_animate_paint(elapsed, opacity, reduced_motion)


func show_boss(pose: Transform3D, time: float, reduced_motion: bool, opacity: float, flash: float) -> void:
	transform = pose
	visible = opacity > 0.0
	_animate_paint(time, opacity, reduced_motion)
	if flash > 0.0 or _flashing:
		for i in _paints.size():
			_paints[i].albedo_color = _paint_colors[i].lerp(Color("#f53936"), flash)
			_paints[i].albedo_color.a = opacity
		_flashing = flash > 0.0


static func flight_pose(pose: Transform3D, progress: float, reduced_motion: bool) -> Transform3D:
	var climb := progress * progress * lerpf(0.45, 1.0, progress)
	pose.origin += Vector3.UP * FLIGHT_CLIMB * climb
	if not reduced_motion:
		pose.origin += pose.basis.x * FLIGHT_DRIFT * progress * progress
		var tilt := smoothstep(0.0, 0.65, progress)
		pose.basis = pose.basis.rotated(pose.basis.x, 0.79 * tilt)
		pose.basis = pose.basis.rotated(-pose.basis.z, 0.27 * tilt)
	return pose


func _animate_paint(elapsed: float, opacity: float, reduced_motion: bool) -> void:
	var transparency := BaseMaterial3D.TRANSPARENCY_ALPHA if opacity < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
	for paint in _paints:
		if paint.transparency != transparency:
			paint.transparency = transparency
		paint.albedo_color.a = opacity
	for work in _work_lights:
		work.light_energy = 4.5 * lamp_level * opacity
		work.visible = work.light_energy > 0.01
	var spin := 0.0 if reduced_motion else TAU * BEACON_TURNS_PER_SECOND * elapsed
	for i in _beacons.size():
		var light := _beacons[i]
		light.rotation.y = spin + i * PI
		light.light_energy = 7.0 * opacity


static func displaced(run: Run, group: String, reduced_motion: bool) -> Array[Dictionary]:
	var poses: Array[Dictionary] = []
	for owner: Run in [run, run.teammate()]:
		if owner == null or owner.snowplow.is_empty():
			continue
		var sweep := owner.snowplow
		for record: Dictionary in sweep[group]:
			var reach := inverse_lerp(float(sweep.z), float(sweep.end_z), float(record.z))
			var swept_at := float(sweep.start) + reach * float(sweep.duration)
			var elapsed := run.time - maxf(swept_at, record.cleared_at)
			var p := elapsed / THROW_SECONDS
			if p >= 1.0:
				continue
			var pose := record.duplicate()
			pose.z -= run.road_z
			if p > 0.0:
				var side := signf(float(record.lane))
				if side == 0.0:
					side = -1.0 if int(record.id) % 2 == 0 else 1.0
				var slide := p * (2.0 - p)
				pose.lane += side * slide * 3.5
				pose.z += 9.0 * slide
				pose.height = float(record.get("height", 0.0)) + (5.4 if reduced_motion else 20.0) * p * (1.0 - p)
				if not reduced_motion:
					pose.yaw = float(record.get("yaw", 0.0)) + side * slide * 2.8
					pose.roll = float(record.get("roll", 0.0)) + side * slide * 3.9
					pose.pitch = float(record.get("pitch", 0.0)) + slide * 2.1
			poses.append(pose)
	return poses


func _paint(html: String) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(html)
	paint.roughness = 0.67
	_paints.append(paint)
	_paint_colors.append(paint.albedo_color)
	return paint


func _emissive(html: String, energy: float) -> StandardMaterial3D:
	var paint := _paint(html)
	paint.emission_enabled = true
	paint.emission = paint.albedo_color
	paint.emission_energy_multiplier = energy
	return paint


func _beacon(center: Vector3, dome: Material, lens: Material, base: Material) -> void:
	var cap := CylinderMesh.new()
	cap.top_radius = 0.39
	cap.bottom_radius = 0.46
	cap.height = 0.50
	cap.radial_segments = 16
	_part(cap, center, dome)
	_box(center - Vector3.UP * 0.29, Vector3(0.98, 0.13, 0.98), base)
	var light := SpotLight3D.new()
	light.position = center
	light.rotation_degrees.x = -34.0
	light.light_color = Color("#ffcf49")
	light.spot_range = 22.0
	light.spot_angle = 34.0
	light.spot_attenuation = 0.7
	light.spot_angle_attenuation = 0.65
	add_child(light)
	_beacons.append(light)
	_box(Vector3(0, 0.27, -0.38), Vector3(0.38, 0.23, 0.08), lens, light)


func _box(center: Vector3, dimensions: Vector3, paint: Material, parent: Node3D = null) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	return _part(mesh, center, paint, parent)


func _wheel(center: Vector3, tire: Material, hub: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.92
	mesh.bottom_radius = 0.92
	mesh.height = 0.91
	mesh.radial_segments = 12
	_part(mesh, center, tire).rotation.z = PI * 0.5
	var cap := mesh.duplicate() as CylinderMesh
	cap.top_radius = 0.46
	cap.bottom_radius = 0.46
	cap.height = WHEEL_HUB_WIDTH
	_part(cap, center, hub).rotation.z = PI * 0.5


func _part(mesh: Mesh, center: Vector3, paint: Material, parent: Node3D = null) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var solid := paint as StandardMaterial3D
	if solid != null and not solid.emission_enabled:
		if not solid.detail_enabled:
			PaintedMesh.apply_detail(solid)
		mesh = PaintedMesh.standard(mesh, [0])
	part.mesh = mesh
	part.position = center
	part.material_override = paint
	(self if parent == null else parent).add_child(part)
	return part
