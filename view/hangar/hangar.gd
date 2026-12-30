extends Node3D
## Travée du hangar. Les zones de sélection sont projetées depuis les crochets.
signal swap_progress(fraction: float)
signal parked

const Model := preload("res://assets/hangar.glb")
const Coach := preload("res://view/hangar/display_coach.gd")
const Models := preload("res://view/arcade_meshes.res")
const Pendants := preload("res://view/pendants.gd")
const LIGHTS := [
	Vector3(-7.3, 5.03, -4.45), Vector3(-2.87, 5.09, .57),
	Vector3(2.32, 5.13, -.42), Vector3(7.22, 5.01, -3.68)
]
const KEY_COLORS := ["da3643", "168ea9", "ffa826", "7347a6", "e25f37", "198769", "386dc0", "db487d"]
# Le modèle possède deux rangées de quatre crochets. Les deux clés des
# victoires occupent ceux du centre, sous les quatre clés du départ.
const HOOKS := [0, 1, 2, 3, 5, 6]
const SWAP_SECONDS := 1.5
const INERTIA_SECONDS := 2.0
const MAX_INERTIA_SPEED := TAU
const LAUNCH := .075
const STOP := .82
const EYE := Vector3(0, 4.2, 13.4)
const PITCH := -7.6

var camera := Camera3D.new()
var stations := preload("res://view/hangar/stations.gd").new()
var board: Node3D
var keys: Array[Node3D] = []
var coach: Coach
var turntable: MeshInstance3D
var _lamps := Pendants.new()
var _pending: Coach
var _queued: Coach
var _elapsed := 0.0
var _manual := false
var _start_angle := 0.0
var _inertia_angle := 0.0
var _align_time := 0.0
var _inspection := 0.0
var _target := 0.0
var _accents := preload("res://view/hangar/swap_effects.gd").new()


func _ready() -> void:
	camera.position = EYE
	camera.rotation_degrees.x = PITCH
	camera.near = .12
	camera.far = 60.0
	add_child(camera)
	var depot := Model.instantiate()
	add_child(depot)
	turntable = depot.get_node("Turntable")
	for part: MeshInstance3D in depot.get_children():
		if part.name.begins_with("Etabli-") or part.name.begins_with("Servante-") or part.name == &"Oil":
			part.hide()
		if part.name == &"Canopy" or part.name == &"Tiles":
			var shader := ShaderMaterial.new()
			shader.shader = preload("res://view/hangar/skylight.gdshader") if part.name == &"Canopy" \
				else preload("res://view/hangar/floor.gdshader")
			part.material_override = shader
	add_child(stations)
	_keys(depot)
	_lights()
	_dust()
	add_child(_accents)
	get_viewport().size_changed.connect(_resize)
	_resize()
	display(Models.get_meta("fleet")[0], Vector3i.ZERO, true)


func _keys(depot: Node3D) -> void:
	board = depot.get_node("Board")
	var template: Node3D = depot.get_node("Key")
	for piece in ["Fob", "Emblem", "Lock"]:
		depot.get_node(piece).reparent(template)
	for i: int in HOOKS:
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


func can_turn(pixel: Vector2) -> bool:
	if _pending:
		return false
	var origin := camera.project_ray_origin(pixel)
	var ray := camera.project_ray_normal(pixel)
	var floor_hit = Plane(Vector3.UP, Coach.CENTER.y).intersects_ray(origin, ray)
	if floor_hit != null and Coach.CENTER.distance_to(floor_hit) <= Coach.TABLE_RADIUS:
		return true
	# Dans le repère du bus, la remorque fait partie du même gabarit au repos.
	var bounds := AABB(coach.dimensions * Vector3(-.5, 0, -.5), coach.dimensions)
	var local := coach.global_transform.affine_inverse()
	return bounds.intersects_ray(local * origin, local.basis * ray) != null


func turn_by(angle: float) -> void:
	if _pending:
		return
	_manual = true
	set_process(false)
	_park(wrapf(turntable.rotation.y + angle, -PI, PI))


func start_inertia(speed: float) -> void:
	if _pending or is_zero_approx(speed):
		return
	_start_angle = turntable.rotation.y
	var initial_speed := clampf(speed, -MAX_INERTIA_SPEED, MAX_INERTIA_SPEED)
	# À décélération constante, la vitesse moyenne vaut la moitié de la vitesse initiale.
	_inertia_angle = initial_speed * INERTIA_SECONDS * .5
	_elapsed = 0.0
	set_process(true)


func stop_inertia() -> void:
	if _inertia_angle != 0.0:
		_inertia_angle = 0.0
		set_process(false)


func _park(angle: float) -> void:
	turntable.rotation.y = angle
	coach.place(angle)
	parked.emit()
	_redraw()


func _present() -> void:
	_park(turntable.rotation.y if _manual else -.83 * smoothstep(0, 1, _inspection))


func display(spec: Dictionary, style: Vector3i, instant: bool) -> void:
	stop_inertia()
	if not instant and _pending and spec.id == _pending.coach_id:
		if _queued:
			_queued.free()
			_queued = null
		return
	var next := Coach.new()
	next.mount(spec, style)
	add_child(next)
	if instant or not coach or (not _pending and coach.coach_id == spec.id):
		if coach and coach.coach_id != spec.id:
			_manual = false
		finish_motion()
		if coach:
			coach.free()
		coach = next
		_present()
		return
	next.hide()
	if not _pending:
		_pending = next
		_elapsed = 0.0
		# La remise en ligne emprunte le chemin le plus court et fait partie des 1,5 s.
		_start_angle = wrapf(turntable.rotation.y, -PI, PI)
		_align_time = 0.0 if is_zero_approx(_start_angle) else minf(.36, .12 + absf(_start_angle) * .08)
		_manual = false
		_inspection = 0.0
		set_process(true)
	elif not _pending.visible:
		# La clé peut encore changer avant que le bus entre dans le cadre.
		_pending.free()
		_pending = next
	else:
		if _queued:
			_queued.free()
		_queued = next


func reset_view() -> void:
	_manual = false
	inspect(false, true)


func inspect(enabled: bool, instant: bool) -> void:
	_target = 1.0 if enabled else 0.0
	if instant:
		finish_motion()
	else:
		set_process(true)


func finish_motion() -> void:
	stop_inertia()
	_accents.hide()
	if _queued:
		_pending.free()
		_pending = _queued
		_queued = null
	if _pending:
		coach.free()
		coach = _pending
		_pending = null
		coach.show()
		_frame_swap(1.0)
	_inspection = _target
	if coach:
		_present()
	set_process(false)
	_redraw()


func _process(delta: float) -> void:
	advance_motion(delta)


func advance_motion(delta: float) -> void:
	if _inertia_angle != 0.0:
		_elapsed += delta
		var remaining := maxf(0.0, 1.0 - _elapsed / INERTIA_SECONDS)
		var progress := 1.0 - remaining * remaining
		_park(wrapf(_start_angle + _inertia_angle * progress, -PI, PI))
		if is_zero_approx(remaining):
			stop_inertia()
		return
	if not _pending:
		_inspection = move_toward(_inspection, _target, 3.5 * delta)
		_present()
		if _inspection == _target:
			set_process(false)
		return
	_elapsed += delta
	if _elapsed < _align_time:
		_park(_start_angle * (1.0 - smoothstep(0.0, _align_time, _elapsed)))
		return
	turntable.rotation.y = 0.0
	# Une même horloge pour la prise d'élan, le passage et le rebond à l'arrêt.
	# Arrondir l'ultime fraction de trame à cadence fixe (90 images à 60 Hz).
	var t := 1.0 if _elapsed >= SWAP_SECONDS - .000001 else (_elapsed - _align_time) / (SWAP_SECONDS - _align_time)
	_frame_swap(t)
	# Allonger seulement les portions rectilignes hors de la baie sur écran large.
	var extra := maxf(0.0, Vector2(get_viewport().size).aspect() - 1.8) * 5.0
	var outgoing := _travel(t - LAUNCH, .15) * 41.0
	var incoming := _travel(STOP - t, .14) * 35.0
	coach.visible = outgoing < 19.0
	if coach.visible:
		coach.drive(outgoing + extra * smoothstep(11, 19, outgoing), true)
		coach.spring(t, true)
	_pending.visible = t >= .27
	if _pending.visible:
		_pending.drive(incoming + extra * smoothstep(11, 16, incoming), false)
		_pending.spring(t, false)
	_accents.draw_swap(t, coach, _pending)
	if t >= 1.0:
		coach.free()
		coach = _pending
		_pending = _queued
		_queued = null
		_elapsed = maxf(0.0, _elapsed - SWAP_SECONDS)
		_align_time = 0.0
		coach.place()
		if not _pending and _target == 0.0:
			set_process(false)


func _frame_swap(t: float) -> void:
	# Reculer juste assez pour garder le train avant à l'image dans le virage.
	var wide := smoothstep(.05, .295, t) * (1.0 - smoothstep(.47, STOP, t))
	camera.position = EYE + Vector3.BACK * (4.0 * wide)
	camera.rotation_degrees.x = PITCH - 4.3 * wide
	swap_progress.emit(t)


static func _travel(phase: float, ramp: float) -> float:
	# Intégrale d'une accélération constante suivie d'une vitesse de croisière.
	var t := clampf(phase, 0, ramp)
	return .5 * t * t / ramp + maxf(0, phase - ramp)


func lamp_at(pixel: Vector2) -> int:
	return _lamps.pick(camera.project_ray_origin(pixel), camera.project_ray_normal(pixel))


func lamp_center(index: int) -> Vector3:
	return _lamps.mounts[index].global_position


func lamp_anchor(index: int) -> Vector3:
	return _lamps.anchor(index)


func kick_lamp(index: int, direction: float) -> void:
	_lamps.kick(index, direction)
	_lamps.set_process(true)


func reset_lamps() -> void:
	_lamps.reset()
	_redraw()


func advance_lamps(frames: int) -> void:
	_lamps.advance_hanging(frames)


func _spot(source: Vector3, target: Vector3, color: Color, power: float, angle: float, shadows: bool) -> SpotLight3D:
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
	return spot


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
	var centers: Array[Vector3] = []
	for rim: Vector3 in LIGHTS:
		centers.append(rim + Vector3.UP * Pendants.RIM_DROP)
	add_child(_lamps)
	_lamps.build(centers, 9.35)
	for i in LIGHTS.size():
		var source: Vector3 = LIGHTS[i] + Vector3.DOWN * .18
		if i == 0:
			source += Vector3(2.4, .12, 1.94)
		elif i == 3:
			source += Vector3(-.29, .45, 2.24)
		var spot := _spot(source, targets[i], Color("ffb977"), [18, 19, 10, 10][i], 54, true)
		spot.reparent(_lamps.mounts[i])
		_beam(_lamps.mounts[i])
	_spot(Vector3(1.4, 5.6, -3.6), Vector3(.36, 1.6, -5.7), Color("ffca83"), 10, 53, false)
	_spot(Vector3(3.9, 5.4, -5.1), Vector3(.25, 1.25, 1), Color("93baff"), 39, 54, true)
	_spot(Vector3(3.3, 4.7, 5.8), Vector3(.75, 1.48, .5), Color("fff0da"), 17, 39, false)
	_spot(Vector3(-3.8, 4.6, 6), Vector3(-.9, 1.1, 1), Color("ffdab0"), 13, 53, false)
	_spot(Vector3(4.3, 5.3, -1.6), Vector3(4.6, 0, -.2), Color("ffac60"), 13, 43, false)
	_spot(Vector3(2.5, 6.7, 10.1), Vector3(4, 1, 6), Color("ffd8ad"), 17, 58, false)


func _beam(mount: Node3D) -> void:
	var source := Vector3.DOWN * Pendants.RIM_DROP
	var volume := MeshInstance3D.new()
	var beam := QuadMesh.new()
	beam.size = Vector2(3.55, 5.38)
	volume.mesh = beam
	volume.position = source + Vector3.DOWN * 1.61
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://view/hangar/lamplight.gdshader")
	volume.material_override = glow
	volume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mount.add_child(volume)


func _dust() -> void:
	# Un seul nuage entre les suspensions, dans le repère fixe du hangar.
	var dust := ShaderMaterial.new()
	dust.shader = preload("res://view/hangar/poussiere.gdshader")
	var batch := MultiMesh.new()
	batch.mesh = QuadMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.instance_count = 192 * LIGHTS.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4924
	for i in batch.instance_count:
		var center: Vector3 = LIGHTS[i % LIGHTS.size()]
		var x := rng.randf_range(-2.6, 2.6)
		var drop := lerpf(.15, 4.5, pow(rng.randf(), 1.4))
		var pos := center + Vector3(x, -drop, rng.randf_range(-1.0, 1.0))
		var width := rng.randf_range(.009, .029)
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * width), pos))
		batch.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var motes := MultiMeshInstance3D.new()
	motes.multimesh = batch
	motes.material_override = dust
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(motes)
