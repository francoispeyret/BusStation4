extends Node3D

const Models := preload("res://view/boss_models.gd")
const CoachShield := preload("res://view/coach_shield.gd")
const TaxiModel := preload("res://view/taxi_model.gd")
const BossActor := preload("res://view/boss_actor.gd")
const SpiderActor := preload("res://view/spider_view.gd")
const MichuActor := preload("res://view/michu_view.gd")
const SnowplowActor := preload("res://view/snowplow_boss_view.gd")
const JackieActor := preload("res://view/jackie_view.gd")
const Jackie := preload("res://arcade/bosses/jackie.gd")
const SurferActor := preload("res://view/surfer_view.gd")
const SurferBall := preload("res://view/surfer_ball_mesh.gd")
const Gwen := preload("res://arcade/bosses/gwen.gd")
const GwenActor := preload("res://view/gwen_view.gd")
const Taxi := preload("res://arcade/bosses/taxi.gd")
const CrashSet := preload("res://view/boss_crash.gd")
const SMOKE_SHADER := preload("res://view/engine_smoke.gdshader")
const BICYCLE_MARK := "boss_bicycle"

var reduced_motion := false
var _fx := preload("res://view/boss_fx.gd").new()
var _boss_instance := 0
var _actor: BossActor
var _marks: Dictionary[int, Node3D] = {}
var _projectiles: Dictionary[int, Node3D] = {}
var _landings: Dictionary[int, Node3D] = {}


func _init() -> void:
	name = "BossEncounter"
	add_child(_fx)


static func renders_road_object(kind: String) -> bool:
	return kind == BICYCLE_MARK or kind == Jackie.DISCO_BALL


func render_run(run, camera: Camera3D, showroom: bool, lamp_level := 0.0) -> void:
	var boss = run.boss_for_scenery()
	if boss == null or showroom:
		_clear()
		return
	if _boss_instance != boss.get_instance_id():
		_clear()
		_boss_instance = boss.get_instance_id()
		_actor = _make_actor(boss.id)
		if _actor:
			add_child(_actor)
	_fx.start(lamp_level, reduced_motion)
	if not boss is Jackie:
		_fx.damage(run, boss, camera)
	if not _actor:
		_fx.end_frame()
		return
	_actor.lamp_level = lamp_level
	_actor.render_boss(run, boss, camera, reduced_motion)
	_render_road_marks(run, camera, boss.active)
	_render_projectiles(run, camera, boss.projectiles)
	_fx.end_frame()


func _clear() -> void:
	_fx.hide()
	if _actor:
		_actor.hide()
		_actor.queue_free()
		_actor = null
	_remove_unseen(_marks, {})
	_remove_unseen(_projectiles, {})
	_remove_unseen(_landings, {})
	_boss_instance = 0


func _make_actor(id: String) -> BossActor:
	match id:
		"nyc_taxi":
			return TaxiActor.new()
		"mechanical_spider":
			return SpiderActor.new()
		MichuActor.Michu.ID:
			return MichuActor.new()
		"snowplow":
			return SnowplowActor.new()
		"jackie_tuning":
			return JackieActor.new(_fx)
		"surfer":
			return SurferActor.new()
		Gwen.ID:
			return GwenActor.new()
	return null


func _render_road_marks(run, camera: Camera3D, active: bool) -> void:
	var seen := {}
	if active:
		for object: Dictionary in run.objects:
			if object.type != BICYCLE_MARK or object.get("collected", false):
				continue
			var id: int = object.id
			var mark: Node3D = _marks.get(id)
			if not mark:
				mark = Models.bicycle_mark()
				add_child(mark)
				_marks[id] = mark
			# Mettre la peinture au-dessus des autres marquages de chaussée.
			mark.transform = BossActor.road_pose(run.road_z, object.lane, object.z, 0.035, camera)
			seen[id] = true
	_remove_unseen(_marks, seen)


func _render_projectiles(run, camera: Camera3D, projectiles: Array[Dictionary]) -> void:
	var seen := {}
	var warned := {}
	for projectile in projectiles:
		var id: int = projectile.id
		var prop: Node3D = _projectiles.get(id)
		if not prop:
			prop = _make_projectile(projectile.kind)
			if not prop:
				continue
			add_child(prop)
			_projectiles[id] = prop
		prop.transform = BossActor.road_pose(run.road_z, projectile.lane,
			run.boss_relative_z(projectile.z), projectile.height, camera)
		if not reduced_motion:
			var progress: float = projectile.progress
			if projectile.kind == "bicycle":
				prop.rotate_object_local(Vector3.UP, 0.55 * sin(PI * progress))
				prop.rotate_object_local(Vector3.BACK, -0.34 + 0.88 * progress)
			elif projectile.kind in ["snowball", "surfer_ball"]:
				prop.rotate_object_local(Vector3.RIGHT, TAU * progress)
			else:
				prop.rotate_object_local(Vector3.BACK, 0.34 * sin(TAU * progress))
		if projectile.kind == "michu_stop" and not reduced_motion:
			(_actor as MichuActor).launch_sign(prop, projectile.id, run.boss.attack_elapsed)
		if projectile.kind == "hotdog":
			(_actor as TaxiActor)._taxi.launch_projectile(prop, projectile)
		if projectile.kind == "surfer_ball" and not projectile.returning:
			var surfer := _actor as SurferActor
			if surfer != null:
				# Raccorde le départ du ballon à la main avant de rejoindre son arc.
				var flight := smoothstep(0.0, 0.22, projectile.progress)
				prop.global_position = surfer.hand_world_position().lerp(prop.global_position, flight)
			_render_ball_landing(run, camera, projectile)
			warned[id] = true
		_fx.projectile(projectile, prop.position)
		seen[id] = true
	_remove_unseen(_projectiles, seen)
	_remove_unseen(_landings, warned)


func _make_projectile(kind: String) -> Node3D:
	match kind:
		"hotdog":
			return Models.hotdog()
		"bicycle":
			return Models.bicycle()
		"michu_stop":
			return MichuActor.stop_sign()
		"snowball":
			return SnowplowActor.make_snowball()
		"surfer_ball":
			var ball := MeshInstance3D.new()
			ball.mesh = SurferBall.projectile()
			ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			return ball
	return null


static func ball_landing_marker() -> MeshInstance3D:
	var marker := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.94
	ring.outer_radius = 1.10
	ring.rings = 28
	ring.ring_segments = 5
	marker.mesh = ring
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker.material_override = paint
	return marker


func _render_ball_landing(run, camera: Camera3D, shot: Dictionary) -> void:
	var marker: MeshInstance3D = _landings.get(shot.id)
	if marker == null:
		marker = ball_landing_marker()
		_landings[shot.id] = marker
		add_child(marker)
	marker.transform = BossActor.road_pose(run.road_z, shot.target_lane,
		run.boss_relative_z(shot.target_z), 0.058, camera)
	var growth := 1.0 if reduced_motion else lerpf(1.48, 1.0, shot.progress)
	marker.scale = Vector3(growth, 0.40, growth)
	var paint := marker.material_override as StandardMaterial3D
	paint.albedo_color = Color("#ffdb8d").lerp(Color("#ff8558"), shot.progress)


func _remove_unseen(nodes: Dictionary[int, Node3D], seen: Dictionary) -> void:
	for id in nodes.keys():
		if not seen.has(id):
			nodes[id].hide()
			nodes[id].queue_free()
			nodes.erase(id)


class TaxiActor extends BossActor:
	const TAXI_SCALE := TaxiModel.SIZE
	# Conserver la distance de tir malgré la longueur de la nouvelle caisse.
	const CENTRE_OFFSET := TaxiModel.OUTLET.z - Taxi.TAXI_REAR_OFFSET
	const SHIELD_SCALE := Vector3(7.7, 5.0, 2.5)
	const GAS_INTERVAL := 0.18
	const GAS_LIFETIME := 0.64
	const HIT_INTERVAL := 0.060
	const HIT_LIFETIME := 1.00
	const HIT_PUFFS := 7
	const TAILPIPES := [Vector3(-0.129, 0.264, 2.809), Vector3(0.129, 0.264, 2.809)]
	const REAR_WHEELS := [Vector3(-1.04 * TAXI_SCALE.x, 0.25, 1.60 * TAXI_SCALE.z),
		Vector3(1.04 * TAXI_SCALE.x, 0.25, 1.60 * TAXI_SCALE.z)]
	const SKID_SECONDS := 0.56
	const SKID_INTERVAL := 0.039
	const SKID_SAMPLES := ceili(SKID_SECONDS / SKID_INTERVAL)

	var _taxi := TaxiModel.new()
	var _shield: MeshInstance3D
	var _shield_paint: StandardMaterial3D
	var _gas := MultiMeshInstance3D.new()
	var _skid := MultiMeshInstance3D.new()
	var _tire_marks := MultiMeshInstance3D.new()
	var _warning := Node3D.new()
	var _warning_paint := StandardMaterial3D.new()
	var _warning_line_mesh := BoxMesh.new()
	var _warning_fill := StandardMaterial3D.new()
	var _warning_area := PlaneMesh.new()
	var _crash: CrashSet

	func _ready() -> void:
		name = "NewYorkTaxi"
		add_child(_taxi)
		_shield = CoachShield.make_panel()
		_shield.name = "TaxiShield"
		_shield_paint = _shield.material_override as StandardMaterial3D
		_shield.hide()
		add_child(_shield)
		_make_gas()
		_make_skid()
		_make_warning()

	func render_boss(run, boss, camera: Camera3D, reduced_motion: bool) -> void:
		if not boss.active:
			_render_crash(run, boss, camera, reduced_motion)
			return
		var entrance: float = boss.entrance_progress
		var relative_z: float = run.boss_relative_z(boss.z) + CENTRE_OFFSET
		var pose := _entry_pose(run.road_z, relative_z, entrance, camera, reduced_motion) if entrance < 1.0 \
			else road_pose(run.road_z, boss.lane, relative_z, 0.0, camera)
		var drift := _drift_fraction(entrance * Taxi.ENTRANCE_SECONDS)
		_set_taxi_pose(pose, run, boss, reduced_motion, sin(PI * drift))
		_render_skid(run, boss, camera, reduced_motion)
		_render_gas(run.time, run.time - boss.last_hit_at, true, reduced_motion)
		_render_shield(run, boss, camera, reduced_motion)
		_render_warning(run, boss, camera, reduced_motion)

	func _render_shield(run, boss, camera: Camera3D, reduced_motion: bool) -> void:
		_shield.visible = boss.invulnerability > 0.0
		if not _shield.visible:
			return
		var pose := road_pose(run.road_z, boss.lane,
			run.boss_relative_z(boss.z - Taxi.SHIELD_REAR_OFFSET), Taxi.SHIELD_HEIGHT, camera)
		# Les bandes et le dôme sont ceux du bouclier du bus, orientés vers l'arrière.
		pose.basis *= Basis(Vector3.UP, PI) * Basis.from_scale(SHIELD_SCALE)
		pose.origin -= pose.basis * CoachShield.CENTRE
		_shield.transform = pose
		# Laisser lire la charge du coffre à travers le verre, surtout de nuit.
		_shield_paint.albedo_color.a = 0.80 if reduced_motion else 0.78 + 0.06 * cos((run.time - boss.last_hit_at) * TAU)

	func _render_warning(run, boss, camera: Camera3D, reduced_motion: bool) -> void:
		_warning.visible = boss.attack_warning > 0.0
		if not _warning.visible:
			return
		var strength := 1.0 if reduced_motion else 1.0 - 0.45 * smoothstep(0.0, 0.7, boss.attack_warning)
		_warning_paint.albedo_color = Color(1.0, 0.27, 0.12, strength)
		_warning_fill.albedo_color = Color(1.0, 0.16, 0.035, 0.24 * strength)
		var lanes: Array[float] = boss.attack_target_lanes
		while _warning.get_child_count() < lanes.size():
			_add_reticle()
		for i in _warning.get_child_count():
			var reticle := _warning.get_child(i) as Node3D
			reticle.visible = i < lanes.size()
			if reticle.visible:
				reticle.transform = road_pose(run.road_z, lanes[i],
					run.boss_relative_z(9.0 + boss.attack_target_offset_z), 0.065, camera)

	func _set_taxi_pose(pose: Transform3D, run, boss: Taxi, reduced_motion: bool, drift: float) -> void:
		_taxi.transform = pose
		_taxi.animate(run, boss, drift, lamp_level, reduced_motion)
		_gas.transform = pose

	static func _entry_pose(road_z: float, taxi_z: float, progress: float, camera: Camera3D,
			reduced_motion: bool, trail_z := 0.0) -> Transform3D:
		return turning_approach(road_z, taxi_z, progress * Taxi.ENTRANCE_SECONDS, Taxi.ENTRANCE_DRIFT_AT,
			Taxi.ENTRANCE_SECONDS, camera, reduced_motion, trail_z)

	static func _drift_fraction(elapsed: float) -> float:
		return clampf((elapsed - Taxi.ENTRANCE_DRIFT_AT) / (Taxi.ENTRANCE_SECONDS - Taxi.ENTRANCE_DRIFT_AT), 0.0, 1.0)

	func _render_skid(run, boss, camera: Camera3D, reduced_motion: bool) -> void:
		var t: float = boss.entrance_progress
		var elapsed := t * Taxi.ENTRANCE_SECONDS
		var count := 0
		var marks := 0
		if elapsed > Taxi.ENTRANCE_DRIFT_AT and t < 1.0 and not reduced_motion:
			var pace: float = run.speed / 3.6
			for i in SKID_SAMPLES:
				var age := i * SKID_INTERVAL
				var source := t - age / Taxi.ENTRANCE_SECONDS
				var drift := _drift_fraction(source * Taxi.ENTRANCE_SECONDS)
				var strength := smoothstep(0.025, 0.18, drift) * (1.0 - smoothstep(0.58, 0.77, drift))
				if strength <= 0.01:
					continue
				var relative_z: float = run.boss_relative_z(boss.z) + CENTRE_OFFSET
				var pose := _entry_pose(run.road_z, relative_z, source, camera, reduced_motion, -age * pace)
				var previous := _entry_pose(run.road_z, relative_z, source - SKID_INTERVAL / Taxi.ENTRANCE_SECONDS,
					camera, reduced_motion, -(age + SKID_INTERVAL) * pace)
				for side in REAR_WHEELS.size():
					var wheel: Vector3 = REAR_WHEELS[side]
					var seed_value := fposmod(0.618034 * (i + 1 + side * 7), 1.0)
					var center := pose * wheel + Vector3.UP * age * (0.5 + seed_value * 1.6)
					_skid.multimesh.set_instance_transform(count, Transform3D(Basis.IDENTITY, center))
					_skid.multimesh.set_instance_custom_data(count, Color(age / SKID_SECONDS, seed_value, 0.47, strength))
					count += 1
					var paint := strength * (1.0 - smoothstep(0.21, SKID_SECONDS, age))
					_draw_tire_mark(marks, previous * wheel, pose * wheel, camera, paint)
					marks += 1
		_skid.multimesh.visible_instance_count = count
		_tire_marks.multimesh.visible_instance_count = marks

	func _draw_tire_mark(index: int, start: Vector3, end: Vector3, camera: Camera3D, strength: float) -> void:
		start.y = Biomes.ground_bend(start, camera) + 0.022
		end.y = Biomes.ground_bend(end, camera) + 0.022
		var span := end - start
		var length := span.length()
		var direction := span if length > 0.0001 else Vector3.FORWARD
		var basis := Basis.looking_at(direction, Vector3.UP) * Basis.from_scale(Vector3(0.40, 0.011, length + 0.08))
		_tire_marks.multimesh.set_instance_transform(index, Transform3D(basis, 0.5 * (start + end)))
		_tire_marks.multimesh.set_instance_color(index, Color(0.08, 0.07, 0.09, strength * 0.54))

	func _render_crash(run, boss: Taxi, camera: Camera3D, reduced_motion: bool) -> void:
		if not _crash:
			_crash = CrashSet.new()
			add_child(_crash)
		_shield.hide()
		_warning.hide()
		var scene_elapsed := boss.exit_progress * boss.outro_seconds
		var elapsed := maxf(scene_elapsed, run.time - boss.defeated_at) if boss.exit_progress == 1.0 else scene_elapsed
		var impact_age := elapsed - Taxi.CRASH_AT
		var side := float(boss.crash_side)
		var tower_pose := boss.crash_lot.pose_at(run.road_z)
		_crash.render_set(tower_pose, impact_age, side, reduced_motion, camera)
		_render_outro_skid(run, boss, camera, elapsed, reduced_motion)
		_taxi.visible = impact_age < 0.20
		_gas.visible = _taxi.visible
		if _taxi.visible:
			_set_taxi_pose(_outro_pose(run.road_z, boss, elapsed, camera, reduced_motion),
				run, boss, reduced_motion, -side * smoothstep(0.0, 0.6, elapsed))
			_render_gas(run.time, run.time - boss.last_hit_at, impact_age < 0.0, reduced_motion)

	static func _outro_pose(road_z: float, boss: Taxi, elapsed: float, camera: Camera3D, reduced_motion: bool) -> Transform3D:
		var path := boss.outro_taxi_pose(elapsed)
		var origin := Vector3(path.x, 0.0, road_z - path.z)
		var drift := smoothstep(0.18, Taxi.CRASH_AT, elapsed)
		origin += Vector3(sin(path.y), 0.0, -cos(path.y)) * CENTRE_OFFSET * (1.0 - drift)
		var impact := smoothstep(0.0, 0.20, elapsed - Taxi.CRASH_AT)
		origin.y = Biomes.ground_bend(origin, camera) + (0.25 if reduced_motion else 0.62) * drift
		var bank := (0.08 * drift + 0.17 * impact) * (0.36 if reduced_motion else 1.0)
		var basis := Basis.from_euler(Vector3(-0.06 * drift + 0.14 * impact, -path.y, boss.crash_side * bank))
		return Transform3D(basis, origin)

	func _render_outro_skid(run, boss: Taxi, camera: Camera3D, elapsed: float, reduced_motion: bool) -> void:
		var marks := 0
		var puffs := 0
		for i in SKID_SAMPLES:
			var age := float(i) * SKID_INTERVAL
			var time := elapsed - age
			if time < 0.15 or time >= Taxi.CRASH_AT:
				continue
			var strength := smoothstep(0.15, 0.65, time) * (1.0 - smoothstep(0.10, SKID_SECONDS, age))
			var pose := _outro_pose(run.road_z, boss, time, camera, reduced_motion)
			var previous := _outro_pose(run.road_z, boss, time - SKID_INTERVAL, camera, reduced_motion)
			for i_wheel in REAR_WHEELS.size():
				var wheel: Vector3 = REAR_WHEELS[i_wheel]
				var track := pose * wheel
				var z: float = run.road_z - track.z
				if absf(track.x - Road.road_x(z)) > run.drivable_half_width - 0.20:
					continue
				_draw_tire_mark(marks, previous * wheel, track, camera, strength * 0.72)
				marks += 1
				if not reduced_motion:
					track.y += 1.8 * age
					_skid.multimesh.set_instance_transform(puffs, Transform3D(Basis.IDENTITY, track))
					_skid.multimesh.set_instance_custom_data(puffs, Color(age / SKID_SECONDS,
						fposmod(0.618 * (i + i_wheel + 1), 1.0), 0.42, strength * 0.62))
					puffs += 1
		_tire_marks.multimesh.visible_instance_count = marks
		_skid.multimesh.visible_instance_count = puffs

	func _make_gas() -> void:
		var smoke := ShaderMaterial.new()
		smoke.shader = SMOKE_SHADER
		smoke.set_shader_parameter("exhaust", true)
		smoke.set_shader_parameter("tint", Color("#b8c5d5"))
		smoke.set_shader_parameter("size_scale", 1.24)
		var particles := MultiMesh.new()
		particles.transform_format = MultiMesh.TRANSFORM_3D
		particles.use_custom_data = true
		particles.mesh = QuadMesh.new()
		particles.instance_count = TAILPIPES.size() * (ceili(GAS_LIFETIME / GAS_INTERVAL) + HIT_PUFFS)
		particles.visible_instance_count = 0
		particles.custom_aabb = AABB(Vector3(-9.0, -2.0, 0.0), Vector3(18.0, 10.0, 22.0))
		_gas.name = "TwinExhaust"
		_gas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_gas.material_override = smoke
		_gas.multimesh = particles
		add_child(_gas)

	func _make_skid() -> void:
		var smoke := ShaderMaterial.new()
		smoke.shader = SMOKE_SHADER
		smoke.set_shader_parameter("tint", Color("#ccd7db"))
		smoke.set_shader_parameter("size_scale", 1.70)
		smoke.set_shader_parameter("opacity", 0.68)
		var particles := MultiMesh.new()
		particles.transform_format = MultiMesh.TRANSFORM_3D
		particles.use_custom_data = true
		particles.mesh = QuadMesh.new()
		particles.instance_count = SKID_SAMPLES * REAR_WHEELS.size()
		particles.visible_instance_count = 0
		_skid.name = "TireSmoke"
		_skid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_skid.material_override = smoke
		_skid.multimesh = particles
		add_child(_skid)
		var paint := StandardMaterial3D.new()
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.vertex_color_use_as_albedo = true
		var marks := MultiMesh.new()
		marks.transform_format = MultiMesh.TRANSFORM_3D
		marks.use_colors = true
		marks.mesh = BoxMesh.new()
		marks.instance_count = particles.instance_count
		marks.visible_instance_count = 0
		_tire_marks.name = "TireMarks"
		_tire_marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_tire_marks.material_override = paint
		_tire_marks.multimesh = marks
		add_child(_tire_marks)

	func _render_gas(time: float, hit_age: float, active: bool, reduced_motion: bool) -> void:
		_gas.visible = not reduced_motion
		if reduced_motion:
			return
		var count := 0
		for i in TAILPIPES.size():
			var outlet: Vector3 = TAILPIPES[i]
			outlet *= TAXI_SCALE
			if active:
				var cycle := time + GAS_INTERVAL * 0.5 * i
				var tick := floori(cycle / GAS_INTERVAL)
				for j in ceili(GAS_LIFETIME / GAS_INTERVAL):
					var age := cycle - (tick - j) * GAS_INTERVAL
					if age < GAS_LIFETIME:
						_place_puff(count, outlet, age, GAS_LIFETIME, tick - j, false)
						count += 1
			for j in HIT_PUFFS:
				var age := hit_age - j * HIT_INTERVAL
				if age >= 0 and age < HIT_LIFETIME:
					_place_puff(count, outlet, age, HIT_LIFETIME, j * 2 + i, true)
					count += 1
		_gas.multimesh.visible_instance_count = count

	func _place_puff(index: int, outlet: Vector3, age: float, lifetime: float, serial: int, burst: bool) -> void:
		var seed_value := fposmod(0.618034 * serial, 1.0)
		var spread := (0.75 + seed_value * 0.9) if burst else 0.48
		var side := signf(outlet.x)
		var center := outlet + Vector3(side * age * spread,
			age * (1.0 + 0.8 * seed_value), age * (7.3 + 3.5 * seed_value))
		_gas.multimesh.set_instance_transform(index, Transform3D(Basis.IDENTITY, center))
		_gas.multimesh.set_instance_custom_data(index,
			Color(age / lifetime, seed_value, 0.95 if burst else 0.0, 0.78 if burst else 0.30))

	func _make_warning() -> void:
		_warning_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_warning_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_warning.name = "HotdogTarget"
		_warning_line_mesh.size = Vector3(0.68, 0.015, 0.16)
		_warning_fill.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_warning_fill.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_warning_fill.render_priority = -1
		_warning_area.size = Vector2(Road.LANE_WIDTH - 0.22, 3.24)
		add_child(_warning)

	func _add_reticle() -> void:
		var reticle := Node3D.new()
		var area := MeshInstance3D.new()
		area.mesh = _warning_area
		area.material_override = _warning_fill
		area.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		reticle.add_child(area)
		for x: float in [-Road.LANE_WIDTH * 0.5, Road.LANE_WIDTH * 0.5]:
			for z: float in [-1.62, 1.62]:
				_warning_line(reticle, Vector3(x - signf(x) * 0.34, 0, z), 0.0)
				_warning_line(reticle, Vector3(x - signf(x) * 0.08, 0, z - signf(z) * 0.34), PI * 0.5)
		_warning.add_child(reticle)

	func _warning_line(reticle: Node3D, center: Vector3, angle: float) -> void:
		var part := MeshInstance3D.new()
		part.mesh = _warning_line_mesh
		part.material_override = _warning_paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.position = center
		part.rotation.y = angle
		reticle.add_child(part)
