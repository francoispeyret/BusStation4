extends Node3D

const Models := preload("res://view/boss_models.gd")
const Road := preload("res://arcade/road.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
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
	var boss = run.boss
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
	const EXIT_SECONDS := 1.45
	const TAXI_SCALE := Vector3(4.15, 2.7, 1.9)
	const GAS_INTERVAL := 0.18
	const GAS_LIFETIME := 0.64
	const HIT_INTERVAL := 0.060
	const HIT_LIFETIME := 1.00
	const HIT_PUFFS := 7
	const TAILPIPES := [Vector3(-0.60, 0.37, 2.77), Vector3(0.60, 0.37, 2.77)]

	var _taxi := Models.taxi()
	var _gas := MultiMeshInstance3D.new()
	var _warning := Node3D.new()
	var _warning_paint := StandardMaterial3D.new()

	func _ready() -> void:
		name = "NewYorkTaxi"
		add_child(_taxi)
		_make_gas()
		_make_warning()

	func render_boss(run, boss, camera: Camera3D, reduced_motion: bool) -> void:
		var departure: float = run.time - boss.defeated_at
		visible = boss.active or departure < EXIT_SECONDS
		if not visible:
			return
		var z: float = boss.z
		if not boss.active:
			z += 13.0 * departure * departure
		var pose := road_pose(run.road_z, boss.lane, z, 0.0, camera)
		_taxi.transform = Transform3D(pose.basis * Basis.from_scale(TAXI_SCALE), pose.origin)
		_gas.transform = pose
		var hit_age: float = run.time - boss.last_hit_at
		var flash := hit_age < 0.35
		if not reduced_motion and (boss.invulnerability > 0.0 or not boss.active):
			flash = fposmod(hit_age, 0.55) < 0.22
		Models.set_taxi_flash(_taxi, flash)
		_render_gas(run.time, hit_age, boss.active)
		_warning.visible = boss.active and boss.attack_warning > 0.0
		if _warning.visible:
			var strength := 1.0 if reduced_motion else 1.0 - 0.45 * smoothstep(0.0, 0.7, boss.attack_warning)
			_warning_paint.albedo_color = Color(1.0, 0.28, 0.19, strength)
			_warning.transform = road_pose(run.road_z, boss.target_lane, 9.0, 0.065, camera)

	func _make_gas() -> void:
		var smoke := ShaderMaterial.new()
		smoke.shader = preload("res://view/engine_smoke.gdshader")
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
		var line := BoxMesh.new()
		line.size = Vector3(0.52, 0.015, 0.115)
		for x: float in [-1.35, 1.35]:
			for z: float in [-1.62, 1.62]:
				_warning_line(line, Vector3(x - signf(x) * 0.26, 0, z), 0.0)
				_warning_line(line, Vector3(x, 0, z - signf(z) * 0.26), PI * 0.5)
		add_child(_warning)

	func _warning_line(mesh: BoxMesh, center: Vector3, angle: float) -> void:
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.material_override = _warning_paint
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.position = center
		part.rotation.y = angle
		_warning.add_child(part)
