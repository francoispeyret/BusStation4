extends Node3D

const Props = preload("res://view/road_props.gd")
const Road = preload("res://arcade/road.gd")
const Run := preload("res://arcade/run.gd")
const Section = preload("res://view/biomes/road_section.gd")
const Biomes = preload("res://view/biomes/terrain.gd")
const PaintedSkyline = preload("res://view/biomes/painted_skyline.gd")
const Stage = preload("res://view/coach_stage.gd")
const Effects = preload("res://view/arcade_effects.gd")
const TrafficView = preload("res://view/traffic_view.gd")
const Snowplow = preload("res://view/snowplow.gd")
const BossView = preload("res://view/boss_view.gd")
const AlienView = preload("res://view/alien_view.gd")
const CHUNKS_AHEAD := [3, 4, 5, 7]
const INTRO_REAR_CHUNK := -2
const Taxi := preload("res://arcade/bosses/taxi.gd")
const PAINT := preload("res://view/biomes/course_paint.tres")

var _props := Props.new()
var _stage := Stage.new()
var _effects := Effects.new()
var _traffic := TrafficView.new()
var _snowplow := Snowplow.new()
var _second_snowplow: Snowplow
var _boss_view := BossView.new()
var _alien_view := AlienView.new()
var _road_paint := PAINT.duplicate() as ShaderMaterial
var _shadow_receivers: Array[ShaderMaterial] = []
var _skyline := MeshInstance3D.new()
var _chunks := {}
var _opening_chunks: Dictionary[int, Section] = {}
var _visible_props := {}
var _course_id := 0
var _sequence := -1
var _rendered_boss := 0
var _first_chunk := -10000
var _detail := 1
var _next_section: Section
var _next_index := 0
var _next_ready := false
var _preparation_frame := -1
var _partner: Run
var _partner_stage: Stage
var _partner_effects: Effects
var _partner_label: Label3D
var _driver_label: Label3D

func _enter_tree() -> void:
	RenderingServer.frame_pre_draw.connect(_update_shadow_grain)

func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_update_shadow_grain)

func _update_shadow_grain() -> void:
	# Le canevas logique peut être étiré, y compris avec des bandes latérales.
	var viewport := get_viewport()
	var pixels := Vector2i((viewport.get_stretch_transform() * viewport.get_visible_rect()).size.round())
	var frame := Engine.get_frames_drawn()
	RenderingServer.global_shader_parameter_set(&"shadow_grain_frame",
		Vector4i(pixels.x, pixels.y, frame & 0x7fffffff, frame >> 31))

func _ready() -> void:
	_shadow_receivers = _props.shadow_receivers()
	_shadow_receivers.append(_road_paint)
	add_child(_stage)
	_stage.daylight.water_paint = _road_paint
	add_child(_effects)
	add_child(_traffic)
	add_child(_snowplow)
	add_child(_boss_view)
	add_child(_alien_view)
	var backdrop := PAINT.duplicate() as ShaderMaterial
	backdrop.set_shader_parameter("curvature", 0.0)
	backdrop.set_shader_parameter("follows_course", false)
	backdrop.set_shader_parameter("extra_haze", 0.26)
	_skyline.name = "DistantSkyline"
	_skyline.mesh = PaintedSkyline.build()
	_skyline.material_override = backdrop
	_skyline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_skyline.position.y = PaintedSkyline.BASE_Y
	add_child(_skyline)

func prepare_start_materials() -> SubViewport:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_current_rendering_method() != "gl_compatibility":
		return null
	# Compatibility compile au premier dessin. Rendre les accessoires du départ
	# et les premiers effets hors écran pendant que le garage s'affiche.
	var preview := SubViewport.new()
	preview.size = Vector2i(64, 64)
	preview.msaa_3d = get_viewport().msaa_3d
	preview.world_3d = World3D.new()
	preview.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(preview)

	var models := Node3D.new()
	preview.add_child(models)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 24.0
	camera.environment = _stage.daylight.environment.duplicate()
	camera.environment.background_mode = Environment.BG_COLOR
	models.add_child(camera)
	camera.position = Vector3(0, 10, 10)
	camera.look_at(Vector3.ZERO)
	models.add_child(_stage.daylight.sun.duplicate())

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(24, 24)
	ground.mesh = plane
	ground.material_override = _road_paint
	models.add_child(ground)

	var kinds := ["cone", "boost", "ramp", "oil", "ticket", "pothole"]
	for i in kinds.size():
		var prop := _props.make_prop(kinds[i], true)
		models.add_child(prop)
		prop.position = Vector3(3.0 * (i - 2.5), 0.0, -4.0)
	_effects.add_start_effect_previews(models)
	_traffic.add_start_vehicle_previews(models)
	RenderingServer.frame_post_draw.connect(preview.queue_free, CONNECT_ONE_SHOT)
	return preview

func set_coach(id: String, locked := false) -> void:
	_stage.set_coach(id, locked)

func set_partner(run: Run, id: String) -> void:
	_partner = run
	_stage.companion = run
	if _partner_stage == null:
		_partner_stage = Stage.new()
		_partner_stage.partner_view = true
		_partner_stage.reduced_motion = _stage.reduced_motion
		_partner_stage.set_coach(id)
		add_child(_partner_stage)
		_partner_effects = Effects.new()
		_partner_effects.reduced_motion = _stage.reduced_motion
		add_child(_partner_effects)
		_partner_label = _new_driver_label()
		_driver_label = _new_driver_label()
	else:
		_partner_stage.set_coach(id)
	_set_driver_label(_partner_label, run.player_index)
	_set_driver_label(_driver_label, 1 - run.player_index)


func clear_partner() -> void:
	if _partner == null:
		return
	_partner = null
	_stage.companion = null
	for node: Node3D in [_partner_stage, _partner_effects, _partner_label, _driver_label]:
		node.hide()
		node.queue_free()
	_partner_stage = null
	_partner_effects = null
	_partner_label = null
	_driver_label = null


func _new_driver_label() -> Label3D:
	var label := Label3D.new()
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.font_size = 38
	label.pixel_size = 0.018
	label.outline_size = 8
	label.hide()
	add_child(label)
	return label


func _set_driver_label(label: Label3D, player: int) -> void:
	label.modulate = Color("#ffce73") if player == 0 else Color("#76e1af")
	label.text = "J%d" % (player + 1)


func _render_partner(run: Run) -> void:
	_driver_label.visible = _stage.coach.visible and not run.finished
	_driver_label.position = _stage.coach.global_position + Vector3.UP * (_stage.model.height + 0.76)
	var ahead: float = _partner.road_z - run.road_z
	var respawning := _partner.phase == "respawning"
	var available := not _partner.finished and (ahead > -26.0 or respawning) and ahead < 155.0
	_partner_stage.visible = available
	_partner_effects.visible = available
	if not available:
		_partner_label.hide()
		return
	var x: float = Road.road_x(_partner.road_z) + _partner.lane_x * Road.LANE_WIDTH
	var bend := Biomes.ground_bend(Vector3(x, 0.0, -ahead), _stage.camera)
	_partner_stage.position = Vector3(0.0, bend, -ahead)
	var separation := maxf(absf(ahead) / 5.2, absf(_partner.lane_x - run.lane_x) * Road.LANE_WIDTH / 2.45)
	_partner_stage.render_run(_partner, false, _stage.night)
	_partner_effects.position.z = -ahead
	_partner_effects.render_run(_partner, _partner_stage.coach, _partner_stage.model,
		Biomes.shoulder_color_at.bind(_partner), _partner.alien_transport_active(),
		_stage.night, _partner_stage.trailer_body)
	_partner_label.visible = _partner_stage.coach.visible and ahead > -6.0 and ahead < 75.0
	_partner_label.position = _partner_stage.coach.global_position + Vector3.UP * (_partner_stage.model.height + 0.76)
	if separation < 1.0:
		_partner_label.position.x += 0.70
		_driver_label.position.x -= 0.70


func start_coach_unlock(id: String) -> void:
	_stage.start_coach_unlock(id)

func advance_coach_unlock(delta: float) -> bool:
	return _stage.advance_coach_unlock(delta)

func cancel_coach_unlock() -> void:
	_stage.cancel_coach_unlock()

func set_reduced_motion(enabled: bool) -> void:
	_stage.reduced_motion = enabled
	_effects.reduced_motion = enabled
	_boss_view.reduced_motion = enabled
	_alien_view.reduced_motion = enabled
	if _partner_stage != null:
		_partner_stage.reduced_motion = enabled
		_partner_effects.reduced_motion = enabled

func set_detail(level: int) -> void:
	_detail = clampi(level, 0, CHUNKS_AHEAD.size() - 1)
	_first_chunk = -10000

func radar_flash_origin(run: Run, lane: float, absolute_z: float) -> Vector2:
	var camera := _stage.camera
	var emitter := Vector3(Run.road_x(absolute_z) + lane * Run.LANE_WIDTH, 0.0, run.road_z - absolute_z)
	emitter.y = Biomes.ground_bend(emitter, camera) + Props.ROAD_ITEMS.RADAR_PANEL_Y
	emitter += Vector3.BACK.rotated(Vector3.UP, -atan(Run.road_slope(absolute_z))) * 0.32
	return camera.unproject_position(to_global(emitter))

func render_run(run, showroom := false) -> void:
	RenderingServer.global_shader_parameter_set(&"course_paint_scroll", run.road_z)
	RenderingServer.global_shader_parameter_set(&"scenery_wind_time", 0.0 if _stage.reduced_motion else run.time)
	var same_run: bool = _course_id == run.get_instance_id()
	if not same_run or _sequence != run.sequence:
		var defeated := run.defeated_boss as Taxi
		var taxi_resume: bool = same_run and run.sequence == _sequence + 1 and run.boss == null \
			and defeated != null and defeated.get_instance_id() == _rendered_boss
		_course_id = run.get_instance_id()
		_sequence = run.sequence
		_traffic.clear()
		_discard_next_section()
		for index: int in _chunks.keys():
			var section: Section = _chunks[index]
			# La parcelle sinistrée reste en ville le temps de la dépasser, même à une borne.
			if taxi_resume and (index * Section.CHUNK == defeated.crash_lot.section_start or section.population.matches_route(run)):
				continue
			_release_section(index, section)
			_chunks.erase(index)
		for prop: MeshInstance3D in _visible_props.values():
			remove_child(prop)
			prop.queue_free()
		_visible_props.clear()
		_first_chunk = -10000
	_rendered_boss = run.boss.get_instance_id() if run.boss != null else 0
	var first := floori(run.road_z / Section.CHUNK) - 1
	var last := first + 1 + int(CHUNKS_AHEAD[_detail])
	if first != _first_chunk:
		_stream_chunks(run, first, last)
	var next := last + 1
	if showroom and not _stage.reduced_motion and not _opening_chunks.has(INTRO_REAR_CHUNK) \
			and not _chunks.has(INTRO_REAR_CHUNK) and _can_reuse_opening(run, INTRO_REAR_CHUNK):
		# La caméra du départ cinématique regarde d'abord derrière le bus.
		next = INTRO_REAR_CHUNK
	_prepare_next_section(run, next)
	_stage.render_run(run, showroom)
	var chassis := _stage.coach.global_transform
	var rear := Vector2(chassis.basis.z.x, chassis.basis.z.z).normalized()
	var pose := Vector4(chassis.origin.x, chassis.origin.z, rear.x, rear.y)
	var shape := Vector4(_stage.model.width * 0.5, _stage.model.length * 0.5, chassis.origin.y, _stage.opacity)
	for receiver: ShaderMaterial in _shadow_receivers:
		receiver.set_shader_parameter("coach_pose", pose)
		receiver.set_shader_parameter("coach_shape", shape)
		receiver.set_shader_parameter("coach_axles", _stage.shadow_axles)
	_props.set_night(_stage.night)
	for index: int in _chunks:
		var section: Section = _chunks[index]
		section.position.z = run.road_z - index * Section.CHUNK
		section.animate(run, _stage)
	var view_z: float = _stage.camera.global_basis.z.z / Vector2(_stage.camera.global_basis.z.x, _stage.camera.global_basis.z.z).length()
	# Le profil dépend du biome visible à l'horizon de conduite.
	var relief := Biomes.skyline_scale(run.road_z + 185 * view_z, run)
	_skyline.visible = relief > 0.001
	_skyline.scale.y = maxf(0.001, relief)
	_update_props(run)
	_traffic.render_run(run, _stage.camera, _stage.night, _effects.reduced_motion)
	_render_snowplows(run, showroom)
	_boss_view.render_run(run, _stage.camera, showroom)
	_alien_view.render_run(run, _stage.camera, showroom)
	_effects.render_run(run, _stage.coach, _stage.model, Biomes.shoulder_color_at.bind(run),
		showroom or run.alien_transport_active(), _stage.night, _stage.trailer_body)
	if _partner != null:
		_render_partner(run)

func _render_snowplows(run: Run, showroom: bool) -> void:
	var companion: Run = run.teammate()
	var first := run.snowplow
	var second := {}
	if companion != null:
		if first.is_empty():
			first = companion.snowplow
		else:
			second = companion.snowplow
	_snowplow.render_run(run, first, _stage.camera, showroom, _effects.reduced_motion)
	if _second_snowplow == null and not second.is_empty():
		_second_snowplow = Snowplow.new()
		add_child(_second_snowplow)
	if _second_snowplow != null:
		_second_snowplow.render_run(run, second, _stage.camera, showroom, _effects.reduced_motion)

func _stream_chunks(run, first: int, last: int) -> void:
	for index: int in _chunks.keys():
		if index < first or index > last:
			_release_section(index, _chunks[index])
			_chunks.erase(index)
	for index in range(first, last + 1):
		if _chunks.has(index):
			continue
		var section: Section
		if _next_section and index == _next_index:
			section = _next_section
			_next_section = null
			# Une téléportation du benchmark peut devancer la préparation.
			while not _next_ready:
				_next_ready = section.advance_build(Section.CHUNK / 4)
		else:
			section = _opening_section(run, index)
			if not section:
				section = _new_section(index)
				section.build(run, index, _road_paint)
		_remember_opening_section(run, index, section)
		section.population.run = run
		section.show()
		_chunks[index] = section
	_first_chunk = first

func _prepare_next_section(run, index: int) -> void:
	if not _next_section or index != _next_index:
		_discard_next_section()
		_next_section = _opening_section(run, index)
		_next_index = index
		_next_ready = _next_section != null
		if not _next_ready:
			_next_section = _new_section(index)
			_next_section.begin_build(run, index, _road_paint)
	var frame := Engine.get_process_frames()
	if not _next_ready and _preparation_frame != frame:
		_preparation_frame = frame
		_next_ready = _next_section.advance_build()
		if _next_ready:
			_remember_opening_section(run, index, _next_section)

func _discard_next_section() -> void:
	if _next_section:
		_release_section(_next_index, _next_section)
		_next_section = null

func _new_section(index: int) -> Section:
	var section := Section.new()
	section.name = "Section_%d" % index
	section.hide()
	add_child(section)
	return section

func _can_reuse_opening(run, index: int) -> bool:
	# Les Collines du départ dépendent du numéro de section. Garder seulement
	# la première vue, à distance du quai et du raccord avec le paysage suivant.
	return run.lanes.size() == 3 and index >= INTRO_REAR_CHUNK and index <= CHUNKS_AHEAD.back() \
		and (index + 1) * Section.CHUNK <= Road.stop_z(1) - Road.STOP_CLEAR_BEFORE \
		and run.boss_for_scenery() == null and run.biome_for_lap(1) == "hills"

func _opening_section(run, index: int) -> Section:
	if _opening_chunks.has(index) and _can_reuse_opening(run, index):
		return _opening_chunks[index]
	return null

func _remember_opening_section(run, index: int, section: Section) -> void:
	if not _opening_chunks.has(index) and _can_reuse_opening(run, index):
		_opening_chunks[index] = section

func _release_section(index: int, section: Section) -> void:
	if _opening_chunks.get(index) == section:
		section.hide()
		section.population.run = null
	else:
		remove_child(section)
		section.queue_free()

func _update_props(run) -> void:
	var seen := {}
	var objects: Array = run.objects
	var displaced := Snowplow.displaced(run, "objects", _effects.reduced_motion)
	if not displaced.is_empty():
		objects = objects + displaced
	for object: Dictionary in objects:
		if object.get("collected", false) or BossView.is_road_mark(object.type) \
				or (run.lanes.size() > 3 and object.z > 245.0):
			continue
		var id: int = object.id
		var prop: MeshInstance3D = _visible_props.get(id)
		if prop == null or prop.get_meta("kind") != object.type:
			if prop:
				prop.queue_free()
			prop = _props.make_prop(object.type, true, object)
			prop.set_meta("kind", object.type)
			add_child(prop)
			_visible_props[id] = prop
		if object.type == "radar":
			_props.update_radar(prop, run.radar_speed_ok(object))
		var z: float = run.road_z + object.z
		prop.position = Vector3(run.road_x(z) + object.lane * run.LANE_WIDTH, 0, -object.z)
		prop.rotation = Vector3(float(object.get("pitch", 0.0)),
			-atan(run.road_slope(z)) - float(object.get("yaw", 0.0)), float(object.get("roll", 0.0)))
		_props.animate_pickup(prop, object.type, run.time, z)
		prop.position.y += Biomes.ground_bend(prop.position, _stage.camera) + float(object.get("height", 0.0))
		seen[id] = true
	for id: int in _visible_props.keys():
		if not seen.has(id):
			_visible_props[id].queue_free()
			_visible_props.erase(id)
