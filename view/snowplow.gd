extends Node3D

const Road := preload("res://arcade/road.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const THROW_SECONDS := 0.66

var _beacons: Array[StandardMaterial3D] = []


func _ready() -> void:
	name = "Snowplow"
	var orange := _paint("#ed791c")
	var steel := _paint("#687481")
	var rubber := _paint("#24272c")
	var glass := _paint("#253c51")
	var blade := _paint("#f2b323")
	var white := _paint("#fff4cb")
	var red := _paint("#db392d")
	white.emission_enabled = true
	white.emission = white.albedo_color
	white.emission_energy_multiplier = 0.65
	_box(Vector3(0, 0.69, 0), Vector3(2.50, 0.48, 5.4), steel)
	_box(Vector3(0, 1.46, 1.03), Vector3(2.60, 1.20, 3.16), orange)
	_box(Vector3(0, 2.03, 1.06), Vector3(2.70, 0.13, 3.24), steel)
	_box(Vector3(0, 1.93, -1.58), Vector3(2.38, 2.40, 1.88), orange)
	_box(Vector3(0, 2.48, -2.53), Vector3(2.15, 0.77, 0.03), glass)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * 1.19, 2.43, -1.63), Vector3(0.03, 0.67, 1.13), glass)
		_box(Vector3(side * 0.91, 1.16, -2.55), Vector3(0.32, 0.25, 0.07), white)
		_box(Vector3(side * 0.89, 1.05, 2.64), Vector3(0.29, 0.22, 0.07), red)
		for z: float in [-1.61, 0.93, 1.98]:
			_wheel(Vector3(side * 1.23, 0.52, z), rubber, steel)
		var lamp := _paint("#ff991b")
		lamp.emission_enabled = true
		lamp.emission = lamp.albedo_color
		_beacons.append(lamp)
		_box(Vector3(side * 0.85, 3.20, -1.52), Vector3(0.26, 0.19, 0.26), lamp)
		var wing := _box(Vector3(side * 1.09, 0.72, -3.36), Vector3(2.34, 1.30, 0.22), blade)
		wing.rotation = Vector3(0.26, -side * 0.36, 0.0)
		_box(Vector3(side * 1.10, 0.20, -3.49), Vector3(2.38, 0.23, 0.28), steel).rotation.y = -side * 0.36
	hide()


func render_run(run, camera: Camera3D, showroom: bool, reduced_motion: bool) -> void:
	var sweep: Dictionary = run.snowplow
	if showroom or sweep.is_empty():
		hide()
		return
	var progress := (float(run.time) - float(sweep.start)) / float(sweep.duration)
	visible = progress >= 0.0 and progress < 1.0
	if not visible:
		return
	var z := lerpf(sweep.z, sweep.end_z, progress) - 3.4
	position = Vector3(Road.road_x(z), 0.0, run.road_z - z)
	position.y = Biomes.ground_bend(position, camera)
	var forward := Vector3(Road.road_slope(z), 0, -1)
	var gradient := Biomes.ground_bend_gradient(position, camera)
	forward.y = gradient.dot(forward)
	basis = Basis.looking_at(forward, Vector3.UP - gradient)
	var lit := floori(progress * 6.0) % 2
	for i in _beacons.size():
		_beacons[i].emission_energy_multiplier = 0.7 if reduced_motion else (1.8 if i == lit else 0.25)


static func displaced(run, records: Array, reduced_motion: bool) -> Array[Dictionary]:
	var sweep: Dictionary = run.snowplow
	var poses: Array[Dictionary] = []
	for record: Dictionary in records:
		var reach := inverse_lerp(float(sweep.z), float(sweep.end_z), float(record.z))
		var swept_at := float(sweep.start) + reach * float(sweep.duration)
		var elapsed := float(run.time) - maxf(swept_at, record.cleared_at)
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
	return paint


func _box(center: Vector3, dimensions: Vector3, paint: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	return _part(mesh, center, paint)


func _wheel(center: Vector3, tire: Material, hub: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.52
	mesh.bottom_radius = 0.52
	mesh.height = 0.38
	mesh.radial_segments = 12
	_part(mesh, center, tire).rotation.z = PI * 0.5
	var cap := mesh.duplicate() as CylinderMesh
	cap.top_radius = 0.26
	cap.bottom_radius = 0.26
	cap.height = 0.40
	_part(cap, center, hub).rotation.z = PI * 0.5


func _part(mesh: Mesh, center: Vector3, paint: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = center
	part.material_override = paint
	add_child(part)
	return part
