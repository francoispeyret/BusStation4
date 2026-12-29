extends Node3D
## Un seul plateau par invocation. Le décor, la lumière et la caméra
## appartiennent au monde privé du plan, jamais à celui de la conduite.

const SHOTS := {
	"stag": [preload("res://view/ultra/stag.gd"), preload("res://assets/skies/aube-corail.png")],
	"ram": [preload("res://view/ultra/ram.gd"), preload("res://assets/skies/cumulus-ivoire.png")],
	"rabbit": [preload("res://view/ultra/rabbit.gd"), preload("res://assets/skies/nebuleuse-de-jade.png")],
	"fennec": [preload("res://view/ultra/fennec.gd"), preload("res://assets/skies/brume-de-miel.png")],
	"whale": [preload("res://view/ultra/whale.gd"), preload("res://assets/skies/eclaircies-turquoise.png")],
	"moth": [preload("res://view/ultra/moth.gd"), preload("res://assets/skies/nuit-amethyste.png")],
	"butterfly": [preload("res://view/ultra/butterfly.gd"), preload("res://assets/skies/cirrus-azur.png")],
	"turtle": [preload("res://view/ultra/turtle.gd"), preload("res://assets/skies/eclaircies-turquoise.png")],
	"cat": [preload("res://view/ultra/cat.gd"), preload("res://assets/skies/front-lavande.png")],
}
var camera := Camera3D.new()
var shot: Node3D


func setup(id: String) -> void:
	var night := id in ["rabbit", "moth"]
	var warm := id in ["stag", "fennec", "cat"]
	var haze := Color("#49477f") if night else (Color("#ffd7af") if warm else Color("#afe1ed"))
	var horizon := ShaderMaterial.new()
	horizon.shader = preload("res://view/ultra/horizon.gdshader")
	horizon.set_shader_parameter(&"paint", SHOTS[id][1])
	horizon.set_shader_parameter(&"night", night)
	horizon.set_shader_parameter(&"haze", haze)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.sky.sky_material = horizon
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#99abed") if night else Color("#cddfff")
	env.ambient_light_energy = 0.46 if night else 0.68
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 57.0
	env.fog_depth_end = 210.0
	env.fog_light_color = haze
	env.fog_sky_affect = 0.0
	if RenderingServer.get_current_rendering_method() != "gl_compatibility":
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_white = 2.45
		env.tonemap_exposure = 1.1
		env.glow_enabled = true
		env.glow_intensity = 0.55
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-31 if warm else -46, 143 if id == "moth" else 38, 0)
	sun.light_energy = 0.82 if night else 1.48
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		sun.light_energy *= 0.68
		env.ambient_light_energy *= 0.85
	sun.light_color = Color("#b2ccff") if night else (Color("#ffbc7f") if warm else Color("#ffefd8"))
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.62
	sun.directional_shadow_max_distance = 115.0
	add_child(sun)
	add_child(camera)
	camera.current = true
	shot = SHOTS[id][0].new()
	add_child(shot)
	shot.setup()


func sample(t: float) -> void:
	shot.sample(camera, t)
