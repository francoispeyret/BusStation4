extends MeshInstance3D
## Le ruban reste dans le ciel pendant que la soucoupe s'éloigne.

const TRAIL_SHADER := preload("res://view/alien_escape_trail.gdshader")
const MAX_RADIUS := 18.0

var _paint := ShaderMaterial.new()


func _ready() -> void:
	var ribbon := PlaneMesh.new()
	ribbon.orientation = PlaneMesh.FACE_Z
	ribbon.size = Vector2.ONE
	ribbon.subdivide_depth = 40
	mesh = ribbon
	_paint.shader = TRAIL_SHADER
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
	hide()


func show_trail(start: Vector3, finish: Vector3, progress: float, fade: float, reduced_motion: bool) -> void:
	var span := finish - start
	visible = fade > 0.0 and span.length_squared() > 0.01
	if not visible:
		return
	global_position = start
	# Les sommets sont étirés dans le shader : les limites suivent la trajectoire.
	custom_aabb = AABB(Vector3.ZERO, Vector3.ZERO).expand(span).grow(MAX_RADIUS)
	_paint.set_shader_parameter("span", span)
	_paint.set_shader_parameter("opacity", fade)
	_paint.set_shader_parameter("flash", 0.0 if reduced_motion else 1.0 - smoothstep(0.0, 0.21, progress))
	_paint.set_shader_parameter("width_scale", 0.76 if reduced_motion else 1.0 + 0.22 * (1.0 - fade))
