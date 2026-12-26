extends Node3D
## Le train roulant suit le sol. La caisse prend un léger roulis en virage.
const Style := preload("res://view/alpin_style.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const Maneuver := preload("res://view/hangar/maneuver.gd")
const Lights := preload("res://view/vehicle_lights.gd")
const CENTER := Vector3(.72, .052, 0)

var coach_id: String
var _body := Node3D.new()
var _hinge: Node3D
var _path: Maneuver
var _reverse: SpotLight3D
var _wheels: Array[MeshInstance3D] = []
var _spec: Dictionary
var _style: Vector3i


func mount(spec: Dictionary, style: Vector3i) -> void:
	_spec = spec
	_style = style
	coach_id = spec.id
	add_child(_body)
	_part(coach_id, _body)
	var trailer: MeshInstance3D
	if spec.has("trailer"):
		_hinge = Node3D.new()
		_hinge.position.z = -spec.jointZ
		add_child(_hinge)
		trailer = _part(spec.trailer, _hinge)
		trailer.position = -_hinge.position
	for joint: Dictionary in spec.get("joints", {}).values():
		_part(joint.key, _body)
	for axle: Dictionary in spec.wheels:
		var wheel := _part(axle.key, trailer if trailer and axle.z < spec.jointZ else self)
		wheel.position = Vector3(axle.x, axle.y, -axle.z)
		_wheels.append(wheel)
	for side in [-1, 1]:
		var point := Vector3(side * spec.headlamp[0], spec.headlamp[1], -spec.headlamp[2] - .12)
		var lamp := Lights.headlight(point, 5.2, 26, 22)
		lamp.light_color = Color("ffce88")
		lamp.light_energy = 2.8
		_body.add_child(lamp)
	_reverse = Lights.headlight(Vector3(0, spec.taillamp[1], -spec.taillamp[2] + .24), 3.4, 48, 32)
	_reverse.light_color = Color("fff3db")
	_reverse.rotation.y = PI
	(trailer if trailer else _body).add_child(_reverse)
	var contact := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(spec.width * 1.6, spec.length * 1.23)
	contact.mesh = plane
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://view/hangar/contact.gdshader")
	contact.material_override = shade
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(contact)
	scale = Vector3.ONE * minf(1.0, minf(6.7 / spec.length, 3.78 / spec.height))
	place(0.0)


func _part(key: String, parent: Node3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = PaintedMesh.standard(Style.mesh(key, _style))
	for i in part.mesh.get_surface_count():
		var source := part.mesh.surface_get_material(i) as StandardMaterial3D
		if source.get_meta(&"lens", 0) == 1 or source.has_meta("glass_layer"):
			var paint := source.duplicate() as StandardMaterial3D
			paint.emission_enabled = true
			paint.emission = Color("125071") if source.has_meta("glass_layer") else Color("ffc162")
			paint.emission_energy_multiplier = .68 if source.has_meta("glass_layer") else 1.85
			part.set_surface_override_material(i, paint)
	parent.add_child(part)
	return part


func place(inspection := 0.0) -> void:
	position = CENTER + Vector3.BACK * (inspection * .47)
	rotation.y = Maneuver.PARK - inspection * .7
	_body.rotation = Vector3.ZERO
	_reverse.light_energy = 0.0
	if _hinge:
		_hinge.rotation.y = 0.0
	for i in _wheels.size():
		_wheels[i].basis = Basis.IDENTITY
		_wheels[i].position.y = _spec.wheels[i].y


func drive(distance: float, departing: bool) -> void:
	if not _path or _path.departing != departing:
		_path = Maneuver.new(_spec, scale.x, departing)
	var pose := _path.at(distance)
	position = CENTER + pose.center
	rotation.y = pose.yaw
	if _hinge:
		_hinge.rotation.y = pose.hinge
	_reverse.light_energy = 0.0 if departing else 2.2 * smoothstep(0, .35, distance)
	var lean := smoothstep(0.0, 3.0, distance) * (1.0 - smoothstep(4.0, 10.0, distance))
	_body.rotation.z = lean * (-.025 if departing else .014)
	_body.rotation.x = .015 * smoothstep(0, .8, distance) * (1.0 - smoothstep(.8, 3.5, distance))
	# Franchir les quelques centimètres entre les rails et le carrelage.
	position.y -= .048 * smoothstep(1.0, 6.0, distance)
	for i in _wheels.size():
		var wheel := _wheels[i]
		wheel.basis = Basis(Vector3.UP, pose.steer[i]) * Basis(Vector3.RIGHT, pose.spin[i])
		var point := (wheel.global_position - CENTER).rotated(Vector3.UP, -Maneuver.PARK)
		var edge := maxf(absf(point.x) - 2.08, absf(point.z - .71) - 4.92)
		var floor_y := CENTER.y - .048 * smoothstep(-.15, .15, edge)
		wheel.position.y = _spec.wheels[i].y + (floor_y - position.y) / scale.x
