extends Node3D
## Modèles articulés, caméra et éclairage de la scène arcade.
const MODELS := preload("res://view/arcade_meshes.res")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const Daylight := preload("res://view/daylight.gd")
const VehicleLights := preload("res://view/vehicle_lights.gd")
const EngineSmoke := preload("res://view/engine_smoke.gd")
const CoachMotion := preload("res://view/coach_motion.gd")
const RainbowTrail := preload("res://view/rainbow_trail.gd")
const HypnosisFX := preload("res://view/hypnosis_fx.gd")
const BalloonFX := preload("res://view/balloon_fx.gd")
const Precipitation := preload("res://view/precipitation.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const Whale := preload("res://view/giants/whale.gd")
const TerrainGrid := preload("res://view/biomes/terrain_grid.gd")
const Road := preload("res://arcade/road.gd")
const Run := preload("res://arcade/run.gd")
const AlienRide := preload("res://arcade/alien_ride.gd")
const GaragePadlock := preload("res://view/garage_padlock.gd")
const SnowplowBossView := preload("res://view/snowplow_boss_view.gd")
const SpellStack := preload("res://view/spell_stack.gd")
const GARAGE_SILHOUETTE := preload("res://view/garage_silhouette.gdshader")
const COACH_SHADOW := preload("res://view/coach_shadow.gdshader")
const UNLOCK_SECONDS := 1.50
const UNLOCK_REDUCED_SECONDS := 0.65
const UNLOCK_COLOR_START := 0.54
const HYPNOSIS_LIGHT_LAYER := 3
# Fraction maximale du mouvement de caméra par seconde de conduite.
const GIANT_SHOT_RATE := 0.32

var camera: Camera3D
var coach := Node3D.new()
var daylight: Daylight
var rain: Precipitation
var snowfall: Precipitation
var coach_id := ""
var model: Dictionary
var night := 0.0
var wheels: Array[Node3D] = []
var _treads: Array[PackedVector3Array] = []
var trailer_body: MeshInstance3D
var _hinge: Node3D
var _joints: Dictionary[String, Node3D] = {}
var _trailer_heading := 0.0
var _last_trailer_z := 0.0
var _trailer_sequence := -1
var lamps: Array[SpotLight3D] = []
var _cones: Array[MeshInstance3D] = []
var _beam := ShaderMaterial.new()
var _glass := ShaderMaterial.new()
var _bounce := ShaderMaterial.new()
var _rear_light: SpotLight3D
var paints: Dictionary = {}
var _decorative_paint: ShaderMaterial
var _exhaust := EngineSmoke.new(true)
var _skid := EngineSmoke.new()
var _rainbow := RainbowTrail.new()
var _hypnosis_fx := HypnosisFX.new()
var _balloon_fx := BalloonFX.new()
var _spell_stack := SpellStack.new()
var _garage_padlock: GaragePadlock
var _coach_parts: Array[MeshInstance3D] = []
var _shadow_casters: Array[MeshInstance3D] = []
var _shadow_paint := ShaderMaterial.new()
var _contact := preload("res://view/coach_contact.gd").new()
var _silhouette := ShaderMaterial.new()
var opacity := 1.0
var _requested := "alpin"
var _requested_locked := false
var _displayed_locked := false
var _displayed_alpha := 1.0
var _showroom := false
var _framed_run: Run
var _shot_sequence := -1
var _shot_time := 0.0
var _giant_shot := 0.0
var _whale_phase := -1.0
var _moth_shot := false
var _rabbit_shot := false
var _unlocking_coach := ""
var _unlock_progress := 0.0
var reduced_motion := false
var partner_view := false
var companion: Run

func _ready() -> void:
	_beam.shader = preload("res://view/headlight_air.gdshader")
	_bounce.shader = preload("res://view/coach_bounce.gdshader")
	_glass.shader = preload("res://view/cabin_glass.gdshader")
	add_child(coach)
	_hypnosis_fx.name = "HypnosisFX"
	# Le remontage du bus remplace les pièces visibles et conserve les effets.
	coach.add_child(_hypnosis_fx, false, Node.INTERNAL_MODE_BACK)
	_balloon_fx.name = "BalloonFX"
	coach.add_child(_balloon_fx, false, Node.INTERNAL_MODE_BACK)
	_spell_stack.name = "SpellStack"
	coach.add_child(_spell_stack, false, Node.INTERNAL_MODE_BACK)
	add_child(_exhaust)
	add_child(_skid)
	add_child(_rainbow)
	add_child(_contact)
	_shadow_paint.shader = COACH_SHADOW
	_shadow_paint.set_shader_parameter(&"shadow_map_size",
		float(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size")))
	_silhouette.shader = GARAGE_SILHOUETTE
	_mount(_requested)
	if not partner_view:
		daylight = Daylight.new()
		camera = Camera3D.new()
		rain = Precipitation.new()
		snowfall = Precipitation.new(true)
		_garage_padlock = GaragePadlock.new()
		add_child(daylight)
		add_child(camera)
		add_child(rain)
		add_child(snowfall)
		add_child(_garage_padlock)
		camera.current = true
		camera.near = 0.25
		camera.far = 1200
		get_viewport().size_changed.connect(_frame)

func add_start_previews(parent: Node3D, preview_camera: Camera3D, variants: Array[Material]) -> void:
	var sample := Run.new(false, false)
	sample.start(27)
	sample.store_spell("balloon")
	sample.release_spell()
	sample.time += 0.45
	var spells := SpellStack.new()
	parent.add_child(spells)
	spells.render_run(sample, true, model)
	var balloons := BalloonFX.new()
	parent.add_child(balloons)
	balloons.render_run(sample, false)
	var hypnosis := HypnosisFX.new()
	parent.add_child(hypnosis)
	hypnosis.set_active(true, sample.time, false)
	var weather := Precipitation.new()
	parent.add_child(weather)
	weather.sample(preview_camera, 0.0, 0.5, false)
	# Le fantôme change le mode de transparence de toute la carrosserie.
	PaintedMesh.preview_transparency(parent, paints.values(), BaseMaterial3D.TRANSPARENCY_ALPHA_HASH, variants, false)

func set_coach(id: String, locked := false) -> void:
	for spec: Dictionary in MODELS.get_meta("fleet"):
		if spec.id == id:
			if not _unlocking_coach.is_empty() and (id != _unlocking_coach or not locked):
				cancel_coach_unlock()
			_requested = id
			_requested_locked = locked
			if coach_id == id:
				_displayed_locked = locked
			if is_node_ready() and (not _showroom or reduced_motion) and coach_id != id:
				_mount(id)
			return

func start_coach_unlock(id: String) -> void:
	if _showroom and _displayed_locked and coach_id == id:
		_unlocking_coach = id
		_unlock_progress = 0.0

func advance_coach_unlock(delta: float) -> bool:
	if _unlocking_coach.is_empty() or _unlock_progress == 1.0:
		return false
	var duration := UNLOCK_REDUCED_SECONDS if reduced_motion else UNLOCK_SECONDS
	_unlock_progress = minf(1.0, _unlock_progress + delta / duration)
	return _unlock_progress == 1.0

func cancel_coach_unlock() -> void:
	_unlocking_coach = ""
	_unlock_progress = 0.0

func _mount(id: String) -> void:
	for child in coach.get_children():
		coach.remove_child(child)
		child.queue_free()
	wheels.clear()
	_treads.clear()
	_coach_parts.clear()
	_shadow_casters.clear()
	trailer_body = null
	_hinge = null
	_joints.clear()
	_rainbow.reset()
	_trailer_sequence = -1
	lamps.clear()
	_cones.clear()
	paints.clear()
	_decorative_paint = null
	for spec: Dictionary in MODELS.get_meta("fleet"):
		if spec.id == id:
			model = spec
			break
	coach_id = model.id
	_contact.mount(model)
	_displayed_locked = _requested_locked
	# Chaque lumière vise la caisse de son bus, y compris quand les deux bus se croisent.
	var body_layer := HYPNOSIS_LIGHT_LAYER + int(partner_view)
	_part(coach_id, coach, body_layer)
	_hypnosis_fx.set_light_mask(1 << (body_layer - 1))
	_hypnosis_fx.position = Vector3(0, model.height + 0.78, -float(model.headlamp[2]) + 0.72)
	_balloon_fx.position.y = minf(model.height, 3.50)
	if model.has("trailer"):
		_hinge = Node3D.new()
		_hinge.position.z = -float(model.jointZ)
		coach.add_child(_hinge)
		trailer_body = _part(model.trailer, _hinge)
		# Les deux caisses sont dessinées dans le même repère en ligne droite.
		trailer_body.position = -_hinge.position
	for key: String in model.get("joints", {}):
		var joint: Dictionary = model.joints[key]
		var pivot := Node3D.new()
		pivot.position = Vector3(joint.pivot[0], joint.pivot[1], -joint.pivot[2])
		coach.add_child(pivot)
		_joints[key] = pivot
		var part := _part(joint.key, pivot, body_layer)
		part.position = -pivot.position
	for axle: Dictionary in model.wheels:
		var parent := coach
		if trailer_body and axle.z < model.jointZ:
			parent = trailer_body
		var wheel := _part(axle.key, parent)
		wheel.position = Vector3(axle.x, axle.y, -axle.z)
		wheels.append(wheel)
		_treads.append(_tread_points(wheel.mesh, axle.radius))
	for side: int in [-1, 1]:
		var point := Vector3(side * model.headlamp[0], model.headlamp[1], -model.headlamp[2] - 0.09)
		# Feu gauche plus court, feu droit ouvert vers le bas-côté.
		var lamp := VehicleLights.headlight(point, 53.0 if side < 0 else 64.0, 24.0 if side < 0 else 29.0, 5.5)
		lamp.rotation_degrees.y = 1.0 if side < 0 else -5.0
		coach.add_child(lamp)
		lamps.append(lamp)
		lamp.light_color = Color("#ffc47b")
		var air := MeshInstance3D.new()
		var volume := BoxMesh.new()
		volume.size = Vector3(2.4, 2.4, 6.2)
		air.mesh = volume
		air.material_override = _beam
		air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		air.extra_cull_margin = 3.0
		lamp.add_child(air)
		_cones.append(air)
	_rear_light = SpotLight3D.new()
	_rear_light.light_color = Color("#ff3924")
	_rear_light.light_specular = 0.1
	_rear_light.spot_range = 4.5
	_rear_light.spot_angle = 52.0
	_rear_light.rotation_degrees = Vector3(-26.0, 180.0, 0.0)
	_rear_light.hide()
	(trailer_body if trailer_body else coach).add_child(_rear_light)
	_rear_light.position = Vector3(0, model.taillamp[1], -model.taillamp[2] + 0.27)

## Seuls les deux bords de la bande de roulement peuvent toucher le sol.
static func _tread_points(mesh: Mesh, radius: float) -> PackedVector3Array:
	var tread := PackedVector3Array()
	for surface in mesh.get_surface_count():
		for v: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
			if is_equal_approx(v.y * v.y + v.z * v.z, radius * radius) and not tread.has(v):
				tread.append(v)
	return tread

func _part(key: String, parent: Node3D, body_layer := 0) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	if body_layer > 0:
		part.set_layer_mask_value(body_layer, true)
	var mesh := MODELS.get_item_mesh(MODELS.find_item_by_name(key))
	part.mesh = PaintedMesh.standard(mesh)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in part.mesh.get_surface_count():
		var source: StandardMaterial3D = part.mesh.surface_get_material(i)
		if source.has_meta("decorative_light"):
			if not _decorative_paint:
				_decorative_paint = ShaderMaterial.new()
				_decorative_paint.shader = preload("res://view/coach_lights.gdshader")
			part.set_surface_override_material(i, _decorative_paint)
			continue
		if not paints.has(source):
			var paint: StandardMaterial3D = source.duplicate()
			# Préparer dès le premier dessin le matériau du fondu et du clignotement.
			paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
			var lens: int = source.get_meta("lens")
			if lens > 0:
				paint.emission_enabled = true
				paint.emission = Color("#ffd78a") if lens == 1 else Color("#ed4935")
				paint.emission_energy_multiplier = 0.0
			elif source.has_meta("glass_layer"):
				if source.get_meta("glass_layer") == 0:
					paint.next_pass = _glass
				paint.emission_enabled = true
				paint.emission_energy_multiplier = 0.0
			elif body_layer > 0 and source.detail_enabled:
				paint.next_pass = _bounce
			paints[source] = paint
		part.set_surface_override_material(i, paints[source])
	parent.add_child(part)
	_coach_parts.append(part)
	# Les maillages de la flotte ont des faces orientées dans les deux sens.
	var shadow := MeshInstance3D.new()
	shadow.mesh = mesh
	shadow.material_override = _shadow_paint
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shadow.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	shadow.extra_cull_margin = 3.6
	part.add_child(shadow)
	_shadow_casters.append(shadow)
	return part

# Ces deux mouvements dépendent des images précédentes, contrairement à la
# pose des roues et à la position du bus qui se déduisent directement de Run.
func motion_snapshot() -> Dictionary:
	return {"pan": _giant_shot, "trailer": _trailer_heading}

func restore_motion(run: Run, data: Variant) -> void:
	if not data is Dictionary or not data.get("pan") is float or not data.get("trailer") is float:
		return
	if _requested != coach_id:
		_mount(_requested)
	_framed_run = run
	_shot_sequence = run.sequence
	_shot_time = run.time
	_giant_shot = 0.0 if reduced_motion else data.pan
	_trailer_sequence = run.sequence
	_last_trailer_z = run.road_z
	_trailer_heading = data.trailer

func render_run(run, showroom := false, shared_light: Daylight = null, shared_camera: Camera3D = null) -> void:
	_showroom = showroom
	if not showroom and not _unlocking_coach.is_empty():
		cancel_coach_unlock()
	if showroom and not reduced_motion and not (_requested_locked or _displayed_locked):
		var fade_step := minf(get_physics_process_delta_time(), 0.1) / 0.2
		_displayed_alpha = move_toward(_displayed_alpha, 0.0 if coach_id != _requested else 1.0, fade_step)
		if _displayed_alpha <= 0 and coach_id != _requested:
			_mount(_requested)
	else:
		if _requested != coach_id:
			_mount(_requested)
		_displayed_alpha = 1.0
	var locked := showroom and _displayed_locked
	var unlocking := locked and coach_id == _unlocking_coach
	var masked := locked and (not unlocking or _unlock_progress <= UNLOCK_COLOR_START)
	for part in _coach_parts:
		var silhouette_applied := part.get_surface_override_material(0) == _silhouette
		if silhouette_applied == masked:
			continue
		for surface in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(surface)
			var paint: Material = _decorative_paint if source.has_meta("decorative_light") else paints[source]
			part.set_surface_override_material(surface, _silhouette if masked else paint)
	if partner_view:
		daylight = shared_light
		night = daylight.lamp_level if daylight else 0.0
	else:
		daylight.sample(run, reduced_motion, showroom)
		night = daylight.lamp_level
	var bonus: String = "" if showroom else run.active_bonus
	var ghost_opacity := 0.50 if bonus == "ghost" else 1.0
	var ride_phase: String = "" if showroom else run.alien_ride.get("phase", "")
	coach.visible = ride_phase != "carry"
	_hypnosis_fx.set_active(not showroom and coach.visible and not run.finished and run.health > 0.0
		and run.hypnosis_distance_remaining > 0.0, run.time, reduced_motion)
	opacity = _displayed_alpha * ghost_opacity if coach.visible else 0.0
	if ride_phase in ["lift", "drop"]:
		opacity *= 1.0 - smoothstep(0.75, 1.0, run.jump_height / AlienRide.CARRIED_HEIGHT)
	if run.rocket_grace > 0:
		var frequency := 0.5 if reduced_motion else 2.5
		opacity *= 1.0 - (0.32 if reduced_motion else 0.74) * pow(sin(PI * frequency * run.rocket_grace), 2)
	var transparency := BaseMaterial3D.TRANSPARENCY_ALPHA if bonus == "ghost" \
		else BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
	var casts_shadow := opacity > 0.0 and bonus != "ghost"
	for shadow in _shadow_casters:
		shadow.visible = casts_shadow
	var color_reveal := smoothstep(UNLOCK_COLOR_START, 0.97, _unlock_progress) if unlocking else 1.0
	var braking: bool = not showroom and run.braking
	var tail_energy := 2.0 if braking else 1.23 * night
	for source: StandardMaterial3D in paints:
		var paint: StandardMaterial3D = paints[source]
		if paint.transparency != transparency:
			paint.transparency = transparency
		var color := source.albedo_color
		var layer := int(source.get_meta("glass_layer", -1))
		if layer >= 0 and daylight:
			daylight.tint_window(paint, layer, opacity, color_reveal)
			continue
		if paint.emission_enabled and layer < 0:
			var front := int(source.get_meta("lens", 0)) == 1
			paint.emission_energy_multiplier = (1.45 * night if front else tail_energy) * opacity * color_reveal
		paint.albedo_color = Color(color.r * color_reveal, color.g * color_reveal, color.b * color_reveal, opacity)
	if _decorative_paint:
		var hue := fposmod(run.time * 0.12, 1.0) if model.get("animatedNeon", false) and not reduced_motion else 0.0
		CoachMotion.lights(_decorative_paint, coach_id, run, reduced_motion or masked)
		_decorative_paint.set_shader_parameter("hue_shift", hue)
		_decorative_paint.set_shader_parameter("opacity", opacity * color_reveal)
	var sheen := 0.0 if masked or bonus == "ghost" else opacity * color_reveal
	_glass.set_shader_parameter(&"opacity", sheen)
	_bounce.set_shader_parameter(&"opacity", sheen)
	if daylight:
		_glass.set_shader_parameter(&"reflection", daylight.glass_colors[1])
	_beam.set_shader_parameter(&"intensity", 0.0 if masked else night * opacity * color_reveal)
	for cone in _cones:
		cone.visible = not masked and night > 0.001
	for lamp in lamps:
		lamp.light_energy = 0.0 if masked else 5.6 * night * opacity * color_reveal
	_rear_light.light_energy = (1.9 if braking else 0.48) * night * opacity * color_reveal
	_rear_light.visible = not masked and _rear_light.light_energy > 0.01
	var on_road := _pose(run, bonus, not showroom and run.spring_ready)
	if not _joints.is_empty():
		var weather := maxf(daylight.storm, daylight.snowstorm) if daylight else 0.0
		CoachMotion.pose(coach_id, _joints, run, reduced_motion or masked, weather)
	if showroom or not coach.visible or run.finished or run.health <= 0.0:
		_spell_stack.hide()
		_balloon_fx.hide()
	else:
		var trailer_pose := _hinge.transform * trailer_body.transform if _hinge else Transform3D.IDENTITY
		_spell_stack.render_run(run, reduced_motion, model, trailer_pose)
		_balloon_fx.render_run(run, reduced_motion)
	if not partner_view:
		_update_giant_shot(run)
	_framed_run = run
	if not partner_view:
		var lock_exit := 0.77 if reduced_motion else 0.96
		_garage_padlock.visible = locked and (not unlocking or _unlock_progress < lock_exit)
		if _garage_padlock.visible:
			_garage_padlock.set_unlock_pose(_unlock_progress if unlocking else 0.0, reduced_motion)
		_frame()
	# Mesurer la levée avant que la courbure du paysage abaisse la caisse.
	var lift := 0.0 if on_road else maxf(run.jump_height, coach.position.y)
	var road_camera := shared_camera if partner_view else camera
	if road_camera and not showroom:
		Terrain.bend_rigid(coach, road_camera)
	if on_road:
		_ground_wheels(run, road_camera)
	_contact.visible = casts_shadow and run.phase != "crashing" and lift < 0.28
	if _contact.visible:
		_contact.sample(run, coach, trailer_body, wheels, opacity * (1.0 - smoothstep(0.0, 0.28, lift)))
	if run.dodging or _skid.visible:
		_skid.render_skid(run, wheels, model, reduced_motion or showroom)
	if coach_id in ["neon", "licorne"] and not reduced_motion and not masked and run.speed > 0.0 \
			and not run.finished and run.health > 0.0 and not run.alien_transport_active():
		_rainbow.render_run(run, coach.transform, -model.taillamp[2], opacity * color_reveal)
	elif _rainbow.visible:
		_rainbow.reset()
	if masked or (not showroom and run.alien_transport_active()):
		_exhaust.hide()
	elif model.has("exhausts") or _exhaust.visible:
		var exhaust_mount: Node3D = trailer_body if trailer_body else coach
		_exhaust.render_run(run, global_transform.affine_inverse() * exhaust_mount.global_transform,
			model, reduced_motion, _displayed_alpha * ghost_opacity)
	if not partner_view:
		rain.sample(camera, run.time, daylight.storm, reduced_motion)
		snowfall.sample(camera, run.time, daylight.snowstorm, reduced_motion)

func publish_reflections(road_paint: ShaderMaterial) -> void:
	var rear := _rear_light
	var point := rear.global_position
	var right := rear.global_basis.x * float(model.taillamp[0])
	road_paint.set_shader_parameter(&"tail_position", Vector4(point.x, point.y, point.z,
		minf(1.0, rear.light_energy * 2.0) if rear.is_visible_in_tree() else 0.0))
	road_paint.set_shader_parameter(&"tail_right", right)
	road_paint.set_shader_parameter(&"headlamp_offset", model.headlamp[0])

func driver_label_position() -> Vector3:
	if _framed_run.spin_axis != Vector3.ZERO or _framed_run.phase == "crashing":
		var center := coach.global_transform * (Vector3.UP * float(model.height) * 0.5)
		return center + Vector3.UP * (_vertical_extent() + 0.76)
	var height := float(model.height) + 0.76
	if _spell_stack.visible:
		# En plongée, le sort le plus en avant se projette au-dessus du toit.
		var front: Dictionary = model.spellSlots[0]
		height = front.y + 2.0 * front.radius + front.z + 0.76
	if _balloon_fx.visible:
		var elapsed := _framed_run.balloon_elapsed
		var lift := smoothstep(0.0, BalloonFX.INFLATION_SECONDS, elapsed) \
			* (1.0 - smoothstep(Run.BALLOON_BURST_AT, Run.BALLOON_BURST_AT + BalloonFX.BURST_SECONDS, elapsed))
		height = lerpf(height, _balloon_fx.position.y + 3.96, lift)
	return coach.global_position + Vector3.UP * height


func _pose(run: Run, bonus: String, spring_ready: bool) -> bool:
	var d: float = run.road_z
	var angle := atan(Road.road_slope(d))
	var x: float = Road.road_x(d) + run.lane_x * Road.LANE_WIDTH
	var bounce := minf(1, run.speed / 70.0)
	var up := sin(d * 1.05) * bounce * 0.018
	if not run.flat:
		up += cos(d * 0.73) * bounce * 0.008
	var roll := run.steer * 0.072
	if run.dodging:
		roll = 0.0 if reduced_motion else run.steer * 0.11
	if run.flat:
		roll += 0.044 + sin(d * 1.6) * 0.013
	if run.hit > 0.0:
		roll += sin(run.time * 26) * 0.035 * bounce
	if not _showroom and not reduced_motion and run.phase == "driving" and not run.finished \
			and run.jump_height == 0.0 and not run.alien_transport_active():
		var contact := run.shoulder_contact
		var partner: Run = run.teammate()
		if partner != null and partner.phase == "driving" and partner.health > 0.0 \
				and not partner.finished and not partner.alien_transport_active():
			contact = maxf(contact, partner.shoulder_contact * 0.55)
		var vibration := bounce * minf(1.0, sqrt(contact * 2.0))
		var t := run.time + 0.037 * run.player_index
		up += (0.5 + 0.5 * sin(TAU * 11.0 * t)) * 0.085 * vibration
		roll += sin(TAU * 8.0 * t) * 0.018 * vibration
	var pitch := 0.032 * sin(run.stop_progress * PI * 1.28) * (1 - float(run.stop_progress))
	var damped := bonus == "shock_absorber" and not spring_ready and run.jump_scale != Run.SPRING_JUMP_SCALE
	var height_scale := 0.66 if damped else 1.0
	var on_road := run.jump_height == 0.0 and run.phase != "crashing"
	var flight := run.balloon_elapsed
	if flight >= 0.0:
		up += run.jump_height
		if not reduced_motion:
			var lift := smoothstep(0.0, Run.BALLOON_TRANSITION_SECONDS, flight)
			var fall := smoothstep(Run.BALLOON_BURST_AT, Run.BALLOON_TOUCHDOWN, flight)
			var sway := lift * (1.0 - fall)
			pitch -= 0.11 * sin(PI * lift) + 0.035 * sway * sin(flight * 3.5)
			roll += 0.055 * sway * sin(flight * 4.1)
			pitch += 0.14 * sin(PI * fall)
			var impact := smoothstep(0.0, 0.10, absf(flight - Run.BALLOON_TOUCHDOWN))
			height_scale *= 0.78 + 0.22 * impact
	elif run.jump_height > 0:
		up += run.jump_height
		var jump_pitch := atan(0.9 / 5.2) * (1.0 - run.jump_progress) + 0.21 * sin(TAU * run.jump_progress)
		pitch -= jump_pitch * minf(run.jump_scale, 1.0)
	elif bonus != "ghost":
		for obj: Dictionary in run.objects:
			if obj.type != "ramp" or obj.passed or absf(obj.z) > 5.15:
				continue
			var z: float = d + obj.z
			var tangent := atan(Road.road_slope(z))
			var dx: float = x - Road.road_x(z) - obj.lane * Road.LANE_WIDTH
			var along: float = dx * sin(tangent) - obj.z * cos(tangent)
			var half_width := Run.ramp_half_width(int(obj.get("lane_count", 1)))
			if along > 0 or absf(dx * cos(tangent) + obj.z * sin(tangent)) > half_width:
				continue
			var slope := (Run.SHOCK_JUMP_SCALE if damped else 1.0) * 0.9 / 5.2
			var front := maxf(0, along + 1.55 + 2.6) * slope
			var rear := maxf(0, along - 1.55 + 2.6) * slope
			up += (front + rear) * 0.5
			pitch -= atan((front - rear) / 3.1)
			on_road = on_road and front == 0.0
			break
	if spring_ready and not reduced_motion and run.phase == "driving" and run.jump_height == 0.0 and flight < 0.0:
		var cycle := fposmod(run.time * 1.8, 1.0)
		var hop := sin(PI * cycle)
		up += 0.24 * hop * hop * bounce
		height_scale += 0.07 * sin(TAU * cycle) * bounce
		on_road = on_road and hop * bounce == 0.0
	coach.position = Vector3(x, up, 0)
	coach.scale = Vector3.ONE
	coach.rotation = Vector3(-pitch, -(angle + run.heading), roll)
	if run.phase == "crashing":
		_pose_crash(run)
	else:
		if run.spin_axis != Vector3.ZERO:
			var center := Vector3.UP * float(model.height) * 0.5
			var pivot := coach.transform * center
			coach.basis *= _spin_rotation(run)
			# Le nez et le porte-à-faux doivent passer au-dessus de la chaussée,
			# même quand le bus est à la verticale en fin de saut.
			pivot.y = maxf(pivot.y, _vertical_extent())
			coach.position = pivot - coach.basis * center
		coach.scale.y = height_scale
	if _hinge:
		_pose_trailer(run)
	for i in wheels.size():
		var axle: Dictionary = model.wheels[i]
		var steer: float = run.steer * 0.28 / (1 + absf(run.speed) / 72) if axle.front else 0.0
		wheels[i].position.y = axle.y
		wheels[i].rotation = Vector3(-fmod(d / float(axle.radius), TAU), -steer, 0)
	return on_road

func _spin_rotation(run: Run) -> Basis:
	var angle := 0.10 * sin(run.spin_angle * 0.5) if reduced_motion else run.spin_angle
	return Basis(run.spin_axis, angle)

func _vertical_extent() -> float:
	var size := Vector3(model.width, model.height, model.length)
	return 0.5 * coach.basis.transposed().y.abs().dot(size)

func _ground_wheels(run: Run, road_camera: Camera3D) -> void:
	# La suspension laisse la caisse osciller sans soulever les pneus, remorque comprise.
	for i in wheels.size():
		var wheel := wheels[i]
		var center := wheel.global_position
		var z := run.road_z + global_position.z - center.z
		var ground := TerrainGrid.road_height(center.x - Road.road_x(z), z, run)
		var normal := Vector3.UP
		if road_camera:
			ground += Terrain.ground_bend(center, road_camera)
			normal -= Terrain.ground_bend_gradient(center, road_camera)
		# La distance à la facette basse varie avec la rotation et le roulis.
		var local_up := wheel.global_basis.transposed() * normal
		var reach := 0.0
		for point in _treads[i]:
			reach = maxf(reach, -point.dot(local_up))
		wheel.position.y += (ground + reach - center.y) / coach.global_basis.y.dot(normal)

func _pose_trailer(run: Run) -> void:
	var travel := run.road_z - _last_trailer_z
	if _showroom or run != _framed_run or run.sequence != _trailer_sequence or travel < 0.0:
		_trailer_heading = run.world_heading
	else:
		# L'essieu arrière rejoint le cap de la caisse avant à mesure qu'il roule.
		var drawbar := float(model.jointZ) - float(model.wheels[0].z)
		_trailer_heading = lerp_angle(_trailer_heading, run.world_heading, 1.0 - exp(-travel / drawbar))
	_hinge.rotation.y = clampf(angle_difference(_trailer_heading, run.world_heading), -0.30, 0.30)
	_last_trailer_z = run.road_z
	_trailer_sequence = run.sequence

func _pose_crash(run: Run) -> void:
	var t := run.crash_progress
	var launch := clampf((t - 0.04) / (Run.CRASH_TOUCHDOWN - 0.04), 0, 1)
	var hop := clampf((t - Run.CRASH_TOUCHDOWN) / 0.19, 0, 1)
	var skip := clampf((t - Run.CRASH_TOUCHDOWN - 0.19) / 0.105, 0, 1)
	var flight := 4.0 * launch * (1.0 - launch)
	var hop_arc := 4.0 * hop * (1.0 - hop)
	var skip_arc := 4.0 * skip * (1.0 - skip)
	var slide := 1.0 - pow(1.0 - launch, 1.45)
	var side := run.crash_side
	var road_frame := Basis(Vector3.UP, -atan(Road.road_slope(run.road_z)))
	var entry := run.crash_entry_height * (1.0 - launch)
	if reduced_motion:
		coach.position += road_frame * Vector3(side * slide * 0.65, entry + 0.50 * flight, slide)
		coach.rotate_object_local(Vector3.BACK, side * 0.08 * flight)
		if run.spin_axis != Vector3.ZERO:
			coach.basis *= _spin_rotation(run)
		return

	# Le car décrit un tonneau autour du milieu de la caisse, puis ricoche sur ses roues.
	var travel := 12.0 * slide + 1.8 * hop + 0.55 * skip
	var lift := entry + 7.25 * flight + 1.45 * hop_arc + 0.42 * skip_arc
	var drift := side * (3.8 * slide + 0.65 * hop + 0.20 * skip)
	var belly := Vector3.UP * float(model.height) * 0.48
	var pivot := coach.transform * belly + road_frame * Vector3(drift, lift, -travel)
	var yaw := side * (0.55 * slide + 0.16 * hop)
	var nose := 0.46 * sin(TAU * launch) + 0.16 * sin(TAU * hop)
	var bank := side * (TAU * smoothstep(0, 1, launch) - 0.22 * hop_arc + 0.08 * skip_arc)
	if run.spin_axis != Vector3.ZERO:
		coach.basis *= _spin_rotation(run)
	coach.basis *= Basis.from_euler(Vector3(nose, yaw, bank))
	if run.spin_axis != Vector3.ZERO:
		pivot.y = maxf(pivot.y, _vertical_extent())
	coach.position = pivot - coach.basis * belly
	var squash := sin(PI * clampf(t / 0.045, 0, 1)) * 0.14
	squash += sin(PI * clampf((t - Run.CRASH_TOUCHDOWN) / 0.055, 0, 1)) * 0.19
	coach.scale_object_local(Vector3(1.0 + squash * 0.38, 1.0 - squash, 1.0 + squash * 0.38))

## Le cadrage accompagne la chute des deux pilotes sans suivre le rebond.
static func _balloon_framing(run: Run) -> float:
	var elapsed := run.balloon_elapsed
	return smoothstep(0.0, Run.BALLOON_TRANSITION_SECONDS, elapsed) \
		* (1.0 - smoothstep(Run.BALLOON_BURST_AT, Run.BALLOON_SECONDS, elapsed))


func _update_giant_shot(run: Run) -> void:
	var target := 0.0
	# Un changement d’option pendant la pause ne doit pas relancer
	# le panoramique latéral à la reprise.
	if reduced_motion and (_whale_phase >= 0.0 or _moth_shot or _rabbit_shot):
		_giant_shot = 0.0
	_whale_phase = -1.0
	_moth_shot = false
	_rabbit_shot = false
	var marker := run.road_lap()
	var giant := run.giant_for_lap(marker)
	if not _showroom and not reduced_motion and not giant.is_empty():
		var ahead := Run.Giants.center_metres(marker) - Road.metres_at_z(run.course_z())
		var approach := 1.0 - smoothstep(44.0, 204.0, ahead)
		_rabbit_shot = giant.id == "rabbit"
		if giant.id == "whale":
			_whale_phase = clampf(Whale.phase(ahead), 0.0, 1.0)
		if _whale_phase >= 0.0 or _rabbit_shot:
			approach = 1.0 - smoothstep(85.0, 225.0, ahead)
		if giant.id == "moth":
			_moth_shot = true
			approach = 1.0 - smoothstep(45.0, 219.0, ahead)
		var departure := smoothstep(-110.0, 0.0, ahead)
		target = giant.side * approach * departure
	# Le jeu peut redessiner plusieurs fois le même instant. La vitesse du
	# turbo ou de la fusée ne raccourcit jamais la durée de la transition.
	if run != _framed_run or run.sequence != _shot_sequence or run.time < _shot_time:
		_giant_shot = target
	else:
		_giant_shot = move_toward(_giant_shot, target, GIANT_SHOT_RATE * (run.time - _shot_time))
	_shot_sequence = run.sequence
	_shot_time = run.time


func _frame() -> void:
	var run := _framed_run
	if not run:
		return
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var wide_road := companion != null
	var surfing := run.boss != null and run.boss.id == "surfer"
	var framing_z := run.course_z() if wide_road and not _showroom else run.road_z
	if wide_road and not _showroom and not surfing and run.health > 0.0 and companion.health > 0.0 \
			and not run.finished and not companion.finished \
			and not run.alien_transport_active() and not companion.alien_transport_active():
		var taxi_finale := run.phase == "boss_outro" and run.boss.id == "nyc_taxi" \
			and companion.phase in ["driving", "boss_outro"]
		if taxi_finale or (run.phase not in Run.CINEMATIC_PHASES and companion.phase not in Run.CINEMATIC_PHASES):
			# Le taxi garde le même repère des deux bus de part et d'autre du plan de fin.
			framing_z = minf(run.road_z, companion.road_z)
	var tangent := atan(Road.road_slope(framing_z))
	var center := Road.road_x(framing_z)
	var forward := Vector3(sin(tangent), 0, -cos(tangent))
	if _showroom:
		var right := Vector3(cos(tangent), 0, sin(tangent))
		var pivot := coach.position + Vector3.UP * (float(model.height) * 0.4)
		camera.position = pivot - forward * 8.6 + right * 5.75 + Vector3.UP * 3.8
		var sight := camera.position.direction_to(pivot).rotated(Vector3.UP, 0.25)
		# Conserver au moins 90° de champ horizontal pour que le bus reste à côté du menu.
		camera.fov = maxf(61.0, rad_to_deg(2 * atan2(1.0, aspect)))
		camera.look_at(camera.position + sight + Vector3.UP * 0.045)
		daylight.align_ground_horizon(camera)
		if _garage_padlock.visible:
			_garage_padlock.frame(coach.global_position + Vector3.UP * (float(model.height) * 0.48), camera)
		return
	if run.scenic:
		_frame_scenic(run, forward, center, aspect)
		return
	var placement_aspect := 1.24 if wide_road else 1.02
	var field := 1.0 / 1.55
	var shore_framing := 0.0
	if surfing:
		# Cadrer tout le trajet au large sans suivre chaque aller-retour de Brice.
		shore_framing = smoothstep(0.0, 0.55, run.boss.entrance_progress) \
			* (1.0 - smoothstep(0.82, 1.0, run.boss.exit_progress))
		var shore_aspect := 2.12 if wide_road else 1.86
		field *= lerpf(1.0, maxf(1.0, shore_aspect / maxf(aspect, placement_aspect)), shore_framing)
	camera.fov = rad_to_deg(2 * atan(field))
	# Garder toute la zone de placement dans le cadre, même en portrait.
	var scale_factor := maxf(1.0, placement_aspect / aspect)
	if wide_road:
		scale_factor *= 1.10
	var balloon := _balloon_framing(run)
	var air := maxf(0, run.jump_height - 0.45) if run.balloon_elapsed < 0.0 else 0.0
	var rocket: float = run.rocket_remaining
	if wide_road:
		balloon = maxf(balloon, _balloon_framing(companion))
		rocket = maxf(rocket, companion.rocket_remaining)
		if companion.balloon_elapsed < 0.0 and not companion.alien_transport_active():
			air = maxf(air, companion.jump_height - 0.45)
	air = maxf(air, balloon * (Run.BALLOON_HEIGHT - 0.45))
	var pull := clampf(minf((400 - rocket) / 18, rocket / 28), 0, 1)
	var exhaust := (4.65 + 0.42 * maxf(0, model.length - 5) + clampf(4.8 * (aspect - 1.7), 0, 3.2)) * smoothstep(0, 1, pull)
	var boss_framing := 0.0
	if run.boss != null and run.boss.id == "alien":
		boss_framing = smoothstep(0.30, 0.94, run.boss.entrance_progress) \
			* (1.0 - smoothstep(0.82, 1.0, run.boss.exit_progress))
		boss_framing *= 1.0 - balloon
	var ride: Dictionary = run.alien_ride
	var ride_framing := 0.0 if ride.is_empty() else 1.0 - smoothstep(13.0, 26.0, float(ride.height))
	# Laisser de la place sous le bus pour les cœurs lorsque la caméra vise la soucoupe.
	var back := (13.3 + 0.60 * boss_framing + 3.4 * ride_framing) * scale_factor + air * 0.24 + exhaust
	var height := lerpf(12.9, 8.5, boss_framing) * scale_factor + air * 0.27
	# Au-dessus du vol en ballon, accompagner le ressort. À très grande hauteur,
	# passer en plongée pour garder le bus au sol visible sans trop reculer.
	var high_jump := maxf(0.0, air - Run.BALLOON_HEIGHT) if ride.is_empty() else 0.0
	var ridge := atan((1.0 - 2.0 / 6.0) / 1.55)
	# Dégager la verrière sous la jauge de vie du boss et pendant le transport.
	var chase_pitch := ridge + atan2(height - 2, 115) - 0.22 * maxf(boss_framing, ride_framing)
	if high_jump > 0.0:
		var dive := smoothstep(0.0, 68.0, high_jump)
		height += high_jump * 0.73 + 21.0 * dive
		back += high_jump * (0.50 if wide_road else 0.14)
		back = lerpf(back, 17.0 * scale_factor, dive)
		if wide_road:
			# Viser entre le dessus du car en vol à la butée avant et le
			# pare-choc au sol à la butée arrière, quel que soit le lanceur.
			var top := atan2(height - air - 5.0, back + Run.MAX_DEPTH_OFFSET + 4.0)
			var bottom := atan2(height, back - 4.0)
			chase_pitch = lerpf(chase_pitch, (top + bottom) * 0.5, smoothstep(0.0, 18.0, high_jump))
		else:
			chase_pitch = lerpf(chase_pitch, deg_to_rad(59.0), dive)
	var aim_lane := run.lane_x
	var dock_offset := 0.0
	if wide_road and not companion.finished:
		aim_lane = 0.5 * (aim_lane + companion.lane_x)
		dock_offset = 0.22 * aim_lane * Road.LANE_WIDTH
	dock_offset = lerpf(dock_offset, 1.85 if wide_road else 2.65, shore_framing)
	if aspect < 1.15 and run.phase in ["pulling_in", "boarding", "pulling_out"]:
		# En portrait, garder le quai et la porte dans le cadre pendant la manœuvre.
		var dock := 1.0 - smoothstep(5.0, 38.0, absf(run.road_z - Road.stop_z(run.road_lap())))
		var at_curb := smoothstep(0.75, float(run.stop_lane), run.lane_x * run.stop_side(run.road_lap()))
		var narrow := 1.0 - smoothstep(0.65, 1.15, aspect)
		dock_offset = run.lane_x * Road.LANE_WIDTH * dock * at_curb * narrow
	var t: float = run.intro_progress
	var sweep := t*t*t*(t*(6*t - 15) + 10)
	var angle := tangent + (PI - 0.39) * (1 - sweep)
	var minimum := 4.65 + maxf(0, model.height - 3.36) * 0.65
	var front := maxf(minimum, 1.38 + 2.9 / aspect)
	if wide_road:
		front = maxf(front, 12.0 * scale_factor)
	var radius := lerpf(front, back, sweep)
	var offset := lerpf(aim_lane * Road.LANE_WIDTH, dock_offset, sweep)
	var pivot := Vector3(center + offset, 0, run.road_z - framing_z)
	pivot += forward * float(model.headlamp[2]) * 0.51 * (1 - sweep)
	var pitch := lerpf(ridge - 0.06 + atan((front - minimum) / 32.0), chase_pitch, sweep)
	var aim := lerpf(1.52, height - tan(chase_pitch) * back, sweep * sweep)
	var facing := Vector3(sin(angle), 0, -cos(angle))
	camera.position = pivot - facing * radius + Vector3.UP * (aim + tan(pitch) * radius)
	if daylight.sandstorm > 0.0 and not reduced_motion and not run.boss:
		# Entrer dans l’œil du cyclone en gardant le bus au même niveau dans le cadre.
		var drop := daylight.sandstorm * (1.0 - smoothstep(0.0, 6.0, air)) * (1.0 - absf(_giant_shot))
		camera.position.y -= 2.45 * drop
		pitch -= 0.105 * drop
	if _giant_shot != 0.0:
		# Stabiliser le panorama dans les virages. Le bus reste dans le tiers
		# opposé au géant et le cadrage conserve le débattement des deux bus.
		var amount := absf(_giant_shot) * (1.0 - smoothstep(0.0, 7.0, high_jump))
		var side := signf(_giant_shot)
		var panorama := pivot + Vector3(-side * 7.0, height + 5.2, back + 25.0)
		var pan := lerpf(0.39, 0.51, smoothstep(0.6, 1.5, aspect))
		var elevation := 0.13
		if _rabbit_shot:
			# Conserver la chaussée sous les oreilles et dégager le haut du ciel.
			pan = lerpf(0.55, 0.51 if wide_road else 0.45, smoothstep(1.35, 1.77, aspect))
			panorama.z += 4.5
			elevation = 0.065
			# La fusée peut arriver à hauteur du talus avant la fin du recul.
			field *= (1.0 + 0.75 * (1.0 - amount)) * maxf(1.0, 1.58 / maxf(aspect, 1.08))
		if _whale_phase >= 0.0:
			# Balayer de gauche à droite sans changer le signe du recul.
			var follow := smoothstep(0.17, 0.9, _whale_phase)
			var crest := pow(sin(PI * _whale_phase), 2.0)
			pan = lerpf(0.40, -0.58, follow)
			panorama = pivot + Vector3(6.0 - 14.0 * follow, height + 2.0, back + 25.0)
			elevation = 0.22 - 0.26 * crest
			# Si la fusée devance le recul, élargir le champ au sommet
			# plutôt que d’accélérer le déplacement de la caméra.
			field *= 1.0 + 1.5 * (1.0 - amount) * crest
			field *= maxf(1.0, 1.45 / maxf(aspect, 1.08))
		if _moth_shot:
			# En ville, suivre aussi le virage derrière les bus pour ne pas
			# reculer dans les immeubles du trottoir opposé.
			panorama.x = Road.road_x(run.road_z - panorama.z) - 5.5
			panorama.y = height + 2.3
			pan = atan2(pivot.x - panorama.x, panorama.z - pivot.z) + 0.29
			elevation = 0.02
			# Quand la fusée devance le recul, dégager les antennes du HUD.
			field *= 1.0 + 0.92 * (1.0 - amount)
		camera.position = camera.position.lerp(panorama, amount)
		camera.fov = lerpf(camera.fov, rad_to_deg(2 * atan(field * maxf(1.0, 1.08 / aspect))), amount)
		var bearing := lerpf(angle, side * pan, amount)
		facing = Vector3(sin(bearing), 0.0, -cos(bearing))
		var lift := 1.0 - pow(1.0 - amount, 3.0) if (_whale_phase >= 0.0 or _rabbit_shot) else amount
		pitch = lerpf(pitch, elevation, lift)
	camera.look_at(camera.position + facing - Vector3.UP * tan(pitch))
	if run.phase == "crashing" and not reduced_motion:
		var blend := smoothstep(0, 0.28, run.crash_progress)
		var belly := coach.transform * (Vector3.UP * float(model.height) * 0.48)
		var right := forward.cross(Vector3.UP)
		var eye := belly - forward * (14.0 * scale_factor) - right * run.crash_side * 4.8
		eye.y = 8.8 * scale_factor + belly.y * 0.32
		camera.position = camera.position.lerp(eye, blend)
		var sight := Basis.looking_at(camera.position.direction_to(belly))
		camera.quaternion = camera.quaternion.slerp(sight.get_rotation_quaternion(), blend)
	elif run.phase == "boss_outro" and run.boss.outro_focus != Vector3.ZERO:
		_frame_boss_outro(run, facing)
	daylight.align_ground_horizon(camera)


func _frame_scenic(run: Run, forward: Vector3, center: float, aspect: float) -> void:
	var right := forward.cross(Vector3.UP)
	var portrait_scale := maxf(1.0, 1.04 / aspect)
	var bus_offset := lerpf(float(run.lanes.back()), run.lane_x, 0.4) * Road.LANE_WIDTH
	var back := (13.8 + maxf(0.0, float(model.length) - 6.0) * 0.35) * portrait_scale
	var height := 6.5 + float(model.height) * 0.25
	camera.fov = 63.0
	camera.position = Vector3(center + bus_offset, height, 0.0) - forward * back + right * 3.6
	camera.look_at(camera.position + forward - Vector3.UP * 0.14)
	daylight.align_ground_horizon(camera)


func _frame_boss_outro(run: Run, facing: Vector3) -> void:
	if run.boss is Run.Spider and not reduced_motion:
		_frame_spider_outro(run, facing)
		return
	if run.boss is Run.Michu:
		_frame_michu_outro(run)
		return
	if run.boss.id == "snowplow":
		_frame_snowplow_outro(run, facing)
		return
	if run.boss is Run.Gwen:
		_frame_gwen_outro(run)
		return
	if run.boss.id == "surfer":
		var progress := run.boss.exit_progress
		var amount := smoothstep(0.0, 0.34, progress) * (1.0 - smoothstep(0.82, 1.0, progress))
		var target := run.boss.outro_focus
		target.z = run.road_z - target.z
		target.y -= 2.1 * smoothstep(0.40, 0.87, progress)
		if not reduced_motion:
			var closeup := target + Vector3(-3.5, 6.5, 9.0)
			camera.position = camera.position.lerp(closeup, 0.64 * amount)
		target.y += Terrain.ground_bend(target, camera)
		var aim := Basis.looking_at(camera.position.direction_to(target))
		camera.quaternion = camera.quaternion.slerp(aim.get_rotation_quaternion(),
			amount * (0.40 if reduced_motion else 0.94))
		return
	if run.boss.id == "nyc_taxi":
		var progress := run.boss.exit_progress
		var amount := smoothstep(0.0, 0.24, progress) * (1.0 - smoothstep(0.68, 1.0, progress))
		var target := run.boss.outro_focus
		target.z = run.road_z - target.z
		if not reduced_motion:
			camera.position += amount * (Vector3.UP * 0.80 - facing * 3.2)
		target.y += Terrain.ground_bend(target, camera)
		var aim := Basis.looking_at(camera.position.direction_to(target))
		camera.quaternion = camera.quaternion.slerp(aim.get_rotation_quaternion(),
			amount * (0.32 if reduced_motion else 0.77))
		return
	var progress := run.boss.exit_progress
	var alien := run.boss.id == "alien"
	var blend := smoothstep(0.0, 0.20 if alien else 0.30, progress) \
		* (1.0 - smoothstep(0.82 if alien else 0.72, 1.0, progress))
	var focus := run.boss.outro_focus
	focus.z = run.road_z - focus.z
	focus.y += Terrain.ground_bend(focus, camera)
	if not reduced_motion:
		var pullback := 8.5 if alien else 3.5
		camera.position += blend * (Vector3.UP * (0.7 if alien else 1.3) - facing * pullback)
	var aim := Basis.looking_at(camera.position.direction_to(focus))
	camera.quaternion = camera.quaternion.slerp(aim.get_rotation_quaternion(), blend * (0.58 if alien else 0.68))


func _frame_spider_outro(run: Run, facing: Vector3) -> void:
	var boss := run.boss as Run.Spider
	var progress := boss.exit_progress
	var amount := smoothstep(0.0, 0.33, progress) * (1.0 - smoothstep(0.80, 1.0, progress))
	var blast := smoothstep(Run.Spider.EXPLODE_AT - 0.22, Run.Spider.EXPLODE_AT + 0.52,
		progress * boss.outro_seconds)
	var focus := boss.outro_focus
	focus.z = run.road_z - focus.z
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var back := (25.5 + 6.0 * blast) * maxf(1.0, 1.36 / aspect)
	var side := facing.cross(Vector3.UP).normalized()
	var eye := focus - facing * back + side * 8.3 + Vector3.UP * 4.7
	camera.position = camera.position.lerp(eye, amount)
	camera.fov = lerpf(camera.fov, 41.0 + 5.0 * blast, amount)
	focus.y += Terrain.ground_bend(focus, camera) + 2.45 * blast
	var aim := Basis.looking_at(camera.position.direction_to(focus))
	camera.quaternion = camera.quaternion.slerp(aim.get_rotation_quaternion(), amount)


func _frame_michu_outro(run: Run) -> void:
	var boss := run.boss as Run.Michu
	var elapsed := boss.exit_progress * boss.outro_seconds
	var blend := smoothstep(0.14, 2.45, elapsed) * (1.0 - smoothstep(4.12, boss.outro_seconds, elapsed))
	var target := boss.outro_focus
	var wide := run.road_half_width > Road.ROAD_HALF_WIDTH
	var roll := smoothstep(boss.ROLL_AT - 0.32, boss.ROLL_AT + 0.32, elapsed)
	var blast := smoothstep(boss.EXPLODE_AT - 0.24, boss.EXPLODE_AT + 0.38, elapsed)
	# Suivre l’axe de la rue au lieu de couper le virage à travers une façade.
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var back := (32.0 if wide else 25.0) * maxf(1.0, 1.15 / aspect) + 3.5 * blast
	var eye_z := target.z - back
	if not reduced_motion:
		var offset := lerpf(3.2, -2.6, smoothstep(1.45, 4.1, elapsed))
		var eye := Vector3(Road.road_x(eye_z) + offset, 6.6 + roll * 2.4, run.road_z - eye_z)
		camera.position = camera.position.lerp(eye, blend)
		camera.fov = lerpf(camera.fov, 49.0 + 5.0 * blast, blend)
	target.z = run.road_z - target.z
	target.y += Terrain.ground_bend(target, camera)
	if not reduced_motion:
		target.y += roll * (4.8 if wide else 2.98) * (1.0 - blast) + 1.12 * blast
	var aim := Basis.looking_at(camera.position.direction_to(target))
	camera.quaternion = camera.quaternion.slerp(aim.get_rotation_quaternion(), blend * (0.32 if reduced_motion else 1.0))


func _frame_gwen_outro(run: Run) -> void:
	var boss := run.boss as Run.Gwen
	var elapsed := boss.exit_progress * boss.outro_seconds
	var approach := smoothstep(0.14, 2.30, elapsed)
	var release := smoothstep(3.38, 4.74, elapsed)
	var amount := approach * (1.0 - smoothstep(4.68, boss.outro_seconds, elapsed))
	# Accompagner le premier choc depuis la chaussée, puis laisser filer l'engin
	# hors champ avant de ramener la caméra derrière le bus.
	var crossing := boss.exit_path(run, Run.Gwen.CRASH_AT)
	var eye_z := crossing.y - 18.5
	var point := boss.exit_path(run, minf(elapsed, 3.17))
	var target := Vector3(point.x, 4.1 + 6.0 * boss.crash_progress, run.road_z - point.y + approach)
	target.x = lerpf(target.x, Road.road_x(point.y), release)
	target.y -= 5.0 * release
	if not reduced_motion:
		var lift := smoothstep(1.95, 3.46, elapsed)
		var extra := run.drivable_half_width - Road.DRIVABLE_HALF_WIDTH
		var x := Road.road_x(crossing.y) + signf(boss.lane) * (8.0 + extra + (10.0 + extra) * lift)
		var eye := Vector3(x, 32.0 + extra + 6.0 * lift, run.road_z - eye_z)
		camera.position = camera.position.lerp(eye, amount)
		camera.fov = lerpf(camera.fov, 53.0, amount)
	target.y += Terrain.ground_bend(target, camera)
	var aim := Basis.looking_at(camera.position.direction_to(target))
	camera.quaternion = camera.quaternion.slerp(aim.get_rotation_quaternion(), amount * (0.40 if reduced_motion else 1.0))


func _frame_snowplow_outro(run: Run, facing: Vector3) -> void:
	var boss := run.boss
	var progress := boss.exit_progress
	var blend := smoothstep(0.0, 0.18, progress) * (1.0 - smoothstep(0.82, 1.0, progress))
	if not reduced_motion:
		var right := facing.cross(Vector3.UP)
		camera.position += blend * (Vector3.UP * 3.1 - facing * 5.2 - right * 5.4)
	var base := SnowplowBossView.road_pose(run.road_z, boss.lane, boss.bridge_start_z - run.road_z, 0.0, camera)
	var along_bridge := lerpf(0.35, 0.83, smoothstep(0.13, 0.82, progress))
	var focus := SnowplowBossView.bridge_pose(base, along_bridge).origin + Vector3.UP * 2.3
	var aim := Basis.looking_at(camera.position.direction_to(focus))
	camera.quaternion = camera.quaternion.slerp(aim.get_rotation_quaternion(), blend * (0.82 if reduced_motion else 0.94))
