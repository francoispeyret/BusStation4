extends "res://view/boss_actor.gd"

const Gwen := preload("res://arcade/bosses/gwen.gd")
const Model := preload("res://view/gwen_model.gd")
const Hazards := preload("res://arcade/road_hazards.gd")
const Conifers := preload("res://view/biomes/painted_conifers.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const Shape := preload("res://view/biomes/faceted_mesh.gd")
const TerrainGrid := preload("res://view/biomes/terrain_grid.gd")
const SMOKE_SHADER := preload("res://view/engine_smoke.gdshader")
const SMOKE_PUFFS := 30
const SPARK_COUNT := 22

var _machine := Model.new()
var _forest: Dictionary[int, Node3D] = {}
var _firs: Dictionary[int, Mesh] = {}
var _stump: Mesh
var _logs: Array[MeshInstance3D] = []
var _loose_saw := Model.flying_saw()
var _warnings: Array[MeshInstance3D] = []
var _smoke := MultiMesh.new()
var _sparks := MultiMesh.new()
var _last_terrain_z := 0
var _terrain: TerrainGrid


func _ready() -> void:
	name = "Gwen"
	add_child(_machine)
	_stump = _make_stump()
	_loose_saw.name = "ScieEnChute"
	_loose_saw.hide()
	add_child(_loose_saw)
	_make_warnings()
	_make_effects()


func render_boss(run, boss, camera: Camera3D, reduced_motion: bool) -> void:
	var relative_z: float = run.boss_relative_z(boss.z)
	var absolute_z: float = run.road_z + relative_z
	var pose := road_pose(run.road_z, boss.lane, relative_z, 0.0, camera)
	var yaw := 0.0
	if not boss.active:
		yaw = -signf(boss.lane) * (0.50 * smoothstep(0.0, 0.43, boss.exit_progress)
			+ 0.23 * boss.crash_progress)
		pose.basis *= Basis(Vector3.UP, yaw)
		pose.origin.y += _ground(run, boss.lane, absolute_z)
	_machine.transform = pose
	var tip := Vector3.ZERO
	if boss.arm_extension > 0.0:
		var target: Vector3 = boss.saw_target
		var height := target.y
		if Model.Arm.cutting(boss):
			height += _ground(run, target.x, target.z)
		tip = pose.affine_inverse() * road_pose(run.road_z, target.x, target.z - run.road_z, height, camera).origin
	var trailer_yaw := atan(Road.road_slope(absolute_z)) - atan(Road.road_slope(absolute_z - 7.0))
	_machine.animate(boss, tip, run.time, Road.metres_at_z(absolute_z), trailer_yaw - yaw * 0.35, reduced_motion)
	_render_forest(run, boss.trees)
	_render_drops(run, boss, camera, reduced_motion)
	_render_loose_saw(run, boss.loose_saw, camera, reduced_motion)
	_render_warnings(run, boss, camera, reduced_motion)
	_render_effects(run, boss, reduced_motion)


func _ground(run, lane: float, z: float) -> float:
	var chunk := floori(z / 72.0) * 72
	if _terrain == null or _last_terrain_z != chunk or _terrain.run != run:
		_terrain = TerrainGrid.new(run, chunk)
		_last_terrain_z = chunk
	return _terrain.height(Road.road_x(z) + lane * Road.LANE_WIDTH, z, false)


func _render_forest(run, trees: Array[Dictionary]) -> void:
	var seen := {}
	for tree in trees:
		var index: int = tree.id
		var root: Node3D = _forest.get(index)
		if root == null:
			root = _add_tree(run, tree)
		root.position.z = run.road_z - float(tree.z)
		var trunk := root.get_node("Fir") as MeshInstance3D
		var stump := root.get_node("Stump") as MeshInstance3D
		stump.visible = tree.fall >= 0.0
		trunk.visible = not tree.landed
		var fall := smoothstep(0.0, Gwen.TREE_FALL_SECONDS, tree.fall)
		if fall > 0.0 and trunk.visible:
			var standing_yaw: Basis = trunk.get_meta("standing_yaw")
			var landing_offset: Vector3 = trunk.get_meta("landing_offset")
			trunk.position = landing_offset * fall
			var rotation := standing_yaw * Basis(Vector3.RIGHT, -PI * 0.5 * fall)
			trunk.basis = rotation.scaled_local(trunk.get_meta("standing_scale"))
		seen[index] = true
	for index in _forest.keys():
		if not seen.has(index):
			_forest[index].queue_free()
			_forest.erase(index)


func _add_tree(run, tree: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.position.x = Road.road_x(tree.z) + tree.lane * Road.LANE_WIDTH
	root.position.y = _ground(run, tree.lane, tree.z)
	add_child(root)
	_forest[tree.id] = root
	var trunk := MeshInstance3D.new()
	trunk.name = "Fir"
	if not _firs.has(tree.variant):
		_firs[tree.variant] = PaintedMesh.course(Conifers.make(Gwen.BIOME, tree.variant))
	trunk.mesh = _firs[tree.variant]
	var height := trunk.mesh.get_aabb().size.y
	var foliage := 2.0 * Hazards.TREE_HALF_LENGTH / height
	var standing_scale := Vector3(foliage, Gwen.TREE_HEIGHT / height, foliage)
	var yaw := Basis(Vector3.UP, signf(tree.lane) * PI * 0.5 - atan(Road.road_slope(tree.z)))
	var laid_pose := Basis(Vector3.RIGHT, -PI * 0.5).scaled_local(standing_scale)
	var laid_bounds := Transform3D(laid_pose, Vector3.ZERO) * trunk.mesh.get_aabb()
	var center := laid_bounds.get_center()
	var road_center := Vector3(Road.road_x(tree.z) + tree.road_lane * Road.LANE_WIDTH, 0.0, 0.0)
	var landing := road_center + yaw * Vector3(-center.x, -laid_bounds.position.y, -center.z)
	trunk.basis = yaw.scaled_local(standing_scale)
	trunk.set_meta("standing_yaw", yaw)
	trunk.set_meta("standing_scale", standing_scale)
	trunk.set_meta("landing_offset", landing - Vector3(root.position.x, root.position.y, 0.0))
	root.add_child(trunk)
	var stump := MeshInstance3D.new()
	stump.name = "Stump"
	stump.mesh = _stump
	root.add_child(stump)
	return root


static func _make_stump() -> Mesh:
	var shape := Shape.new()
	var bark := Color("#6a4732")
	shape.tube(Vector3.DOWN * 0.19, Vector3.UP * 0.42, 0.32, 0.23, bark, 7)
	shape.tube(Vector3.UP * 0.40, Vector3.UP * 0.425, 0.20, 0.19, Color("#deaa63"), 7)
	shape.tube(Vector3.UP * 0.424, Vector3.UP * 0.43, 0.09, 0.09, bark.lightened(0.18), 6)
	return shape.mesh()


func _render_drops(run, boss: Gwen, camera: Camera3D, reduced_motion: bool) -> void:
	var drops := boss.drops
	while _logs.size() < drops.size():
		var log := MeshInstance3D.new()
		add_child(log)
		_logs.append(log)
	for index in _logs.size():
		var log := _logs[index]
		log.visible = index < drops.size()
		if not log.visible:
			continue
		var drop := drops[index]
		# La pile se vide du sommet vers la base, dans l'ordre des impacts.
		var source := _machine.stowed_log(boss.health + drops.size() - index - 1)
		log.mesh = source.mesh
		var point := Gwen.log_pose(drop)
		var landing := clampf(drop.age / Gwen.LOG_DROP_SECONDS, 0.0, 1.0)
		var pose := road_pose(run.road_z, point.x, point.z - run.road_z, 0.33 + point.y, camera)
		pose.basis *= Basis(Vector3.UP, -point.w)
		var initial := global_transform.affine_inverse() * source.global_transform
		log.transform = initial.interpolate_with(pose, smoothstep(0.0, 0.48, landing))
		if not reduced_motion:
			log.position.y += 0.85 * sin(PI * landing)
			log.rotate_object_local(Vector3.FORWARD, 0.72 * sin(PI * landing))
		log.scale = Vector3.ONE.lerp(Gwen.LOG_SIZE / log.mesh.get_aabb().size, landing)


func _render_loose_saw(run, saw: Dictionary, camera: Camera3D, reduced_motion: bool) -> void:
	_loose_saw.visible = saw.has("origin")
	if not _loose_saw.visible:
		return
	var point := Gwen.saw_drop_pose(saw)
	_loose_saw.transform = road_pose(run.road_z, point.x, point.z - run.road_z, point.y, camera)
	_loose_saw.basis *= Model.Arm.RELEASE * Basis(Vector3.RIGHT, PI * 0.5 * point.w)
	_loose_saw.rotate_object_local(Vector3.BACK, Model.Arm.spin(run.time, reduced_motion))


func _make_warnings() -> void:
	var outline := QuadMesh.new()
	outline.orientation = PlaneMesh.FACE_Y
	outline.size = Vector2(Road.LANE_WIDTH - 0.22, 6.7)
	var warning := ShaderMaterial.new()
	warning.shader = preload("res://view/gwen_warning.gdshader")
	for index in 3:
		var marker := MeshInstance3D.new()
		marker.name = "SweepLane%d" % (index + 1)
		marker.mesh = outline
		marker.material_override = warning
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		marker.hide()
		add_child(marker)
		_warnings.append(marker)


func _render_warnings(run, boss, camera: Camera3D, reduced_motion: bool) -> void:
	var material := _warnings.front().material_override as ShaderMaterial
	var alpha := 0.74 if reduced_motion else lerpf(0.72, 0.96, absf(sin(run.time * 8.0)))
	material.set_shader_parameter("strength", alpha)
	for index in _warnings.size():
		var marker := _warnings[index]
		marker.visible = boss.attack_warning > 0.0 and index < boss.attack_target_lanes.size()
		if marker.visible:
			marker.transform = road_pose(run.road_z, boss.attack_target_lanes[index], boss.sweep_z - run.road_z, 0.045, camera)


func _make_effects() -> void:
	var smoke_paint := ShaderMaterial.new()
	smoke_paint.shader = SMOKE_SHADER
	smoke_paint.set_shader_parameter("tint", Color("#7dca54"))
	smoke_paint.set_shader_parameter("size_scale", 1.65)
	_smoke.use_custom_data = true
	_add_particles(_smoke, QuadMesh.new(), smoke_paint, SMOKE_PUFFS)
	var spark := BoxMesh.new()
	spark.size = Vector3(0.10, 0.26, 0.10)
	var hot := StandardMaterial3D.new()
	hot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hot.albedo_color = Color("#ffc75c")
	_add_particles(_sparks, spark, hot, SPARK_COUNT)


func _add_particles(multi: MultiMesh, mesh: Mesh, paint: Material, amount: int) -> void:
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = amount
	multi.visible_instance_count = 0
	var particles := MultiMeshInstance3D.new()
	particles.multimesh = multi
	particles.material_override = paint
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_machine.add_child(particles)


func _render_effects(run, boss, reduced_motion: bool) -> void:
	var cut: bool = boss.arm == Gwen.Arm.CUT
	var block_age: float = run.time - boss.blocked_at
	var spark_count := (8 if reduced_motion else SPARK_COUNT) if cut or block_age < 0.27 else 0
	_sparks.visible_instance_count = spark_count
	for index in spark_count:
		var seed := _seed(index)
		var phase := fposmod(seed + run.time * 3.8, 1.0)
		if not cut:
			phase = minf(1.0, block_age * 2.9 + seed * 0.32)
		var angle := index * 2.399963
		var direction := Vector3(cos(angle), 0.25 + 0.63 * seed, sin(angle))
		var point := _machine.saw_point + direction * phase * (1.3 + 2.5 * seed)
		point.y -= phase * phase * 1.05
		var scale := Vector3.ONE * (0.99 - 0.78 * phase)
		_sparks.set_instance_transform(index, Transform3D(Basis(Vector3.BACK, angle).scaled_local(scale), point))
	var elapsed: float = boss.exit_progress * boss.outro_seconds - Gwen.CRASH_AT
	var count := (15 if reduced_motion else SMOKE_PUFFS) if elapsed > 0.0 else 0
	_smoke.visible_instance_count = count
	for index in count:
		var seed := _seed(index + 41)
		var age := fposmod(elapsed * 0.62 - float(index) / count, 1.0)
		var plume := Vector3(0.5 * sin(index * 3.67) * age + age * age, 2.85 + 2.0 * boss.crash_progress + 7.5 * age, -1.32 + seed * 1.4)
		var alpha := smoothstep(0.0, 0.23, elapsed) if age <= elapsed * 0.62 else 0.0
		_smoke.set_instance_transform(index, Transform3D(Basis.IDENTITY, plume))
		_smoke.set_instance_custom_data(index, Color(age, seed, 0.62, alpha))


static func _seed(value: int) -> float:
	return float(hash(value) & 0xffff) / 65535.0
