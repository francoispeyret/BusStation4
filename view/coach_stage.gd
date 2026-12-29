extends Node3D
## Montage et animation du bus, de ses feux et de ses effets.
const CoachPose := preload("res://view/coach_pose.gd")
const CoachCamera := preload("res://view/coach_camera.gd")
const MODELS := preload("res://view/arcade_meshes.res")
const Style := preload("res://view/coach_style.gd")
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
const TerrainGrid := preload("res://view/biomes/terrain_grid.gd")
const Road := preload("res://arcade/road.gd")
const Run := preload("res://arcade/run.gd")
const AlienRide := preload("res://arcade/alien_ride.gd")
const WarpBeam := preload("res://view/warp_beam.gd")
const GaragePadlock := preload("res://view/garage_padlock.gd")
const SpellStack := preload("res://view/spell_stack.gd")
const GARAGE_SILHOUETTE := preload("res://view/garage_silhouette.gdshader")
const COACH_SHADOW := preload("res://view/coach_shadow.gdshader")
const UNLOCK_SECONDS := 1.50
const UNLOCK_REDUCED_SECONDS := 0.65
const UNLOCK_COLOR_START := 0.54
const HYPNOSIS_LIGHT_LAYER := 3

var camera: CoachCamera
var coach := Node3D.new()
var _body_pose: CoachPose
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
var _silhouette_applied := false
var _paint_opacity := -1.0
var _paint_reveal := -1.0
var _contact := preload("res://view/coach_contact.gd").new()
var _silhouette := ShaderMaterial.new()
var opacity := 1.0
var _coach_styles := {}
var _style := Vector3i.ZERO
var _requested := "alpin"
var _requested_locked := false
var _displayed_locked := false
var _displayed_alpha := 1.0
var _showroom := false
var _cockpit := false
var _mountains: Node3D
var _rock: StandardMaterial3D
var _framed_run: Run
var _unlocking_coach := ""
var _unlock_progress := 0.0
var reduced_motion := false
var partner_view := false
var companion: Run
var _warp_origin := Vector3.ZERO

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
		rain = Precipitation.new()
		snowfall = Precipitation.new(true)
		_garage_padlock = GaragePadlock.new()
		camera = CoachCamera.new(coach, daylight, _garage_padlock)
		add_child(daylight)
		add_child(camera)
		add_child(rain)
		add_child(snowfall)
		add_child(_garage_padlock)
		camera.current = true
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
	var flakes := Precipitation.new(true)
	parent.add_child(flakes)
	flakes.sample(preview_camera, 0.0, 0.5, false)
	var rainbow := RainbowTrail.new()
	parent.add_child(rainbow)
	rainbow.render_run(sample, Transform3D.IDENTITY, 0.0, 1.0)
	var locked := MeshInstance3D.new()
	locked.mesh = _coach_parts[0].mesh
	locked.material_override = _silhouette
	parent.add_child(locked)
	# Le fantôme change le mode de transparence de toute la carrosserie.
	PaintedMesh.preview_transparency(parent, paints.values(), BaseMaterial3D.TRANSPARENCY_ALPHA_HASH, variants, false)

func prepare_fleet(tree: SceneTree) -> void:
	# Ce montage jetable utilise les mêmes substitutions de verre, de phares,
	# de carrosserie et d'ombres que le bus du joueur, sans changer sa sélection.
	var seen := {}
	var budget := preload("res://view/loading_budget.gd").new(tree)
	for spec: Dictionary in MODELS.get_meta("fleet"):
		await budget.checkpoint()
		_style = Vector3i.ZERO
		_part(spec.id, coach, HYPNOSIS_LIGHT_LAYER)
		for joint: Dictionary in spec.get("joints", {}).values():
			_part(joint.key, coach, HYPNOSIS_LIGHT_LAYER)
		if spec.has("trailer"):
			_part(spec.trailer, coach)
		for axle: Dictionary in spec.wheels:
			if not seen.has(axle.key):
				seen[axle.key] = true
				_part(axle.key, coach)
		# Les teintes et finitions ne changent que les paramètres du matériau.
		_style = Vector3i.ONE
		_part(spec.id, coach, HYPNOSIS_LIGHT_LAYER)
		_part(spec.wheels[0].key, coach)
	_contact.show()

func add_headlight_preview(parent: Node3D) -> void:
	# Les deux phares partagent le même shader, même quand le garage les masque.
	var cone := _cones[0].duplicate(0) as MeshInstance3D
	cone.show()
	parent.add_child(cone)

func set_coach_styles(styles: Dictionary) -> void:
	_coach_styles = styles
	if is_node_ready() and _style != _coach_styles.get(coach_id, Vector3i.ZERO):
		_mount(coach_id)


func set_coach(id: String, locked := false, cockpit := false) -> void:
	for spec: Dictionary in MODELS.get_meta("fleet"):
		if spec.id == id:
			if not _unlocking_coach.is_empty() and (id != _unlocking_coach or not locked):
				cancel_coach_unlock()
			_requested = id
			_requested_locked = locked
			_cockpit = cockpit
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
	_silhouette_applied = false
	_paint_opacity = -1.0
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
	_style = _coach_styles.get(coach_id, Vector3i.ZERO)
	_body_pose = CoachPose.new(coach, model)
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
	_mount_lamps()

func _mount_lamps() -> void:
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
	var mesh := Style.mesh(key, _style)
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
	shadow.mesh = _shadow_mesh(mesh)
	shadow.material_override = _shadow_paint
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	shadow.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	shadow.extra_cull_margin = 3.6
	part.add_child(shadow)
	_shadow_casters.append(shadow)
	return part

## La passe de profondeur utilise uniquement les positions. Regrouper les
## matériaux d’une même pièce, sans réunir les roues ni les articulations.
static func _shadow_mesh(source: Mesh) -> Mesh:
	if source.get_surface_count() <= 1:
		return source
	if source.has_meta(&"coach_shadow_mesh"):
		return source.get_meta(&"coach_shadow_mesh")
	var vertices := PackedVector3Array()
	for i in source.get_surface_count():
		var surface := source.surface_get_arrays(i)
		var points: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
		if surface[Mesh.ARRAY_INDEX] == null:
			vertices.append_array(points)
		else:
			for index in surface[Mesh.ARRAY_INDEX]:
				vertices.append(points[index])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var caster := ArrayMesh.new()
	caster.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	source.set_meta(&"coach_shadow_mesh", caster)
	return caster

# Ces deux mouvements dépendent des images précédentes, contrairement à la
# pose des roues et à la position du bus qui se déduisent directement de Run.
func motion_snapshot() -> Dictionary:
	return {"pan": camera.giant_shot if camera else 0.0, "trailer": _trailer_heading}

func restore_motion(run: Run, data: Variant) -> void:
	if not data is Dictionary or not data.get("pan") is float or not data.get("trailer") is float:
		return
	if _requested != coach_id:
		_mount(_requested)
	_framed_run = run
	if camera:
		camera.restore_pan(run, 0.0 if reduced_motion else data.pan)
	_trailer_sequence = run.sequence
	_last_trailer_z = run.road_z
	_trailer_heading = data.trailer

func render_run(run: Run, showroom := false, shared_light: Daylight = null, shared_camera: Camera3D = null) -> void:
	_update_selection(showroom)
	var locked := showroom and not _cockpit and _displayed_locked
	var unlocking := locked and coach_id == _unlocking_coach
	var masked := locked and (not unlocking or _unlock_progress <= UNLOCK_COLOR_START)
	_set_silhouette(masked)
	if partner_view:
		daylight = shared_light
		night = daylight.lamp_level if daylight else 0.0
	else:
		daylight.sample(run, reduced_motion, showroom, showroom and _cockpit)
		night = daylight.lamp_level
		_frame_horizon(showroom and _cockpit)
	var bonus := "" if showroom else run.active_bonus
	var ghost_opacity := 0.50 if bonus == "ghost" else 1.0
	_update_visibility(run, ghost_opacity)
	var color_reveal := smoothstep(UNLOCK_COLOR_START, 0.97, _unlock_progress) if unlocking else 1.0
	var casts_shadow := opacity > 0.0 and bonus != "ghost"
	_update_paints(run, bonus, masked, casts_shadow, color_reveal)
	var on_road := _body_pose.apply(run, bonus, showroom, reduced_motion)
	_pose_attachments(run, masked)
	if not partner_view:
		camera.update_pan(run, run != _framed_run, showroom, reduced_motion)
	_framed_run = run
	if not partner_view:
		var lock_exit := 0.77 if reduced_motion else 0.96
		_garage_padlock.visible = locked and (not unlocking or _unlock_progress < lock_exit)
		if _garage_padlock.visible:
			_garage_padlock.set_unlock_pose(_unlock_progress if unlocking else 0.0, reduced_motion)
		_frame()
	if not showroom and not reduced_motion and not run.impacts.is_empty():
		var drop := WarpBeam.drop_height(WarpBeam.arrival(run))
		if drop > 0.0:
			coach.position.y += drop
			on_road = false
	_apply_ground_contact(run, on_road, casts_shadow, shared_camera if partner_view else camera)
	_update_trails(run, masked or not coach.visible, color_reveal, ghost_opacity)
	if not partner_view:
		rain.sample(camera, run.time, daylight.storm * (1.0 - daylight.interior), reduced_motion)
		snowfall.sample(camera, run.time, daylight.snowstorm, reduced_motion)

func lift_for_warp(progress: float) -> float:
	if progress == 0.0:
		_warp_origin = coach.position
		_contact.hide()
		_exhaust.hide()
		_rainbow.reset()
	coach.position = _warp_origin + Vector3.UP * (WarpBeam.HEIGHT * progress * progress)
	return _warp_origin.y


func _update_visibility(run: Run, ghost_opacity: float) -> void:
	var ride_phase: String = "" if _showroom else run.alien_ride.get("phase", "")
	coach.visible = ride_phase != "carry" and not (_showroom and _cockpit)
	_hypnosis_fx.set_active(not _showroom and coach.visible and not run.finished and run.health > 0.0
		and run.hypnosis_distance_remaining > 0.0, run.time, reduced_motion)
	opacity = _displayed_alpha * ghost_opacity if coach.visible else 0.0
	if ride_phase in ["lift", "drop"]:
		opacity *= 1.0 - smoothstep(0.75, 1.0, run.jump_height / AlienRide.CARRIED_HEIGHT)
	if run.rocket_grace > 0:
		var frequency := 0.5 if reduced_motion else 2.5
		opacity *= 1.0 - (0.32 if reduced_motion else 0.74) * pow(sin(PI * frequency * run.rocket_grace), 2)

func _pose_attachments(run: Run, masked: bool) -> void:
	if _hinge:
		_pose_trailer(run)
	for i in wheels.size():
		var axle: Dictionary = model.wheels[i]
		var steer: float = run.steer * 0.28 / (1 + absf(run.speed) / 72) if axle.front else 0.0
		wheels[i].position.y = axle.y
		wheels[i].rotation = Vector3(-fmod(run.road_z / float(axle.radius), TAU), -steer, 0)
	if not _joints.is_empty():
		var weather := maxf(daylight.storm * (1.0 - daylight.interior), daylight.snowstorm) if daylight else 0.0
		CoachMotion.pose(coach_id, _joints, run, reduced_motion or masked, weather)
	if _showroom or not coach.visible or run.finished or run.health <= 0.0:
		_spell_stack.hide()
		_balloon_fx.hide()
	else:
		var trailer_pose := _hinge.transform * trailer_body.transform if _hinge else Transform3D.IDENTITY
		_spell_stack.render_run(run, reduced_motion, model, trailer_pose)
		_balloon_fx.render_run(run, reduced_motion)

func _update_selection(showroom: bool) -> void:
	_showroom = showroom
	if not showroom and not _unlocking_coach.is_empty():
		cancel_coach_unlock()
	if showroom and not _cockpit and not reduced_motion and not (_requested_locked or _displayed_locked):
		var fade_step := minf(get_physics_process_delta_time(), 0.1) / 0.2
		_displayed_alpha = move_toward(_displayed_alpha, 0.0 if coach_id != _requested else 1.0, fade_step)
		if _displayed_alpha <= 0 and coach_id != _requested:
			_mount(_requested)
	else:
		if _requested != coach_id:
			_mount(_requested)
		_displayed_alpha = 1.0

func _set_silhouette(masked: bool) -> void:
	if masked == _silhouette_applied:
		return
	_silhouette_applied = masked
	for part in _coach_parts:
		for surface in part.mesh.get_surface_count():
			var source := part.mesh.surface_get_material(surface)
			var paint: Material = _decorative_paint if source.has_meta("decorative_light") else paints[source]
			part.set_surface_override_material(surface, _silhouette if masked else paint)

func _update_paints(run: Run, bonus: String, masked: bool, casts_shadow: bool, color_reveal: float) -> void:
	var transparency := BaseMaterial3D.TRANSPARENCY_ALPHA if bonus == "ghost" \
		else BaseMaterial3D.TRANSPARENCY_ALPHA_HASH
	for shadow in _shadow_casters:
		shadow.visible = casts_shadow
	var braking := not _showroom and run.braking
	var tail_energy := 2.0 if braking else 1.23 * night
	# Seuls le fondu, le déblocage et les bonus modifient la peinture de base.
	var tint_changed := opacity != _paint_opacity or color_reveal != _paint_reveal
	_paint_opacity = opacity
	_paint_reveal = color_reveal
	for source: StandardMaterial3D in paints:
		var paint: StandardMaterial3D = paints[source]
		if paint.transparency != transparency:
			paint.transparency = transparency
		var layer := int(source.get_meta("glass_layer", -1))
		if layer >= 0 and daylight:
			daylight.tint_window(paint, layer, opacity, color_reveal)
			continue
		if paint.emission_enabled and layer < 0:
			var front := int(source.get_meta("lens", 0)) == 1
			paint.emission_energy_multiplier = (1.45 * night if front else tail_energy) * opacity * color_reveal
		if tint_changed:
			var color := source.albedo_color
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
	_update_lamps(masked, braking, color_reveal)

func _update_lamps(masked: bool, braking: bool, color_reveal: float) -> void:
	_beam.set_shader_parameter(&"intensity", 0.0 if masked else night * opacity * color_reveal)
	for cone in _cones:
		cone.visible = not masked and night > 0.001
	for lamp in lamps:
		lamp.light_energy = 0.0 if masked else 5.6 * night * opacity * color_reveal
	_rear_light.light_energy = (1.9 if braking else 0.48) * night * opacity * color_reveal
	_rear_light.visible = not masked and _rear_light.light_energy > 0.01

func _apply_ground_contact(run: Run, on_road: bool, casts_shadow: bool, road_camera: Camera3D) -> void:
	# Mesurer la levée avant que la courbure du paysage abaisse la caisse.
	var lift := 0.0 if on_road else maxf(run.jump_height, coach.position.y)
	if road_camera and not _showroom:
		Terrain.bend_rigid(coach, road_camera)
	if on_road and coach.visible:
		_ground_wheels(run, road_camera)
	_contact.visible = casts_shadow and run.phase != "crashing" and lift < 0.28
	if _contact.visible:
		_contact.sample(run, coach, trailer_body, wheels, opacity * (1.0 - smoothstep(0.0, 0.28, lift)))

func _update_trails(run: Run, masked: bool, color_reveal: float, ghost_opacity: float) -> void:
	if run.dodging or _skid.visible:
		_skid.render_skid(run, wheels, model, reduced_motion or _showroom)
	if coach_id in ["neon", "licorne"] and not reduced_motion and not masked and run.speed > 0.0 \
			and not run.finished and run.health > 0.0 and not run.alien_transport_active():
		_rainbow.render_run(run, coach.transform, -model.taillamp[2], opacity * color_reveal)
	elif _rainbow.visible:
		_rainbow.reset()
	if masked or (not _showroom and run.alien_transport_active()):
		_exhaust.hide()
	elif model.has("exhausts") or _exhaust.visible:
		var exhaust_mount: Node3D = trailer_body if trailer_body else coach
		_exhaust.render_run(run, global_transform.affine_inverse() * exhaust_mount.global_transform,
			model, reduced_motion, _displayed_alpha * ghost_opacity)

func _frame() -> void:
	if _framed_run and _showroom and _cockpit:
		camera.frame_cockpit(_framed_run)
	elif _framed_run:
		camera.frame(_framed_run, model, companion, _showroom, reduced_motion)


func _frame_horizon(show_peaks: bool) -> void:
	if not show_peaks:
		if _mountains:
			_mountains.hide()
		return
	if not _mountains:
		# Deux crêtes au-delà des tronçons, dans le repère du monde.
		_mountains = preload("res://assets/cockpit-horizon.glb").instantiate()
		var ridge: MeshInstance3D = _mountains.get_node("Massif")
		ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rock = StandardMaterial3D.new()
		_rock.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_rock.vertex_color_use_as_albedo = true
		_rock.vertex_color_is_srgb = true
		_rock.disable_fog = true
		ridge.material_override = _rock
		add_child(_mountains)
	_mountains.show()
	var shade := maxf(daylight.night, 0.6 * daylight.storm)
	_rock.albedo_color = Color.WHITE.lerp(Color("#34315c"), shade)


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
		return center + Vector3.UP * (_body_pose.vertical_extent() + 0.76)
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
