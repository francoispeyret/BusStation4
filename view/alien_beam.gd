extends Node3D
## Un puits de lumière relie l'émetteur à la route, même en virage.

const COLUMN_SHADER := preload("res://view/alien_beam_column.gdshader")
const PAD_SHADER := preload("res://view/alien_beam_pad.gdshader")
const ATTACK := Color("#7eabff")
const TRACTOR := Color("#68ffbf")
const ATTACK_RADIUS := 1.66
const TRACTOR_RADIUS := 2.20

static var _column_mesh: CylinderMesh
static var _pad_mesh: PlaneMesh

var _column_paint := ShaderMaterial.new()
var _pad_paint := ShaderMaterial.new()
var _column := MeshInstance3D.new()
var _pad := MeshInstance3D.new()


func _ready() -> void:
	if not _column_mesh:
		_column_mesh = CylinderMesh.new()
		_column_mesh.height = 1.0
		_column_mesh.top_radius = 0.24
		_column_mesh.bottom_radius = 1.0
		_column_mesh.cap_top = false
		_column_mesh.cap_bottom = false
		_column_mesh.radial_segments = 40
		_column_mesh.rings = 2
		_pad_mesh = PlaneMesh.new()
		_pad_mesh.size = Vector2.ONE * 2.0
	_column.name = "Column"
	_column.mesh = _column_mesh
	_column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_column.custom_aabb = AABB(Vector3(-40, -2, -40), Vector3(80, 39, 80))
	_column_paint.shader = COLUMN_SHADER
	_column.material_override = _column_paint
	_pad.name = "GroundPattern"
	_pad.mesh = _pad_mesh
	_pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pad_paint.shader = PAD_SHADER
	_pad.material_override = _pad_paint
	add_child(_column)
	add_child(_pad)
	hide()


func show_beam(outlet: Vector3, ground: Transform3D, strength: float, time: float, tractor: bool,
		lifting: bool, reduced_motion: bool, target_height := 0.0) -> void:
	var target := ground.origin
	if target_height > 0.0:
		target.y += clampf(target_height, 0.0, maxf(0.0, outlet.y - target.y - 0.65))
	var span := outlet - target
	visible = strength > 0.0 and span.y > 0.6
	if not visible:
		return
	var tint := TRACTOR if tractor else ATTACK
	var radius := TRACTOR_RADIUS if tractor else ATTACK_RADIUS
	var flow := time * (-1.18 if lifting else 1.18)
	if reduced_motion:
		flow = 0.0
	_column.position = target
	_column_paint.set_shader_parameter("span", span)
	_column_paint.set_shader_parameter("radius", radius)
	_column_paint.set_shader_parameter("tint", tint)
	_column_paint.set_shader_parameter("strength", strength)
	_column_paint.set_shader_parameter("flow", flow)
	_pad.transform = Transform3D(ground.basis * Basis.from_scale(Vector3(radius, 1.0, radius * 1.36)), ground.origin)
	_pad_paint.set_shader_parameter("tint", tint)
	_pad_paint.set_shader_parameter("strength", strength)
	_pad_paint.set_shader_parameter("flow", flow)
