extends RefCounted
## Relais entre la caméra de la route et les matériaux du poste de conduite.
## L’espace orthographique conserve le cadrage et les zones de clic du menu.

const Daylight := preload("res://view/daylight.gd")
const GARAGE_KEY := Color("ffbc6a")
const GARAGE_FILL := Color("675583")
const HANGAR_KEY := Color("fff1d2")
const HANGAR_FILL := Color("687caa")


static func exposure(source: Environment) -> Environment:
	var target := Environment.new()
	target.background_mode = Environment.BG_COLOR
	target.tonemap_mode = source.tonemap_mode
	target.tonemap_white = source.tonemap_white
	target.tonemap_exposure = source.tonemap_exposure
	return target


static func update(day: Daylight, camera: Camera3D, station: float) -> Vector3:
	var sun := day.sun
	var env := day.environment
	# La caméra vise la chaussée légèrement vers le bas. Le toit reste horizontal.
	var right := camera.global_basis.x.slide(Vector3.UP).normalized()
	var vehicle := Basis(right, Vector3.UP, right.cross(Vector3.UP))
	var direction := (vehicle.transposed() * sun.global_basis.z).normalized()
	var key := sun.light_color.srgb_to_linear() * sun.light_energy
	var fill := env.ambient_light_color.srgb_to_linear() * env.ambient_light_energy
	var sky := day.glass_colors[1].srgb_to_linear()
	var slope := Vector2.ZERO
	var strength := 0.0
	if day.cloud_shadows.visible:
		var clouds := day.cloud_shadows.material_override as ShaderMaterial
		slope = clouds.get_shader_parameter(&"light_slope")
		strength = clouds.get_shader_parameter(&"shadow_strength")
	if station > 0.0:
		# La rangée de lampes ambrées du garage cède la place au spot du hangar.
		var indoors := smoothstep(.08, .95, station)
		var hangar := smoothstep(1.0, 2.0, station)
		direction = direction.lerp(Vector3(0.28 * sin(station * TAU), .94, .25), indoors).normalized()
		var overhead := GARAGE_KEY.srgb_to_linear().lerp(HANGAR_KEY.srgb_to_linear() * .52, hangar)
		var bounce := GARAGE_FILL.srgb_to_linear().lerp(HANGAR_FILL.srgb_to_linear() * .25, hangar)
		key = key.lerp(overhead, indoors)
		fill = fill.lerp(bounce, indoors)
		sky = sky.lerp(Color("8575bd").srgb_to_linear(), indoors)
		strength *= 1.0 - indoors
	RenderingServer.global_shader_parameter_set(&"cabin_direction", direction)
	RenderingServer.global_shader_parameter_set(&"cabin_sun", Vector3(key.r, key.g, key.b))
	RenderingServer.global_shader_parameter_set(&"cabin_ambient", Vector3(fill.r, fill.g, fill.b))
	RenderingServer.global_shader_parameter_set(&"cabin_sky", Vector3(sky.r, sky.g, sky.b))
	RenderingServer.global_shader_parameter_set(&"cabin_eye", camera.global_position)
	RenderingServer.global_shader_parameter_set(&"cabin_cloud", Vector3(slope.x, slope.y, strength * sun.shadow_opacity))
	return direction
