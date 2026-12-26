extends Node3D
## Travée du hangar. Les zones de sélection sont projetées depuis les crochets.
signal swap_progress(fraction: float)

const Model := preload("res://assets/hangar.glb")
const Coach := preload("res://view/hangar/display_coach.gd")
const Models := preload("res://view/arcade_meshes.res")
const LIGHTS := [
	Vector3(-7.3, 5.03, -4.45), Vector3(-2.87, 5.09, .57),
	Vector3(2.32, 5.13, -.42), Vector3(7.22, 5.01, -3.68)
]
const KEY_COLORS := ["da3643", "168ea9", "ffa826", "7347a6", "e25f37", "198769", "386dc0", "db487d"]
const SWAP_SECONDS := .96

var camera := Camera3D.new()
var board: Node3D
var keys: Array[Node3D] = []
var coach: Coach
var _pending: Coach
var _elapsed := 0.0
var _inspection := 0.0
var _target := 0.0


func _ready() -> void:
	camera.position = Vector3(0, 4.2, 13.4)
	camera.rotation_degrees.x = -6.82
	camera.near = .12
	camera.far = 60.0
	add_child(camera)
	var depot := Model.instantiate()
	add_child(depot)
	for part: MeshInstance3D in depot.get_children():
		if part.name == &"Canopy" or part.name == &"Tiles":
			var shader := ShaderMaterial.new()
			shader.shader = preload("res://view/hangar/skylight.gdshader") if part.name == &"Canopy" \
				else preload("res://view/hangar/floor.gdshader")
			part.material_override = shader
		elif part.name == &"Bulbs":
			var bulb := StandardMaterial3D.new()
			bulb.emission_enabled = true
			bulb.emission = Color("ffcf74")
			bulb.emission_energy_multiplier = 3.4
			part.material_override = bulb
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_keys(depot)
	_lights()
	get_viewport().size_changed.connect(_resize)
	_resize()
	display(Models.get_meta("fleet")[0], Vector3i.ZERO, true)


func _keys(depot: Node3D) -> void:
	board = depot.get_node("Board")
	var template: Node3D = depot.get_node("Key")
	for piece in ["Fob", "Emblem", "Lock"]:
		depot.get_node(piece).reparent(template)
	for i in 8:
		var key := template.duplicate() as Node3D
		board.add_child(key)
		key.position = Vector3((i % 4 - 1.5) * .939, 1.328 - floori(i / 4.0) * 1.208, .283)
		key.rotation.z = deg_to_rad([6, -7, 4, -3, -6, 3, 7, -4][i])
		key.get_node("Fob").material_override = StandardMaterial3D.new()
		keys.append(key)
	template.free()


func set_key(slot: int, index: int, locked: bool, selected: bool) -> void:
	var key := keys[slot]
	key.visible = index >= 0
	if not key.visible:
		return
	key.get_node("Emblem").visible = not locked
	key.get_node("Lock").visible = locked
	var finish: StandardMaterial3D = key.get_node("Fob").material_override
	finish.albedo_color = Color("344159") if locked else Color(KEY_COLORS[index % KEY_COLORS.size()])
	finish.emission_enabled = selected
	finish.emission = Color("ffb22e")
	finish.emission_energy_multiplier = .58
	key.scale = Vector3.ONE * (1.07 if selected else 1.0)
	_redraw()


func _resize() -> void:
	var area := Vector2(get_viewport().size)
	if minf(area.x, area.y) <= 0:
		return
	camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(18.0)) * maxf(1., 1.73 / area.aspect())))


func _redraw() -> void:
	# UPDATE_ONCE reste la valeur lue après le dessin. La réaffecter pour
	# chaque modification quand les animations sont réduites.
	if get_viewport() is SubViewport and get_viewport().render_target_update_mode != SubViewport.UPDATE_ALWAYS:
		get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE


func display(spec: Dictionary, style: Vector3i, instant: bool) -> void:
	finish_motion()
	var next := Coach.new()
	next.mount(spec, style)
	if instant or not coach or coach.coach_id == spec.id:
		if coach:
			coach.free()
		coach = next
		add_child(coach)
		coach.place(0, _inspection)
		_redraw()
	else:
		_pending = next
		_pending.hide()
		add_child(_pending)
		_elapsed = 0.0
		set_process(true)


func inspect(enabled: bool, instant: bool) -> void:
	_target = 1.0 if enabled else 0.0
	if instant:
		finish_motion()
	else:
		set_process(true)


func finish_motion() -> void:
	if _pending:
		coach.free()
		coach = _pending
		_pending = null
		coach.show()
		swap_progress.emit(1.0)
	_inspection = _target
	if coach:
		coach.place(0, _inspection)
	set_process(false)
	_redraw()


func _process(delta: float) -> void:
	_inspection = move_toward(_inspection, _target, 3.5 * delta)
	if _pending:
		_elapsed += delta
		var t := minf(1.0, _elapsed / SWAP_SECONDS)
		swap_progress.emit(t)
		var half_width := camera.position.z * tan(deg_to_rad(camera.fov * .5)) * Vector2(get_viewport().size).aspect()
		var distance := 4.5 + half_width
		coach.place(distance * pow(minf(1.0, t * 1.85), 1.8))
		_pending.visible = t > .46
		_pending.place(-distance * pow(clampf((1.0 - t) * 1.85, 0, 1), 1.8))
		if t >= 1.0:
			finish_motion()
	else:
		coach.place(0, smoothstep(0, 1, _inspection))
		if _inspection == _target:
			set_process(false)


func _spot(source: Vector3, target: Vector3, color: Color, power: float, angle: float, shadows: bool) -> void:
	var spot := SpotLight3D.new()
	spot.position = source
	spot.light_color = color
	spot.light_energy = power
	spot.spot_angle = angle
	spot.spot_attenuation = 1.35
	spot.spot_range = 11
	spot.light_size = .22
	spot.shadow_enabled = shadows
	spot.shadow_bias = .22 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else .035
	add_child(spot)
	spot.look_at(target, Vector3.BACK)


func _lights() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("20213d")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8c91dd")
	env.ambient_light_energy = .5
	env.fog_enabled = true
	env.fog_light_color = Color("5e5390")
	env.fog_light_energy = .37
	env.fog_density = .017
	env.glow_enabled = true
	env.glow_intensity = .29
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 5.0
	env.ssao_enabled = RenderingServer.get_current_rendering_method() != "gl_compatibility"
	env.ssao_radius = .61
	env.ssao_intensity = 2.5
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var targets := [Vector3(-3.9, 1.1, -5.8), Vector3(-.6, .7, 1.7),
		Vector3(1.6, .2, -.8), board.position]
	for i in 4:
		var source: Vector3 = LIGHTS[i] + Vector3.DOWN * .18
		if i == 0:
			source += Vector3(2.4, .12, 1.94)
		elif i == 3:
			source += Vector3(-.29, .45, 2.24)
		_spot(source, targets[i], Color("ffb977"), [18, 19, 10, 10][i], 54, true)
		_air(LIGHTS[i])
	_spot(Vector3(1.4, 5.6, -3.6), Vector3(.36, 1.6, -5.7), Color("ffca83"), 10, 53, false)
	_spot(Vector3(3.9, 5.4, -5.1), Vector3(.25, 1.25, 1), Color("93baff"), 39, 54, true)
	_spot(Vector3(3.3, 4.7, 5.8), Vector3(.75, 1.48, .5), Color("fff0da"), 17, 39, false)
	_spot(Vector3(-3.8, 4.6, 6), Vector3(-.9, 1.1, 1), Color("ffdab0"), 13, 53, false)
	_spot(Vector3(4.3, 5.3, -1.6), Vector3(4.6, 0, -.2), Color("ffac60"), 13, 43, false)


func _air(source: Vector3) -> void:
	var volume := MeshInstance3D.new()
	var beam := QuadMesh.new()
	beam.size = Vector2(3.55, 5.38)
	volume.mesh = beam
	volume.position = source + Vector3.DOWN * 1.61
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://view/hangar/lamplight.gdshader")
	volume.material_override = glow
	volume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(volume)
	var dust := ShaderMaterial.new()
	dust.shader = preload("res://view/hangar/poussiere.gdshader")
	var batch := MultiMesh.new()
	batch.mesh = QuadMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.instance_count = 96
	var rng := RandomNumberGenerator.new()
	rng.seed = 4924 + int(source.x * 32)
	for i in batch.instance_count:
		var drop := rng.randf_range(.15, 4.5)
		var radius := (.24 + drop * .33) * sqrt(rng.randf())
		var pos := source + Vector3.DOWN * drop + Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * radius
		var width := rng.randf_range(.009, .029)
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * width), pos))
		batch.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var motes := MultiMeshInstance3D.new()
	motes.multimesh = batch
	motes.material_override = dust
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(motes)
