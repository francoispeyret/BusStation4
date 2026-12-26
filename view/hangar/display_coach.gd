extends Node3D
## Assemblage au repos, dans le même repère que le bus sur la route.
const Style := preload("res://view/alpin_style.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const TURN := PI - .69
const CENTER := Vector3(.72, .052, 0)

var coach_id: String
var _wheels: Array[MeshInstance3D] = []
var _spec: Dictionary
var _style: Vector3i


func mount(spec: Dictionary, style: Vector3i) -> void:
	_spec = spec
	_style = style
	coach_id = spec.id
	_part(coach_id)
	if spec.has("trailer"):
		_part(spec.trailer)
	for joint: Dictionary in spec.get("joints", {}).values():
		_part(joint.key)
	for axle: Dictionary in spec.wheels:
		var wheel := _part(axle.key)
		wheel.position = Vector3(axle.x, axle.y, -axle.z)
		_wheels.append(wheel)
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


func _part(key: String) -> MeshInstance3D:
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
	add_child(part)
	return part


func place(offset: float, inspection := 0.0) -> void:
	position = CENTER + Vector3(offset, 0, inspection * .47)
	rotation.y = TURN - inspection * .56 - smoothstep(0.0, 6.0, absf(offset)) * .73
	for i in _wheels.size():
		_wheels[i].rotation.x = offset / (_spec.wheels[i].radius * scale.x)
