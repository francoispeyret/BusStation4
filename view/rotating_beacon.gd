extends RefCounted

const PaintedMesh := preload("res://view/painted_mesh.gd")
const TURNS_PER_SECOND := 1.4

static func mount(parent: Node3D, center: Vector3, dome: Material, lens: Material, base: StandardMaterial3D) -> SpotLight3D:
	var cap := CylinderMesh.new()
	cap.top_radius = 0.39
	cap.bottom_radius = 0.46
	cap.height = 0.50
	cap.radial_segments = 16
	_part(parent, cap, center, dome)
	var foot := BoxMesh.new()
	foot.size = Vector3(0.98, 0.13, 0.98)
	if not base.detail_enabled:
		PaintedMesh.apply_detail(base)
	_part(parent, PaintedMesh.standard(foot, [0]), center + Vector3.DOWN * 0.29, base)
	var light := spotlight(parent, center)
	var reflector := BoxMesh.new()
	reflector.size = Vector3(0.38, 0.23, 0.08)
	_part(light, reflector, Vector3(0, 0.27, -0.38), lens)
	return light


static func spotlight(parent: Node3D, center: Vector3) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.position = center
	light.rotation_degrees.x = -34.0
	light.light_color = Color("#ffcf49")
	light.spot_range = 22.0
	light.spot_angle = 34.0
	light.spot_attenuation = 0.7
	light.spot_angle_attenuation = 0.65
	parent.add_child(light)
	return light


static func animate(light: SpotLight3D, time: float, opacity: float, reduced_motion: bool, phase := 0.0) -> void:
	var spin := 0.0 if reduced_motion else TAU * TURNS_PER_SECOND * time
	light.rotation.y = spin + phase
	light.light_energy = 7.0 * opacity


static func _part(parent: Node3D, mesh: Mesh, center: Vector3, paint: Material) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = center
	part.material_override = paint
	parent.add_child(part)
