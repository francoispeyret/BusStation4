extends Node3D
## Une instance du gang ou du trafic. Les deux rangées partagent leurs maillages,
## chaque auto conserve ses propres feux et son état de pilotage.

const MODELS := preload("res://view/jackie_models.res")
const PAINT := preload("res://view/jackie_paint.gdshader")
const NEON := preload("res://view/jackie_neon.gdshader")
const Lights := preload("res://view/vehicle_lights.gd")
const PROFILES := [2, 0, 2, 1, 2]
const LINK_COLORS := [Color("#f098ff"), Color("#77f9ff")]

var outlets: PackedVector3Array
var rear_anchor: Vector3
var _headlight: SpotLight3D
var _wheels: Array[MeshInstance3D] = []
var _wing: MeshInstance3D
var _ball: MeshInstance3D
var _paint := ShaderMaterial.new()
var _neon_paint := ShaderMaterial.new()
var _reflection := MeshInstance3D.new()
var _variant: int
var _wheel_radius: float


func _init(variant: int) -> void:
	_variant = variant
	_paint.shader = PAINT
	var body := MODELS.get_item_mesh(variant)
	_part(MODELS.get_item_name(variant), body, Vector3.ZERO)
	outlets = body.get_meta("outlets")
	rear_anchor = body.get_meta("anchor")
	_headlight = Lights.traffic_beam(body.get_meta("beam"))
	add_child(_headlight)
	var parts: Dictionary = body.get_meta("parts")
	for key: String in ["Roue_AV_G", "Roue_AV_D", "Roue_AR_G", "Roue_AR_D"]:
		_wheels.append(_part(key, parts[key].mesh, parts[key].pivot))
	_wheel_radius = _wheels[0].position.y
	_wing = _part("Aileron", parts.Aileron.mesh, parts.Aileron.pivot)
	if parts.has("Boule_Disco"):
		_ball = _part("Boule_Disco", parts.Boule_Disco.mesh, parts.Boule_Disco.pivot)

	# Plan sans volume pour ne pas élargir le gabarit calculé par TrafficView.
	var ground := PlaneMesh.new()
	ground.size = Vector2(5.2, body.get_aabb().size.z + 2.0)
	_reflection.mesh = ground
	_reflection.name = "RefletNeons"
	_reflection.position.y = 0.045
	_reflection.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_neon_paint.shader = NEON
	_neon_paint.set_shader_parameter("half_length", body.get_aabb().size.z * 0.5 - 0.30)
	_reflection.material_override = _neon_paint
	add_child(_reflection)


func _part(label: String, mesh: Mesh, pivot: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.position = pivot
	part.material_override = _paint
	add_child(part)
	return part


func animate(time: float, odometer: float, controlled: bool, reduced_motion: bool, lamp_level := 0.0,
		steer := 0.0, warning := 0.0, player := -1, grounded := true) -> void:
	_headlight.light_energy = 3.8 * lamp_level
	_headlight.visible = lamp_level > 0.01 and grounded
	var phase := 0.13 * _variant + (0.0 if reduced_motion else time * 0.44)
	var tint: Color = LINK_COLORS[maxi(0, player) % 2] if controlled else Color("#00eaff")
	var gain := 1.0 if controlled else 0.0
	_paint.set_shader_parameter("night", lamp_level)
	_paint.set_shader_parameter("phase", fposmod(phase, 1.0))
	_paint.set_shader_parameter("charge", warning)
	_paint.set_shader_parameter("tube", tint)
	_paint.set_shader_parameter("linked", gain)
	_reflection.visible = grounded
	_neon_paint.set_shader_parameter("tube", tint)
	_neon_paint.set_shader_parameter("gain", 0.42 + 0.42 * lamp_level + 0.30 * gain)
	_neon_paint.set_shader_parameter("charge", warning)
	var spin := 0.0 if reduced_motion else -fmod(odometer / (_wheel_radius * scale.z), TAU)
	for i in _wheels.size():
		var wheel := _wheels[i]
		var angle := steer if i < 2 and not reduced_motion else 0.0
		wheel.basis = Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, spin)
	_wing.rotation.x = 0.0 if reduced_motion else -0.22 * warning
	if _ball:
		_ball.rotation.y = 0.0 if reduced_motion else fmod(time * 1.75, TAU) + warning * 1.4
