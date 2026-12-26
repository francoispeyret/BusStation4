extends Node3D
## Le train roulant suit le sol. Seule la carrosserie se déforme.
const Style := preload("res://view/coach_style.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const Maneuver := preload("res://view/hangar/maneuver.gd")
const Lights := preload("res://view/vehicle_lights.gd")
const CENTER := Vector3(.72, .052, 0)
const TABLE_RADIUS := 3.406
const CLEAR_RADIUS := 3.10

var coach_id: String
var dimensions: Vector3
var _extent := Vector3.ZERO
var _body := Node3D.new()
var _hinge: Node3D
var _trailer_axle: Node3D
var _path: Maneuver
var _reverse: SpotLight3D
var _wheels: Array[MeshInstance3D] = []
var _spec: Dictionary
var _style: Vector3i


func mount(spec: Dictionary, style: Vector3i) -> void:
	_spec = spec
	_style = style
	coach_id = spec.id
	dimensions = Vector3(spec.width, spec.height, spec.length)
	add_child(_body)
	_extent = dimensions * .5
	_part(coach_id, _body)
	var trailer: MeshInstance3D
	if spec.has("trailer"):
		_hinge = Node3D.new()
		_hinge.position.z = -spec.jointZ
		_body.add_child(_hinge)
		_trailer_axle = Node3D.new()
		_trailer_axle.position = _hinge.position
		add_child(_trailer_axle)
		trailer = _part(spec.trailer, _hinge)
		trailer.position = -_hinge.position
	for joint: Dictionary in spec.get("joints", {}).values():
		_part(joint.key, _body)
	for axle: Dictionary in spec.wheels:
		var behind: bool = trailer != null and axle.z < spec.jointZ
		var wheel := _part(axle.key, _trailer_axle if behind else self)
		wheel.position = Vector3(axle.x, axle.y, -axle.z)
		if behind:
			wheel.position -= _trailer_axle.position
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
	# Même de trois quarts, les accessoires restent entre la palette et les clés.
	var radius := Vector2(_extent.x, _extent.z).length()
	scale = Vector3.ONE * minf(1.0, minf(CLEAR_RADIUS / radius, 3.78 / spec.height))
	place(0.0)


func _part(key: String, parent: Node3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = PaintedMesh.standard(Style.mesh(key, _style))
	if parent == _body or parent == _hinge:
		# L’échelle reste identique quand on remplace la livrée.
		var bounds := Style.mesh(key, Vector3i.ZERO).get_aabb()
		_extent = _extent.max(bounds.position.abs()).max(bounds.end.abs())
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


func place(turn := 0.0) -> void:
	position = CENTER
	rotation.y = Maneuver.PARK + turn
	_body.transform = Transform3D.IDENTITY
	_reverse.light_energy = 0.0
	if _hinge:
		_hinge.rotation.y = 0.0
		_trailer_axle.rotation.y = 0.0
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
		_trailer_axle.rotation.y = pose.hinge
	_reverse.light_energy = 0.0 if departing else 2.2 * smoothstep(0, .35, distance)
	# Franchir les quelques centimètres entre les rails et le carrelage.
	position.y -= .048 * smoothstep(1.0, 6.0, distance)
	for i in _wheels.size():
		var wheel := _wheels[i]
		wheel.basis = Basis(Vector3.UP, pose.steer[i]) * Basis(Vector3.RIGHT, pose.spin[i])
		var point := (wheel.global_position - CENTER).rotated(Vector3.UP, -Maneuver.PARK)
		var rail := maxf(absf(point.x) - 2.08, absf(point.z - .71) - 4.92)
		var edge := minf(rail, Vector2(point.x, point.z).length() - TABLE_RADIUS)
		var floor_y := CENTER.y - .048 * smoothstep(-.15, .15, edge)
		wheel.position.y = _spec.wheels[i].y + (floor_y - position.y) / scale.x


func spring(t: float, departing: bool) -> void:
	# Anticipation, détente, puis le toit se déporte à l'extérieur du virage.
	var height: float
	var roll: float
	var pitch: float
	var stretch: float
	if departing:
		var dip := beat(t, 0, .071, .14)
		var kick := beat(t, .075, .164, .255)
		stretch = beat(t, .19, .37, .59)
		height = -.25 * dip + .16 * kick - .13 * stretch
		roll = -.065 * dip + .25 * beat(t, .147, .276, .416)
		pitch = -.10 * dip + .19 * kick + .09 * stretch
	else:
		# La caisse s'écrase sur les suspensions et rebondit deux fois.
		var brake := beat(t, .70, .817, .881)
		var bounce := beat(t, .818, .88, .947)
		var settle := beat(t, .899, .941, 1)
		stretch = beat(t, .32, .51, .705)
		height = -.12 * stretch - .27 * brake + .16 * bounce - .057 * settle
		roll = -.23 * beat(t, .508, .66, .795) + .09 * brake - .045 * bounce
		pitch = -.12 * stretch + .19 * brake - .11 * bounce + .033 * settle
	# Incliner davantage le haut que le bas, pour garder les passages de roue
	# en face des pneus. Le soufflet et la remorque suivent la même déformation.
	var pivot := Vector3.UP * .46
	var shape := Basis(Vector3(1.0 - .19 * height, -.30 * roll, 0),
		Vector3(roll, 1.0 + height, pitch),
		Vector3(0, -.26 * pitch, 1.0 - .12 * height + .075 * stretch))
	_body.transform = Transform3D(shape, pivot - shape * pivot + Vector3.UP * .06 * absf(pitch))


static func beat(t: float, start: float, peak: float, end: float) -> float:
	return smoothstep(start, peak, t) - smoothstep(peak, end, t)
