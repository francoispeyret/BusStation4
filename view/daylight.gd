extends WorldEnvironment
## Les quatre palettes et les angles du soleil sont exprimés dans le repère de sky.js.

const PALETTES := [
	[Color(1,.72,.49), Color(.53,.64,.82), Color(1.03,.91,.79), Color(.91,.72,.59), Vector2(12.5,16.5), Vector2(6,13)],
	[Color(.83,.91,.95), Color(.31,.63,.89), Color.WHITE, Color(.82,.86,.85), Vector2(49,55), Vector2(30,-22)],
	[Color(1,.55,.31), Color(.46,.36,.61), Color(1.04,.73,.63), Color(.82,.54,.51), Vector2(17,12), Vector2(-13,-9)],
	[Color(.20,.26,.41), Color(.045,.065,.16), Color(.23,.31,.55), Color(.18,.24,.37), Vector2(14,16.5), Vector2(-5,6)]
]
var sun := DirectionalLight3D.new()
var sky_paint := ShaderMaterial.new()
var night := 0.0

func _ready() -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	sky_paint.shader = preload("res://view/arcade_sky.gdshader")
	environment.sky.sky_material = sky_paint
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	environment.ambient_light_energy = 0.72
	environment.fog_enabled = true
	environment.fog_density = 0.0016
	environment.fog_sky_affect = 0.05
	sun.directional_shadow_max_distance = 115
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.24
	sun.light_specular = 0.0
	add_child(sun)

func sample(lap: int, progress: float, showcase: bool) -> void:
	var i := posmod(lap - 1, 4)
	var j := (i + 1) % 4
	var a: Array = PALETTES[i]
	var b: Array = PALETTES[j]
	var t := smoothstep(1.0 - (1.0/3.0 if showcase else 0.06), 1.0, progress)
	night = lerpf(float(i == 3), float(j == 3), t)
	var elevation := lerpf(a[4].x, a[4].y, progress)
	var azimuth := lerpf(a[5].x, a[5].y, progress)
	var direction := _direction(lerpf(elevation, b[4].x, t), lerpf(azimuth, b[5].x, t))
	var solar := direction
	var lunar := direction
	if (i == 3 or j == 3) and t > 0:
		var departing := _direction(elevation, azimuth)
		var arriving := _direction(b[4].x, b[5].x)
		solar = arriving if i == 3 else departing
		lunar = departing if i == 3 else arriving
	sky_paint.set_shader_parameter("sun_direction", solar)
	sky_paint.set_shader_parameter("moon_direction", lunar)
	sky_paint.set_shader_parameter("night", night)
	sky_paint.set_shader_parameter("horizon", a[0].lerp(b[0], t))
	sky_paint.set_shader_parameter("zenith", a[1].lerp(b[1], t))
	var tint: Color = a[2].lerp(b[2], t)
	environment.ambient_light_color = tint
	environment.fog_light_color = a[3].lerp(b[3], t)
	sun.light_color = tint
	sun.light_energy = lerpf(0.18, 0.12, night)
	sun.look_at(sun.global_position - direction)

static func _direction(elevation: float, azimuth: float) -> Vector3:
	var e := deg_to_rad(elevation)
	var a := deg_to_rad(azimuth)
	return Vector3(cos(e) * sin(a), sin(e), -cos(e) * cos(a))
