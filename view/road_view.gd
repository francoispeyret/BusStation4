extends Node3D

const RoadCreature := preload("res://view/road_creature.gd")
const Props = preload("res://view/road_props.gd")
const Road = preload("res://arcade/road.gd")
const Run := preload("res://arcade/run.gd")
const Section = preload("res://view/biomes/road_section.gd")
const Biomes = preload("res://view/biomes/terrain.gd")
const TerrainGrid := preload("res://view/biomes/terrain_grid.gd")
const GiantScenery := preload("res://view/giants/scenery.gd")
const Stage = preload("res://view/coach_stage.gd")
const Effects = preload("res://view/arcade_effects.gd")
const TrafficView = preload("res://view/traffic_view.gd")
const TrafficModels := preload("res://view/traffic_models.gd")
const TireTrackView := preload("res://view/tire_track_view.gd")
const Snowplow = preload("res://view/snowplow.gd")
const BossView = preload("res://view/boss_view.gd")
const AttackSpellView := preload("res://view/attack_spell_view.gd")
const EpicFauna := preload("res://view/epic_fauna.gd")
const EpicGuardians := preload("res://view/epic_guardians.gd")
const AlienView = preload("res://view/alien_view.gd")
const TollPlaza := preload("res://view/toll_plaza.gd")
const CHUNKS_AHEAD := [3, 4, 5, 7]
const INTRO_REAR_CHUNK := -2
const Taxi := preload("res://arcade/bosses/taxi.gd")
const PAINT := preload("res://view/biomes/course_paint.tres")

var _props := Props.new()
var _stage := Stage.new()
var _coach_styles := {}
var _profile_is_partner := false
var _effects := Effects.new()
var _traffic := TrafficView.new()
var _tire_tracks := TireTrackView.new()
var _roadside_lights := preload("res://view/roadside_lights.gd").new()
var _snowplow := Snowplow.new()
var _second_snowplow: Snowplow
var _boss_view := BossView.new()
var _attack_spells := AttackSpellView.new()
var _epic_fauna := EpicFauna.new()
var _epic_guardians := EpicGuardians.new()
var _alien_view := AlienView.new()
var _toll_plaza := TollPlaza.new()
# GL libère la variante d'un matériau standard quand son dernier utilisateur disparaît.
var _paint_variants: Array[Material] = []
var _road_paint := PAINT.duplicate() as ShaderMaterial
var _chunks := {}
var _opening_chunks: Dictionary[int, Section] = {}
var _visible_props := {}
var _course_id := 0
var _shared_route: RefCounted
var _sequence := -1
var _rendered_boss := 0
var _first_chunk := -10000
var _detail := 1
var _next_section: Section
var _next_index := 0
var _next_ready := false
var _preparation_frame := -1
var _preparation_z := 0.0
var _partner: Run
var _partner_stage: Stage
var _partner_effects: Effects
var _partner_label: Label3D
var _driver_label: Label3D

func _ready() -> void:
	_road_paint.shader = preload("res://view/biomes/road_paint.gdshader")
	add_child(_stage)
	_stage.daylight.water_paint = _road_paint
	_stage.daylight.cloud_shafts_enabled = _detail > 0
	add_child(_effects)
	add_child(_traffic)
	add_child(_tire_tracks)
	add_child(_roadside_lights)
	add_child(_snowplow)
	add_child(_boss_view)
	add_child(_attack_spells)
	add_child(_epic_fauna)
	add_child(_epic_guardians)
	add_child(_alien_view)
	add_child(_toll_plaza)
	_toll_plaza.hide()

func prepare_assets(tree: SceneTree = null) -> void:
	await Section.Population.prepare_models(tree)
	await Props.prepare_variants(tree)


func prepare_opening(run: Run) -> void:
	render_run(run, true)
	# Le joueur peut partir dès la première image du garage. Finir sous l’affiche
	# le tronçon visible derrière le bus pendant le départ cinématique.
	while _next_index == INTRO_REAR_CHUNK and not _next_ready:
		await get_tree().process_frame
		_advance_section(run, 6000)


func prepare_start_materials(tree: SceneTree = null) -> SubViewport:
	if not _paint_variants.is_empty():
		return null
	if DisplayServer.get_name() == "headless":
		return null
	var compatibility := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	# La vue privée est indépendante de la course et de sa caméra.
	var preview := SubViewport.new()
	preview.size = Vector2i(128, 80)
	preview.msaa_3d = get_viewport().msaa_3d
	preview.world_3d = World3D.new()
	preview.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(preview)

	var models := Node3D.new()
	preview.add_child(models)
	var camera := Camera3D.new()
	camera.environment = _stage.daylight.environment
	camera.fov = 70.0
	models.add_child(camera)
	camera.position = Vector3(0, 12, 16)
	camera.look_at(Vector3.ZERO)
	models.add_child(_stage.daylight.sun.duplicate())

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(24, 24)
	ground.mesh = plane
	ground.material_override = _road_paint
	models.add_child(ground)

	# Tous les moteurs ont besoin des copies peintes sur le CPU, y compris
	# celles des bus en panne et des bonus qui apparaissent dès les Collines.
	await _props.add_start_previews(models, tree)
	await _traffic.add_start_vehicle_previews(models, tree)
	if compatibility:
		_effects.add_start_effect_previews(models)
		_attack_spells.add_previews(models)
	# Sous Metal, passer à la transparence du fantôme ou du chasse-neige
	# compile encore une variante au premier dessin. Préparer les deux au garage.
	_stage.add_start_previews(models, camera, _paint_variants)
	_snowplow.add_start_previews(models, _paint_variants)
	_toll_plaza.add_start_preview(models)
	_preview_snowplow_boss(models, camera, compatibility)
	var saucer := AlienView.Saucer.new()
	models.add_child(saucer)
	saucer.position.y = 5.0
	var beam := AlienView.Beam.new()
	models.add_child(beam)
	beam.show_beam(Vector3.UP * 4.0, Transform3D.IDENTITY, 1.0, 0.0, true, true, false)
	if not compatibility:
		return preview
	Section.Population.add_start_previews(models)
	GiantScenery.add_previews(models)
	var tracks := MeshInstance3D.new()
	tracks.mesh = plane
	tracks.material_override = _tire_tracks.material_override
	tracks.cast_shadow = _tire_tracks.cast_shadow
	models.add_child(tracks)
	return preview


func _preview_snowplow_boss(models: Node3D, camera: Camera3D, compatibility: bool) -> void:
	# Le combat du tour 20 ajoute des effets absents du bonus Flocon.
	var boss := BossView.SnowplowActor.new()
	boss.position.z = -32.0
	models.add_child(boss)
	boss.prepare_preview()
	# La tempête allume aussi les phares du bus, même à midi.
	_stage.add_headlight_preview(boss)
	if compatibility:
		# OpenGL distingue les projecteurs seuls des projecteurs combinés aux
		# lampes du péage. Garder aussi les objets du combat hors de leur portée.
		boss.add_child(_props.make_prop("shield"))
		boss.add_child(_props.make_prop("oil"))
		var flakes := Stage.Precipitation.new(true)
		models.add_child(flakes)
		flakes.sample(camera, 0.0, 0.5, false)
		flakes.position.z = boss.position.z


func draw_previews(preview: SubViewport, progress: Callable) -> void:
	# Échelonner les premières apparitions, en conservant toutes les sources de
	# lumière. La dernière image de chaque passe présente le décor au complet.
	preview.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var compatibility := RenderingServer.get_current_rendering_method() == "gl_compatibility"
	var geometry: Array[Node] = []
	if progress.is_valid():
		for part in preview.find_children("*", "GeometryInstance3D", true, false):
			if part.is_visible_in_tree():
				geometry.append(part)
	for lighting in 2:
		if lighting == 1:
			for light in preview.find_children("*", "Light3D", true, false):
				if not light is DirectionalLight3D:
					light.hide()
		if geometry.is_empty():
			await RenderingServer.frame_post_draw
			continue
		for part in geometry:
			part.hide()
		await RenderingServer.frame_post_draw
		# Une nouvelle variante peut coûter beaucoup plus qu’un modèle déjà
		# dessiné. Revenir à un seul objet après une compilation lente.
		var count := 1
		var shown := 0
		while shown < geometry.size():
			var before := Time.get_ticks_msec()
			var end := mini(shown + count, geometry.size())
			for i in range(shown, end):
				geometry[i].show()
				# Sous OpenGL, chaque surface peut compiler un nouveau matériau.
				var part := geometry[i] as MeshInstance3D
				if compatibility and part and part.mesh and part.mesh.get_surface_count() > 1:
					end = i + 1
					break
			await RenderingServer.frame_post_draw
			shown = end
			count = 1 if Time.get_ticks_msec() - before > 45 else mini(16, count + 1)
			var fraction := float(shown) / geometry.size()
			progress.call(lerpf(0.50, 0.82, sqrt(fraction)) if lighting == 0 else lerpf(0.82, 0.97, fraction))
	preview.queue_free()

func set_coach_styles(styles: Dictionary) -> void:
	_coach_styles = styles
	_apply_coach_styles()


func _apply_coach_styles() -> void:
	_stage.set_coach_styles({} if _profile_is_partner else _coach_styles)
	if _partner_stage:
		_partner_stage.set_coach_styles(_coach_styles if _profile_is_partner else {})


func set_coach(id: String, locked := false, cockpit := false) -> void:
	_stage.set_coach(id, locked, cockpit)

func set_partner(run: Run, id: String, profile_player := 0) -> void:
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
	# Les deux montages changent de pilote quand la caméra change de cible.
	# La personnalisation reste sur le bus du profil de cette machine.
	_profile_is_partner = run.player_index == profile_player
	_apply_coach_styles()
	_set_driver_label(_partner_label, run.player_index)
	_set_driver_label(_driver_label, 1 - run.player_index)


func clear_partner() -> void:
	if _partner == null:
		return
	_partner = null
	_stage.companion = null
	_profile_is_partner = false
	_stage.set_coach_styles(_coach_styles)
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
	_driver_label.position = _stage.driver_label_position()
	_driver_label.scale = Vector3.ONE
	var ahead: float = _partner.road_z - run.road_z
	var respawning := _partner.phase == "respawning"
	var available := not _partner.finished and (ahead > -26.0 or respawning) and ahead < 155.0
	_partner_stage.visible = available
	_partner_effects.visible = available
	if not available:
		_partner_label.hide()
		return
	_partner_stage.position.z = -ahead
	var separation := maxf(absf(ahead) / 5.2, absf(_partner.lane_x - run.lane_x) * Road.LANE_WIDTH / 2.45)
	_partner_stage.render_run(_partner, false, _stage.daylight, _stage.camera)
	_partner_effects.position.z = -ahead
	_partner_effects.render_run(_partner, _partner_stage.coach, _partner_stage.model,
		Biomes.shoulder_color_at.bind(_partner), _partner.alien_transport_active(),
		_stage.night, _partner_stage.trailer_body)
	var spring := run.jump_scale == Run.SPRING_JUMP_SCALE or _partner.jump_scale == Run.SPRING_JUMP_SCALE
	_partner_label.visible = _partner_stage.coach.visible and (ahead > -6.0 or spring) and ahead < 75.0
	_partner_label.position = _partner_stage.driver_label_position()
	_partner_label.scale = Vector3.ONE
	# Les repères du pilote au sol resteraient minuscules sous un saut renforcé.
	if spring:
		var camera := _stage.camera
		var flight := smoothstep(Run.BALLOON_HEIGHT, 26.0, maxf(run.jump_height, _partner.jump_height))
		for label: Label3D in [_driver_label, _partner_label]:
			var distance := camera.global_position.distance_to(label.global_position)
			var extra := flight * maxf(0.0, distance / 23.0 - 1.0)
			label.scale = Vector3.ONE * (1.0 + extra)
			label.position += camera.global_basis.y * (0.92 * extra)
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
	if _stage.daylight:
		_stage.daylight.cloud_shafts_enabled = _detail > 0
	_first_chunk = -10000

func score_anchor(driver: Run, side: int) -> Vector2:
	var stage := _partner_stage if driver == _partner else _stage
	var camera := _stage.camera
	# Suivre le pivot des tonneaux et des saltos pour garder les gains de part et d’autre du bus.
	var height := float(stage.model.height)
	var pivot := stage.coach.to_global(Vector3.UP * height * 0.5)
	var center := pivot + Vector3.UP * height * 0.35
	if not stage.coach.is_visible_in_tree() or camera.is_position_behind(center):
		return Vector2.INF
	# Garder le texte du même côté à l'écran, même pendant un 360°.
	var edge := camera.global_basis.x * (side * float(stage.model.width) * 0.5)
	return camera.unproject_position(center + edge)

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
		var keep_scenery: bool = (same_run and _sequence >= run.route_sequence) \
			or (_shared_route != null and _shared_route == run.shared_route)
		var taxi_resume: bool = keep_scenery and run.boss == null and defeated != null \
			and defeated.get_instance_id() == _rendered_boss
		_course_id = run.get_instance_id()
		_shared_route = run.shared_route
		_sequence = run.sequence
		_traffic.clear()
		if keep_scenery and _next_section and _next_section.matches_route(run):
			_next_section.resume_build(run)
		else:
			_discard_next_section()
		for index: int in _chunks.keys():
			var section: Section = _chunks[index]
			# La parcelle sinistrée reste en ville le temps de la dépasser, même à une borne.
			var crash_site: bool = taxi_resume and index * Section.CHUNK == defeated.crash_lot.section_start
			if crash_site or (keep_scenery and section.matches_route(run)):
				section.resume_build(run)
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
	_props.set_night(_stage.night)
	_toll_plaza.render_run(run, _stage, showroom)
	for index: int in _chunks:
		var section: Section = _chunks[index]
		section.position.z = run.road_z - index * Section.CHUNK
		section.animate(run, _stage)
	_roadside_lights.sample(_chunks, _stage.camera, _stage.night, _detail)
	_update_props(run)
	_tire_tracks.render_run(run, _stage.camera)
	_traffic.render_run(run, _stage.camera, _stage.night, _effects.reduced_motion, _stage.daylight)
	_render_snowplows(run, showroom)
	_boss_view.render_run(run, _stage.camera, showroom, _stage.night)
	_attack_spells.render_run(run, _stage.camera, showroom, _effects.reduced_motion)
	var coach_heights := Vector2(_stage.model.height, _partner_stage.model.height) if _partner_stage != null else Vector2.ZERO
	_alien_view.render_run(run, _stage.camera, showroom, coach_heights)
	_effects.render_run(run, _stage.coach, _stage.model, Biomes.shoulder_color_at.bind(run),
		showroom or run.alien_transport_active(), _stage.night, _stage.trailer_body)
	if _partner != null:
		_render_partner(run)
	var hide_epics: bool = showroom or run.alien_transport_active()
	_epic_fauna.render_run(run, _stage.camera, hide_epics, _effects.reduced_motion)
	_epic_guardians.render_run(run, _stage.camera, hide_epics, _effects.reduced_motion, _stage, _partner_stage)
	_stage.publish_reflections(_road_paint)
	_road_paint.set_shader_parameter(&"reflection_count", _roadside_lights.reflection_count)
	if _roadside_lights.reflection_count > 0:
		_road_paint.set_shader_parameter(&"reflected_lamps", _roadside_lights.reflections)
	_publish_headlights(_stage, &"headlight_origin", &"headlight_axis")
	_publish_headlights(_partner_stage, &"partner_headlight_origin", &"partner_headlight_axis")

func _publish_headlights(stage: Stage, origin_name: StringName, axis_name: StringName) -> void:
	var source := Vector4.ZERO
	if stage != null and stage.is_visible_in_tree() and stage.lamps[0].light_energy > 0.001:
		var lamp := stage.lamps[0]
		var point := (lamp.global_position + stage.lamps[1].global_position) * 0.5
		source = Vector4(point.x, point.y, point.z, minf(1.0, lamp.light_energy / 5.6))
		RenderingServer.global_shader_parameter_set(axis_name, -stage.coach.global_basis.z.normalized())
	RenderingServer.global_shader_parameter_set(origin_name, source)

func _render_snowplows(run: Run, showroom: bool) -> void:
	var companion: Run = run.teammate()
	var first := run.snowplow
	var second := {}
	if companion != null:
		if first.is_empty():
			first = companion.snowplow
		else:
			second = companion.snowplow
	_snowplow.lamp_level = _stage.night
	_snowplow.render_run(run, first, _stage.camera, showroom, _effects.reduced_motion)
	if _second_snowplow == null and not second.is_empty():
		_second_snowplow = Snowplow.new()
		add_child(_second_snowplow)
	if _second_snowplow != null:
		_second_snowplow.lamp_level = _stage.night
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
	if _preparation_frame == frame:
		return
	_preparation_frame = frame
	# Une image peut regrouper plusieurs pas de physique. Adapter le travail aux
	# mètres réellement parcourus et plafonner même après un saut de position.
	var travel: float = maxf(0.0, run.road_z - _preparation_z)
	_preparation_z = run.road_z
	if _next_ready:
		return
	# Chaque étape commencée va à son terme.
	var fraction := fposmod(run.road_z, Section.CHUNK) / Section.CHUNK
	_advance_section(run, _next_section.preparation_budget_usec(travel, fraction))

func _advance_section(run: Run, budget: int) -> void:
	var deadline := Time.get_ticks_usec() + budget
	while Time.get_ticks_usec() < deadline:
		if _next_section.advance_build(1, deadline):
			_next_ready = true
			_remember_opening_section(run, _next_index, _next_section)
			break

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
	displaced.append_array(EpicFauna.displaced(run, "objects", _effects.reduced_motion))
	if not displaced.is_empty():
		objects = objects + displaced
	for object: Dictionary in objects:
		# La simulation réserve des motifs entiers bien au-delà des premiers tronçons visibles.
		if object.z > 245.0 or object.get("collected", false) or BossView.renders_road_object(object.type):
			continue
		var id: int = object.id
		var breakdown: bool = object.type in Run.RoadHazards.BREAKDOWNS
		var prop: MeshInstance3D = _visible_props.get(id)
		if prop == null or prop.get_meta("kind") != object.type:
			if prop:
				prop.queue_free()
			prop = _traffic.make_breakdown(object) if breakdown else _props.make_prop(object.type, object)
			if object.get("whale_pool", false):
				prop.material_override = _epic_fauna.pool_paint
			prop.set_meta("kind", object.type)
			add_child(prop)
			_visible_props[id] = prop
		if object.type == "radar":
			_props.update_radar(prop, run.radar_speed_ok(object))
		var z: float = run.road_z + object.z
		var offset: float = object.lane * run.LANE_WIDTH
		prop.position = Vector3(run.road_x(z) + offset, 0, -object.z)
		prop.rotation = Vector3(float(object.get("pitch", 0.0)),
			-atan(run.road_slope(z)) - float(object.get("yaw", 0.0)), float(object.get("roll", 0.0)))
		_props.animate_pickup(prop, object.type, run.time, z, _effects.reduced_motion)
		if breakdown or object.get("shoulder", false):
			prop.position.y += TerrainGrid.road_height(offset, z, run)
		# Les nouveaux modèles peints épousent la route dans leur shader.
		if breakdown or not Run.RoadHazards.DEFINITIONS.has(object.type):
			Biomes.bend_rigid(prop, _stage.camera)
		if object.type in ["cone", "barrier", "jackie_hotdog"]:
			# Le pivot de ces modèles ne coïncide pas avec leur base.
			prop.translate_object_local(Vector3.DOWN * prop.get_aabb().position.y)
		prop.position.y += float(object.get("height", 0.0))
		if breakdown:
			prop.get_node("BreakdownSmoke").render_puffs(run.time, id, _effects.reduced_motion)
			if prop is TrafficModels:
				prop.set_nearby(TrafficView.is_nearby(prop, _stage.camera))
				_traffic.update_car_indicators(prop, object, run.time, _effects.reduced_motion)
		elif prop is RoadCreature:
			prop.animate(run.time, id, object.z, object.get("yaw", 0.0), _effects.reduced_motion)
		elif object.type == Run.RoadHazards.COW_PAT:
			prop.get_node("CowPatFlies").render_swarm(run.time, id, _effects.reduced_motion)
		seen[id] = true
	for id: int in _visible_props.keys():
		if not seen.has(id):
			_visible_props[id].queue_free()
			_visible_props.erase(id)
	if not _effects.reduced_motion:
		_react_to_contacts(run)


func _react_to_contacts(run: Run) -> void:
	# Les deux pilotes ont leur propre horloge. Un second choc relance le geste.
	var partner = run.teammate()
	if run.impacts.is_empty() and (partner == null or partner.impacts.is_empty()):
		return
	var progress := {}
	for driver in [run, partner]:
		if driver == null:
			continue
		for hit in driver.impacts:
			if not hit.has("object_id") or not _visible_props.has(hit.object_id):
				continue
			var p: float = (driver.time - hit.start) / hit.duration
			if p >= 0.0 and p < progress.get(hit.object_id, 1.0):
				progress[hit.object_id] = p
	for id in progress:
		var prop: MeshInstance3D = _visible_props[id]
		var p: float = progress[id]
		var recoil := sin(4.0 * PI * p) * (1.0 - p) * (1.0 - p)
		if prop is RoadCreature:
			prop.startle(p)
		else:
			match prop.get_meta("kind"):
				"trash_bin", "washing_machine":
					var tilt := 0.32 * recoil
					prop.rotation.x -= tilt
					prop.position.y += absf(sin(tilt)) * prop.mesh.get_aabb().size.z * 0.5
				"tree_trunk", "fallen_fir", "branch":
					prop.rotation.z += 0.19 * recoil
					prop.position.y += 0.29 * absf(recoil)
				"rockfall", "boulder":
					prop.position.z -= 0.10 * recoil
