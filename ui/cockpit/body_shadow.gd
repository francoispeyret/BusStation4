extends SubViewport
## Carte de profondeur locale des tôles, vue depuis le soleil. Seule la coque
## y figure. La planche de bord ne peut donc pas occulter ses propres touches.

const SPAN := 22.0
var _camera := Camera3D.new()
var _last := Vector3.ZERO


func setup(body: MeshInstance3D) -> void:
	name = "BodyShadow"
	size = Vector2i(1024, 1024)
	own_world_3d = true
	transparent_bg = true
	render_target_update_mode = UPDATE_DISABLED
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.size = SPAN
	_camera.far = 82
	_camera.environment = Environment.new()
	add_child(_camera)
	body.reparent(self, false)
	var depth := ShaderMaterial.new()
	depth.shader = preload("res://ui/cockpit/body_depth.gdshader")
	body.material_override = depth
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func project(direction: Vector3) -> void:
	# La carte reste valable tant que l’angle est fixe, notamment en mode réduit.
	if direction.is_equal_approx(_last):
		return
	_last = direction
	# Une base continue du soleil rasant jusqu’au zénith.
	var right := Quaternion(Vector3.UP, direction) * Vector3.RIGHT
	_camera.transform = Transform3D(Basis(right, direction.cross(right), direction), direction * 40.0)
	RenderingServer.global_shader_parameter_set(&"cabin_shadow_axis", right / SPAN)
	render_target_update_mode = UPDATE_ONCE


func suspend() -> void:
	render_target_update_mode = UPDATE_DISABLED
	_last = Vector3.ZERO
