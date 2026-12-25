extends Node3D
## Le hangar est un plateau isolé. Seules les poussières bougent, sur le GPU.

const G := preload("res://view/garage/geometry.gd")
const LIGHT := Vector3(-1.10, 7.0, 0.06)
const OPENING := 24.0
const ORANGE := Color("ff570c")
const STRIPE := Color("fff7dc")
const STEEL := Color("425069")
const RUBBER := Color("262633")
const SIDES := 24
const TURN := deg_to_rad(31.0)

var camera := Camera3D.new()


func _ready() -> void:
	camera.position = Vector3(0, 3.55, 9.7)
	camera.rotation_degrees = Vector3(-11.9, 0, 0)
	camera.fov = 34.84
	camera.near = 0.12
	camera.far = 48.0
	add_child(camera)
	_lights()
	_warehouse()
	_cone()
	_air()


func _lights() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("10101d")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("687caa")
	env.ambient_light_energy = 0.25
	env.fog_enabled = true
	env.fog_light_color = Color("30354d")
	env.fog_light_energy = 0.30
	env.fog_density = 0.031
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	var spot := SpotLight3D.new()
	spot.position = LIGHT
	spot.light_color = Color("fff1d2")
	spot.light_energy = 37.0
	spot.spot_angle = OPENING
	spot.spot_attenuation = 1.52
	spot.spot_range = 12.0
	spot.shadow_enabled = true
	spot.shadow_bias = 0.24 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 0.035
	spot.light_size = 0.16
	add_child(spot)
	spot.look_at(Vector3.ZERO, Vector3.BACK)
	# Contre-jour froid et rebond du projecteur sur le sol.
	for source: Vector3 in [Vector3(1.7, 3.0, -1.6), Vector3(-0.95, 1.8, 2.3)]:
		var fill := OmniLight3D.new()
		fill.position = source
		fill.light_color = Color("99c8ff") if source.z < 0 else Color("ffdab0")
		fill.light_energy = 4.5 if source.z < 0 else 2.15
		fill.omni_range = 3.7
		add_child(fill)


func _mesh(shape: Mesh, surface: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.material_override = surface
	add_child(part)
	return part


func _solid(parts: G, roughness: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = roughness
	_mesh(parts.finish(), mat)


func _warehouse() -> void:
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(42, 36)
	var concrete := ShaderMaterial.new()
	concrete.shader = preload("res://view/garage/beton.gdshader")
	concrete.set_shader_parameter("turn", TURN)
	_mesh(floor_mesh, concrete)
	var frame := G.new()
	frame.box(Vector3(0, 4, -10.2), Vector3(38, 8, 0.24), Color("171b27"))
	for j in 17:
		frame.box(Vector3(0, 0.2 + j * 0.38, -10), Vector3(8, 0.35, 0.1), Color("282c3a"))
	for side: int in [-1, 1]:
		var exit := OmniLight3D.new()
		exit.position = Vector3(3.1 * side, 1.2, -8.65)
		exit.light_color = Color("6499e2")
		exit.light_energy = 2.4
		exit.omni_range = 5.2
		add_child(exit)
		for i in 4:
			var p := Vector3(side * (4.1 + 3.6 * i), 0, -9.6)
			frame.box(p + Vector3.UP * 4, Vector3(0.32, 8, 0.42), STEEL)
			frame.box(p + Vector3.UP * 0.45, Vector3(0.65, 0.9, 0.65), Color("323447"))
			if i > 0:
				frame.beam(p, p + Vector3(-3.6 * side, 5.2, 0), 0.18, 0.22, STEEL)
				frame.beam(p, p + Vector3(0, 6, 8), 0.12, 0.17, STEEL)
		for j in 3:
			var p := Vector3(6.6 * side, 0, -6.5 + 4.5 * j)
			frame.box(p + Vector3.UP * 4, Vector3(0.35, 8, 0.5), STEEL)
			frame.box(p + Vector3.UP * 0.55, Vector3(0.68, 1.1, 0.84), RUBBER)
			for k in 3:
				frame.box(p + Vector3.UP * (0.32 + k * 0.27), Vector3(0.7, 0.12, 0.86), Color("b77922"))
	_solid(frame, 0.82)


func _cone() -> void:
	# La semelle carrée donne la lecture de trois quarts, même de loin.
	var base := G.new()
	var rubber := G.new()
	base.frame = Transform3D(Basis(Vector3.UP, TURN), Vector3.ZERO)
	rubber.frame = base.frame
	rubber.box(Vector3(0, 0.095, 0), Vector3(2.36, 0.19, 2.36), RUBBER, Basis.IDENTITY, 0.055)
	base.box(Vector3(0, 0.21, 0), Vector3(2.27, 0.09, 2.27), ORANGE, Basis.IDENTITY, 0.042)
	for i in 4:
		var rotation := Basis(Vector3.UP, i * PI / 2)
		var corner := rotation * Vector3(0.91, 0.256, 0.91)
		rubber.cylinder(corner, corner + Vector3.UP * 0.008, 0.07, Color("351e22"))
		base.torus(corner, Vector3.UP, 0.081, 0.016, Color("ec4804"), 16)
		for j in 3:
			var tab := rotation * Vector3((j - 1) * 0.59, 0.052, 1.177)
			rubber.box(tab, Vector3(0.26, 0.089, 0.02), Color("12121b"), rotation, 0.006)
	_solid(rubber, 0.8)

	base.cylinder(Vector3.UP * 0.254, Vector3.UP * 0.325, 1.022, ORANGE, SIDES, 0.985)
	base.torus(Vector3.UP * 0.32, Vector3.UP, 0.965, 0.038, Color("ed4408"), SIDES)
	var heights := [0.31, 0.99, 1.48, 1.96, 2.43, 3.06]
	for i in heights.size() - 1:
		var a: float = heights[i]
		var b: float = heights[i + 1]
		var color := ORANGE if i % 2 == 0 else STRIPE
		_band(base, a, b, 1.04 - 0.29 * a, 1.04 - 0.29 * b, color)
	base.tube(Vector3.UP * 3.05, Vector3.UP * 3.14, 0.162, 0.103, ORANGE, SIDES)
	base.torus(Vector3.UP * 3.135, Vector3.UP, 0.134, 0.026, ORANGE, SIDES)
	base.cylinder(Vector3.UP * 3.032, Vector3.UP * 3.055, 0.106, Color("451412"), SIDES)
	_solid(base, 0.4)


func _band(parts: G, bottom: float, top: float, r0: float, r1: float, color: Color) -> void:
	for i in SIDES:
		var a := Vector3.BACK.rotated(Vector3.UP, i * TAU / SIDES)
		var b := Vector3.BACK.rotated(Vector3.UP, (i + 1) * TAU / SIDES)
		parts.quad(a * r0 + Vector3.UP * bottom, b * r0 + Vector3.UP * bottom,
			b * r1 + Vector3.UP * top, a * r1 + Vector3.UP * top, color)


func _air() -> void:
	var shaft := ShaderMaterial.new()
	shaft.shader = preload("res://view/garage/faisceau.gdshader")
	shaft.set_shader_parameter("source", LIGHT)
	shaft.set_shader_parameter("slope", tan(deg_to_rad(OPENING)))
	var bounds := QuadMesh.new()
	bounds.size = Vector2(2, 2)
	var beam := _mesh(bounds, shaft)
	beam.extra_cull_margin = camera.far
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dust := ShaderMaterial.new()
	dust.shader = preload("res://view/garage/poussiere.gdshader")
	var batch := MultiMesh.new()
	batch.mesh = QuadMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.instance_count = 440
	var rng := RandomNumberGenerator.new()
	rng.seed = 4924
	for i in batch.instance_count:
		var height := rng.randf_range(0.1, 5.8)
		var radius := (LIGHT.y - height) * tan(deg_to_rad(OPENING)) * sqrt(rng.randf())
		var center := LIGHT * (height / LIGHT.y) + Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * radius
		var scale := rng.randf_range(0.009, 0.033)
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale), center))
		batch.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var motes := MultiMeshInstance3D.new()
	motes.multimesh = batch
	motes.material_override = dust
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(motes)
