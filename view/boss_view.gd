extends Node3D

const Models := preload("res://view/boss_models.gd")
const Road := preload("res://arcade/road.gd")
const CoachShield := preload("res://view/coach_shield.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const Taxi := preload("res://arcade/bosses/taxi.gd")
const CrashSet := preload("res://view/boss_crash.gd")
const Shadows := preload("res://view/scenery_shadows.gd")
const SMOKE_SHADER := preload("res://view/engine_smoke.gdshader")
const BICYCLE_MARK := "boss_bicycle"

var reduced_motion := false
var _boss_instance := 0
var _actor: BossActor
var _marks: Dictionary[int, Node3D] = {}
var _projectiles: Dictionary[int, Node3D] = {}


func _init() -> void:
	name = "BossEncounter"


static func is_road_mark(kind: String) -> bool:
	return kind == BICYCLE_MARK


func render_run(run, camera: Camera3D, showroom: bool) -> void:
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
	if not _actor:
		return
	_actor.render_boss(run, boss, camera, reduced_motion)
	_render_road_marks(run, camera, boss.active)
	_render_projectiles(run, camera, boss.projectiles)


func _clear() -> void:
	if _actor:
		_actor.hide()
		_actor.queue_free()
		_actor = null
	_remove_unseen(_marks, {})
	_remove_unseen(_projectiles, {})
	_boss_instance = 0


func _make_actor(id: String) -> BossActor:
	match id:
		"nyc_taxi":
			return TaxiActor.new()
	return null


func _render_road_marks(run, camera: Camera3D, active: bool) -> void:
	var seen := {}
	if active:
		for object: Dictionary in run.objects:
			if not is_road_mark(object.type) or object.get("collected", false) or object.z < -14:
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
	for projectile in projectiles:
		var id: int = projectile.id
		var prop: Node3D = _projectiles.get(id)
		if not prop:
			prop = _make_projectile(projectile.kind)
			if not prop:
				continue
			add_child(prop)
			_projectiles[id] = prop
		prop.transform = BossActor.road_pose(run.road_z, projectile.lane, projectile.z, projectile.height, camera)
		if not reduced_motion:
			var progress: float = projectile.progress
			if projectile.kind == "bicycle":
				prop.rotate_object_local(Vector3.UP, 0.55 * sin(PI * progress))
				prop.rotate_object_local(Vector3.BACK, -0.34 + 0.88 * progress)
			else:
				prop.rotate_object_local(Vector3.BACK, 0.34 * sin(TAU * progress))
		seen[id] = true
	_remove_unseen(_projectiles, seen)


func _make_projectile(kind: String) -> Node3D:
	match kind:
		"hotdog":
			return Models.hotdog()
		"bicycle":
			return Models.bicycle()
	return null


func _remove_unseen(nodes: Dictionary[int, Node3D], seen: Dictionary) -> void:
	for id in nodes.keys():
		if not seen.has(id):
			nodes[id].hide()
			nodes[id].queue_free()
			nodes.erase(id)


class BossActor extends Node3D:
	func render_boss(_run, _boss, _camera: Camera3D, _reduced_motion: bool) -> void:
		pass

	static func road_pose(road_z: float, lane: float, z: float, height: float, camera: Camera3D) -> Transform3D:
		var absolute_z := road_z + z
		var origin := Vector3(Road.road_x(absolute_z) + lane * Road.LANE_WIDTH, 0.0, -z)
		origin.y = height + Biomes.ground_bend(origin, camera)
		var forward := Vector3(Road.road_slope(absolute_z), 0.0, -1.0)
		var gradient := Biomes.ground_bend_gradient(origin, camera)
		forward.y = gradient.dot(forward)
		return Transform3D(Basis.looking_at(forward, Vector3.UP - gradient), origin)


class TaxiActor extends BossActor:
	const TAXI_SCALE := Vector3(6.887, 3.15, 1.9)
	const SHIELD_SCALE := Vector3(8.4, 5.0, 2.5)
	# Le toit doit rester sous la crête de la chaussée au début de l'approche.
	const ENTRANCE_START_Z := 260.0
	const DRIFT_START_Z := 51.0
	const TOWER_OFFSET := 17.5
	const GAS_INTERVAL := 0.18
	const GAS_LIFETIME := 0.64
	const HIT_INTERVAL := 0.060
	const HIT_LIFETIME := 1.00
	const HIT_PUFFS := 7
	const TAILPIPES := [Vector3(-0.60, 0.37, 2.77), Vector3(0.60, 0.37, 2.77)]
	const REAR_WHEELS := [Vector3(-1.04 * TAXI_SCALE.x, 0.25, 1.60 * TAXI_SCALE.z),
		Vector3(1.04 * TAXI_SCALE.x, 0.25, 1.60 * TAXI_SCALE.z)]
	const SKID_SECONDS := 0.56
	const SKID_INTERVAL := 0.039
	const SKID_SAMPLES := ceili(SKID_SECONDS / SKID_INTERVAL)

	var _taxi := Models.taxi()
	var _shield: MeshInstance3D
	var _shield_paint: StandardMaterial3D
	var _gas := MultiMeshInstance3D.new()
	var _skid := MultiMeshInstance3D.new()
	var _tire_marks := MultiMeshInstance3D.new()
	var _warning := Node3D.new()
	var _warning_paint := StandardMaterial3D.new()
	var _warning_line_mesh := BoxMesh.new()
	var _crash: CrashSet
	var _flashed_hit_at := -INF

	func _ready() -> void:
		name = "NewYorkTaxi"
		add_child(_taxi)
		Shadows.attach_to_prop(_taxi)
		_shield = CoachShield.make_panel()
		_shield.name = "TaxiShield"
		_shield_paint = _shield.material_override as StandardMaterial3D
		_shield.hide()
		add_child(_shield)
		_make_gas()
		_make_skid()
		_make_warning()

	func render_boss(run, boss, camera: Camera3D, reduced_motion: bool) -> void:
		_flash_hit(boss.last_hit_at)
		if not boss.active:
			_render_crash(run, boss, camera, reduced_motion)
			return
		var entrance: float = boss.entrance_progress
		var pose := _entry_pose(run.road_z, boss.z, entrance, camera, reduced_motion) if entrance < 1.0 \
			else road_pose(run.road_z, boss.lane, boss.z, 0.0, camera)
		_set_taxi_pose(pose)
		_render_skid(run, boss, camera, reduced_motion)
		_render_gas(run.time, run.time - boss.last_hit_at, true)
		_render_shield(run, boss, camera, reduced_motion)
		_render_warning(run, boss, camera, reduced_motion)

	func _flash_hit(hit_at: float) -> void:
		if hit_at < 0.0 or hit_at <= _flashed_hit_at:
			return
		_flashed_hit_at = hit_at
		Models.set_taxi_flash(_taxi, true)
		if not RenderingServer.frame_post_draw.is_connected(_clear_hit_flash):
			RenderingServer.frame_post_draw.connect(_clear_hit_flash, CONNECT_ONE_SHOT)

	func _clear_hit_flash() -> void:
		Models.set_taxi_flash(_taxi, false)

	func _render_shield(run, boss, camera: Camera3D, reduced_motion: bool) -> void:
		_shield.visible = boss.invulnerability > 0.0
		if not _shield.visible:
			return
		var pose := road_pose(run.road_z, boss.lane, boss.z - Taxi.SHIELD_REAR_OFFSET, Taxi.SHIELD_HEIGHT, camera)
		# Les bandes et le dôme sont ceux du bouclier du bus, orientés vers l'arrière.
		pose.basis *= Basis(Vector3.UP, PI) * Basis.from_scale(SHIELD_SCALE)
		pose.origin -= pose.basis * CoachShield.CENTRE
		_shield.transform = pose
		_shield_paint.albedo_color.a = 1.0 if reduced_motion else 0.94 + 0.06 * cos((run.time - boss.last_hit_at) * TAU)

	func _render_warning(run, boss, camera: Camera3D, reduced_motion: bool) -> void:
		_warning.visible = boss.attack_warning > 0.0
		if not _warning.visible:
			return
		var strength := 1.0 if reduced_motion else 1.0 - 0.45 * smoothstep(0.0, 0.7, boss.attack_warning)
		_warning_paint.albedo_color = Color(1.0, 0.28, 0.19, strength)
		var lanes: Array[float] = boss.attack_target_lanes
		while _warning.get_child_count() < lanes.size():
			_add_reticle()
		for i in _warning.get_child_count():
			var reticle := _warning.get_child(i) as Node3D
			reticle.visible = i < lanes.size()
			if reticle.visible:
				reticle.transform = road_pose(run.road_z, lanes[i], 9.0, 0.065, camera)

	func _set_taxi_pose(pose: Transform3D) -> void:
		_taxi.transform = Transform3D(pose.basis * Basis.from_scale(TAXI_SCALE), pose.origin)
		_gas.transform = pose

	static func _entry_pose(road_z: float, taxi_z: float, progress: float, camera: Camera3D,
			reduced_motion: bool, trail_z := 0.0) -> Transform3D:
		var elapsed := progress * Taxi.ENTRANCE_SECONDS
		var approach := minf(elapsed / Taxi.ENTRANCE_DRIFT_AT, 1.0)
		var drift := _drift_fraction(elapsed)
		var coasting := 1.0 - pow(1.0 - drift, 2.6)
		var swing := sin(PI * smoothstep(0.0, 1.0, drift))
		var lane := -0.74 * swing * swing
		var z := lerpf(ENTRANCE_START_Z, DRIFT_START_Z, approach) + (taxi_z - DRIFT_START_Z) * coasting + trail_z
		var pose := road_pose(road_z, lane, z, 0.0, camera)
		var movement := 0.48 if reduced_motion else 1.0
		# Le taxi vient de face avant de se remettre dans le sens du bus.
		var yaw := PI * (1.0 - smoothstep(0.0, 0.89, drift))
		yaw -= 0.19 * sin(PI * smoothstep(0.68, 1.0, drift)) * movement
		var lean := Basis.from_euler(Vector3(0.0, yaw, -0.10 * swing * movement))
		return Transform3D(pose.basis * lean, pose.origin)

	static func _drift_fraction(elapsed: float) -> float:
		return clampf((elapsed - Taxi.ENTRANCE_DRIFT_AT) / (Taxi.ENTRANCE_SECONDS - Taxi.ENTRANCE_DRIFT_AT), 0.0, 1.0)

	func _render_skid(run, boss, camera: Camera3D, reduced_motion: bool) -> void:
		var t: float = boss.entrance_progress
		var elapsed := t * Taxi.ENTRANCE_SECONDS
		var count := 0
		var marks := 0
		if elapsed > Taxi.ENTRANCE_DRIFT_AT and t < 1.0:
			var pace: float = run.speed / 3.6
			for i in SKID_SAMPLES:
				var age := i * SKID_INTERVAL
				var source := t - age / Taxi.ENTRANCE_SECONDS
				var drift := _drift_fraction(source * Taxi.ENTRANCE_SECONDS)
				var strength := smoothstep(0.025, 0.18, drift) * (1.0 - smoothstep(0.58, 0.77, drift))
				if strength <= 0.01:
					continue
				var pose := _entry_pose(run.road_z, boss.z, source, camera, reduced_motion, -age * pace)
				var previous := _entry_pose(run.road_z, boss.z, source - SKID_INTERVAL / Taxi.ENTRANCE_SECONDS,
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

	func _render_crash(run, boss, camera: Camera3D, reduced_motion: bool) -> void:
		if not _crash:
			_crash = CrashSet.new()
			add_child(_crash)
		_shield.hide()
		_warning.hide()
		_skid.multimesh.visible_instance_count = 0
		_tire_marks.multimesh.visible_instance_count = 0
		var side: float = boss.crash_side
		var elapsed: float = boss.exit_progress * boss.outro_seconds
		var impact_age := -1.0
		if elapsed >= Taxi.CRASH_AT:
			impact_age = maxf(boss.crash_progress * Taxi.COLLAPSE_SECONDS, run.time - boss.defeated_at - Taxi.CRASH_AT)
		var z: float = boss.crash_z - run.road_z
		var tower_pose := road_pose(run.road_z, side * TOWER_OFFSET / Road.LANE_WIDTH, z, 0.0, camera)
		tower_pose.basis = Basis(Vector3.UP, -atan(Road.road_slope(boss.crash_z)))
		_crash.render_set(tower_pose, impact_age, side, reduced_motion)
		_taxi.visible = impact_age < 0.13
		_gas.visible = _taxi.visible
		if not _taxi.visible:
			return
		var rush := clampf(elapsed / Taxi.CRASH_AT, 0.0, 1.0)
		var turn := smoothstep(0.11, 0.95, rush)
		var side_offset := side * 8.5 * pow(maxf(0.0, (rush - 0.11) / 0.89), 1.45)
		var taxi_z := lerpf(boss.crash_start_z, boss.crash_z + 1.15, rush * (0.38 + 0.62 * rush))
		var lift := 0.22 * turn if reduced_motion else 1.35 * pow(turn, 3.0)
		var pose := road_pose(run.road_z, side_offset / Road.LANE_WIDTH, taxi_z - run.road_z, lift, camera)
		var tip := smoothstep(0.0, 0.13, maxf(0.0, impact_age))
		pose.basis *= Basis.from_euler(Vector3(-0.12 * turn + 0.29 * tip, -side * (1.14 * turn + 0.10 * tip),
			side * (0.11 * turn + 0.31 * tip) * (0.45 if reduced_motion else 1.0)))
		_set_taxi_pose(pose)
		_render_gas(run.time, run.time - boss.last_hit_at, elapsed < Taxi.CRASH_AT)

	func _make_gas() -> void:
		var smoke := ShaderMaterial.new()
		smoke.shader = SMOKE_SHADER
		smoke.set_shader_parameter("exhaust", true)
		smoke.set_shader_parameter("tint", Color("#90f936"))
		smoke.set_shader_parameter("size_scale", 1.7)
		var particles := MultiMesh.new()
		particles.transform_format = MultiMesh.TRANSFORM_3D
		particles.use_custom_data = true
		particles.mesh = QuadMesh.new()
		particles.instance_count = TAILPIPES.size() * (ceili(GAS_LIFETIME / GAS_INTERVAL) + HIT_PUFFS)
		particles.visible_instance_count = 0
		particles.custom_aabb = AABB(Vector3(-9.0, -2.0, 0.0), Vector3(18.0, 10.0, 22.0))
		_gas.name = "GreenExhaust"
		_gas.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_gas.material_override = smoke
		_gas.multimesh = particles
		add_child(_gas)

	func _make_skid() -> void:
		var smoke := ShaderMaterial.new()
		smoke.shader = SMOKE_SHADER
		smoke.set_shader_parameter("tint", Color("#ccd7db"))
		smoke.set_shader_parameter("size_scale", 2.2)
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

	func _render_gas(time: float, hit_age: float, active: bool) -> void:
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
			Color(age / lifetime, seed_value, 0.95 if burst else 0.0, 0.96 if burst else 0.37))

	func _make_warning() -> void:
		_warning_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_warning_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_warning.name = "HotdogTarget"
		_warning_line_mesh.size = Vector3(0.52, 0.015, 0.115)
		add_child(_warning)

	func _add_reticle() -> void:
		var reticle := Node3D.new()
		for x: float in [-Road.LANE_WIDTH * 0.5, Road.LANE_WIDTH * 0.5]:
			for z: float in [-1.62, 1.62]:
				_warning_line(reticle, Vector3(x - signf(x) * 0.26, 0, z), 0.0)
				_warning_line(reticle, Vector3(x - signf(x) * 0.0575, 0, z - signf(z) * 0.26), PI * 0.5)
		_warning.add_child(reticle)

	func _warning_line(reticle: Node3D, center: Vector3, angle: float) -> void:
		var part := MeshInstance3D.new()
		part.mesh = _warning_line_mesh
		part.material_override = _warning_paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.position = center
		part.rotation.y = angle
		reticle.add_child(part)
