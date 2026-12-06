extends "res://view/boss_actor.gd"

const Taxi := preload("res://arcade/bosses/taxi.gd")
const Snowplow := preload("res://view/snowplow.gd")
const SnowBanks := preload("res://view/snowplow_banks.gd")
const CoachShield := preload("res://view/coach_shield.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const POWDER_SHADER := preload("res://view/engine_smoke.gdshader")
const BRIDGE_SHADER := preload("res://view/snowplow_bridge.gdshader")
const JET_PUFFS := 17
const HIT_PUFFS := 24
const JET_INTERVAL := 0.048
const JET_LIFETIME := JET_PUFFS * JET_INTERVAL
const NOZZLE := Vector3(2.83, 4.54, 2.88)
const BRIDGE_START := Vector3(0.0, 0.12, 0.0)
const BRIDGE_ENTRY := Vector3(0.0, 0.12, -20.0)
const BRIDGE_CLIMB := Vector3(34.0, 15.0, -37.0)
const BRIDGE_END := Vector3(39.0, 64.0, -66.0)
const BRIDGE_WIDTH := 12.0
const BRIDGE_STEPS := 40
const BRIDGE_COLORS := [Color("#fd5260"), Color("#ff9650"), Color("#ffdb69"), Color("#7de493"),
	Color("#64e7e9"), Color("#688dfa"), Color("#bf7bfa")]

static var _snowball_mesh: Mesh
static var _snowball_paint: StandardMaterial3D
static var _powder_paint: StandardMaterial3D
static var _cold_paint: StandardMaterial3D
static var _bridge_mesh: Mesh

var _truck := Snowplow.new()
var _banks := SnowBanks.new()
var _shield: MeshInstance3D
var _shield_paint: StandardMaterial3D
var _nozzles := Node3D.new()
var _snow := MultiMesh.new()
var _snow_count := 0
var _bridge: MeshInstance3D
var _bridge_paint := ShaderMaterial.new()


func _ready() -> void:
	name = "ChasseNeigeViking"
	add_child(_truck)
	add_child(_banks)
	_make_nozzles()
	_make_powder()
	_make_bridge()
	_shield = CoachShield.make_panel()
	_shield.name = "Bouclier de givre"
	_shield_paint = _shield.material_override as StandardMaterial3D
	_shield.hide()
	add_child(_shield)


func render_boss(run, boss, camera: Camera3D, reduced_motion: bool) -> void:
	var relative_z: float = run.boss_relative_z(boss.z)
	var ground := road_pose(run.road_z, boss.lane, relative_z, 0.0, camera)
	var pose := ground
	if boss.entrance_progress < 1.0:
		pose = turning_approach(run.road_z, relative_z, boss.entrance_progress * boss.entrance_seconds,
			Taxi.ENTRANCE_DRIFT_AT, boss.entrance_seconds, camera, reduced_motion)
	var ascent: float = boss.ascent_progress
	var exit: float = boss.exit_progress
	if exit > 0.0:
		var base := road_pose(run.road_z, boss.lane, boss.bridge_start_z - run.road_z, 0.0, camera)
		_render_bridge(base, exit)
		if ascent > 0.0:
			pose = bridge_pose(base, ascent)
	else:
		_bridge.hide()
	var hit_age: float = run.time - boss.last_hit_at
	var flash := 0.0 if reduced_motion else 0.63 * (1.0 - smoothstep(0.0, 0.17, hit_age))
	var opacity := 1.0 - smoothstep(0.84, 0.98, ascent)
	_truck.lamp_level = lamp_level
	_truck.show_boss(pose, run.time, reduced_motion, opacity, flash)
	_nozzles.transform = pose
	_nozzles.visible = ascent < 0.70
	_banks.render_course(boss.course, run.road_z, smoothstep(0.08, 0.96, exit))
	_render_shield(boss, ground, run.time, reduced_motion)
	_snow_count = 0
	if boss.jets_active:
		_render_jets(run, boss, pose, camera, reduced_motion)
	elif boss.entrance_progress < 1.0:
		_render_entry_powder(pose, boss, reduced_motion)
	if hit_age < 0.70:
		_render_contact(ground, hit_age, reduced_motion)
	_snow.visible_instance_count = _snow_count


func _render_shield(boss, pose: Transform3D, time: float, reduced_motion: bool) -> void:
	_shield.visible = boss.active and boss.invulnerability > 0.0
	if not _shield.visible:
		return
	pose.origin += pose.basis * Vector3(0.0, 2.5, 5.5)
	pose.basis *= Basis(Vector3.UP, PI) * Basis.from_scale(Vector3(5.9, 4.7, 1.6))
	pose.origin -= pose.basis * CoachShield.CENTRE
	_shield.transform = pose
	_shield_paint.albedo_color.a = 0.88 if reduced_motion else 0.88 + 0.12 * cos((time - boss.last_hit_at) * TAU)


func _render_jets(run, boss, pose: Transform3D, camera: Camera3D, reduced_motion: bool) -> void:
	var landing_z: float = boss.course.end_z
	var elapsed: float = run.time - boss.jets_started_at
	for side: int in [-1, 1]:
		var bank: Vector2 = boss.course.bounds(landing_z, side)
		var lane := lerpf(bank.x, bank.y, 0.66 if side < 0 else 0.34)
		var target := road_pose(run.road_z, lane, landing_z - run.road_z, 0.39, camera).origin
		var outlet := pose * Vector3(side * NOZZLE.x, NOZZLE.y, NOZZLE.z)
		var cycle := elapsed + side * 0.016
		var tick := floori(cycle / JET_INTERVAL)
		for i in JET_PUFFS:
			var born := tick - i
			if born < 0:
				break
			if reduced_motion and i % 2 != 0:
				continue
			var age := clampf((cycle - born * JET_INTERVAL) / JET_LIFETIME, 0.0, 1.0)
			var seed := _seed(born * 13 + side)
			var air := sin(PI * age)
			var push := pose.basis.x * side * (0.88 + 0.66 * seed) * air
			var scatter := Vector3((seed - 0.5) * 1.8, (_seed(born * 29) - 0.5) * 1.48,
				(_seed(born * 7 + 9) - 0.5) * 1.6) * age
			var point := outlet.lerp(target, age) + Vector3.UP * (2.18 * air) + push + scatter
			_add_puff(point, age, seed, 0.78, 0.81)


func _render_entry_powder(pose: Transform3D, boss, reduced_motion: bool) -> void:
	var elapsed: float = boss.entrance_progress * boss.entrance_seconds
	var turn := inverse_lerp(Taxi.ENTRANCE_DRIFT_AT, boss.entrance_seconds, elapsed)
	if turn <= 0.0:
		return
	var opacity := sin(PI * turn)
	for i in (10 if reduced_motion else 18):
		var seed := _seed(i * 5 + 11)
		var age := fposmod(seed + elapsed * 1.37, 1.0)
		var side := 2.0 * float(i % 2) - 1.0
		var point := pose * Vector3(side * (3.4 + 1.2 * age), 0.26 + 1.8 * age, 3.45 + 5.4 * age)
		_add_puff(point, age, seed, 0.52, opacity)


func _render_contact(pose: Transform3D, hit_age: float, reduced_motion: bool) -> void:
	for i in (12 if reduced_motion else HIT_PUFFS):
		var seed := _seed(i * 19 + 5)
		var age := clampf((hit_age - seed * 0.12) / 0.52, 0.0, 1.0)
		var angle := i * 2.399963
		var spread := age * (1.8 + 2.8 * seed)
		var point := pose * (Vector3(0.0, 2.5, 4.9) + spread * Vector3(cos(angle), sin(angle), seed))
		point.y += (0.45 - age) * age * 4.4
		_add_puff(point, age, seed, 0.46, 0.78)


static func bridge_pose(base: Transform3D, progress: float) -> Transform3D:
	var center := BRIDGE_START.bezier_interpolate(BRIDGE_ENTRY, BRIDGE_CLIMB, BRIDGE_END, progress)
	var tangent := BRIDGE_START.bezier_derivative(BRIDGE_ENTRY, BRIDGE_CLIMB, BRIDGE_END, progress)
	return base * Transform3D(Basis.looking_at(tangent), center)


func _render_bridge(base: Transform3D, exit: float) -> void:
	var opacity := smoothstep(0.0, 0.12, exit) * (1.0 - smoothstep(0.79, 0.98, exit))
	_bridge.visible = opacity > 0.0
	_bridge.transform = base
	_bridge_paint.set_shader_parameter("opacity", opacity)


func _make_nozzles() -> void:
	_nozzles.name = "Buses à neige"
	add_child(_nozzles)
	var tube := CylinderMesh.new()
	tube.height = 1.27
	tube.top_radius = 0.58
	tube.bottom_radius = 0.47
	tube.radial_segments = 10
	tube.rings = 0
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#c6d0d3")
	metal.metallic = 0.55
	metal.roughness = 0.44
	var lip := TorusMesh.new()
	lip.inner_radius = 0.36
	lip.outer_radius = 0.57
	lip.rings = 12
	lip.ring_segments = 6
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("#253c51")
	PaintedMesh.apply_detail(metal)
	PaintedMesh.apply_detail(dark)
	var chute_mesh := PaintedMesh.standard(tube, [0])
	var ring_mesh := PaintedMesh.standard(lip, [0])
	for side: int in [-1, 1]:
		var outlet := Vector3(side * NOZZLE.x, NOZZLE.y, NOZZLE.z)
		var axis := Vector3(side * 0.45, 0.28, 0.85).normalized()
		var chute := _mesh(_nozzles, chute_mesh, metal)
		var ring := _mesh(_nozzles, ring_mesh, dark)
		chute.basis = Basis(Quaternion(Vector3.UP, axis))
		chute.position = outlet - axis * 0.64
		ring.basis = chute.basis
		ring.position = outlet


func _make_powder() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = POWDER_SHADER
	paint.set_shader_parameter("tint", Color("#e4f7ff"))
	paint.set_shader_parameter("size_scale", 1.48)
	_snow.transform_format = MultiMesh.TRANSFORM_3D
	_snow.use_custom_data = true
	_snow.mesh = QuadMesh.new()
	_snow.instance_count = 2 * JET_PUFFS + HIT_PUFFS
	_snow.visible_instance_count = 0
	_snow.custom_aabb = AABB(Vector3(-38, -35, -275), Vector3(76, 55, 265))
	var particles := MultiMeshInstance3D.new()
	particles.name = "Projections de neige"
	particles.multimesh = _snow
	particles.material_override = paint
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particles)


func _add_puff(point: Vector3, age: float, seed: float, size: float, opacity: float) -> void:
	_snow.set_instance_transform(_snow_count, Transform3D(Basis.IDENTITY, point))
	_snow.set_instance_custom_data(_snow_count, Color(age, seed, size, opacity))
	_snow_count += 1


func _make_bridge() -> void:
	if _bridge_mesh == null:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		var row_width := 2 * BRIDGE_COLORS.size()
		for i in range(BRIDGE_STEPS + 1):
			var progress := float(i) / BRIDGE_STEPS
			var pose := bridge_pose(Transform3D.IDENTITY, progress)
			for band in BRIDGE_COLORS.size():
				# Chaque bande garde ses sommets pour obtenir une limite nette entre les couleurs.
				for edge in 2:
					var across := float(band + edge) / BRIDGE_COLORS.size()
					surface.set_color(BRIDGE_COLORS[band])
					surface.set_uv(Vector2(across, progress))
					surface.add_vertex(pose * Vector3((across - 0.5) * BRIDGE_WIDTH, 0.0, 0.0))
				if i > 0:
					var near_edge := (i - 1) * row_width + 2 * band
					var far_edge := near_edge + row_width
					for corner: int in [near_edge, near_edge + 1, far_edge, far_edge, near_edge + 1, far_edge + 1]:
						surface.add_index(corner)
		_bridge_mesh = surface.commit()
	_bridge_paint.shader = BRIDGE_SHADER
	_bridge = _mesh(self, _bridge_mesh, _bridge_paint)
	_bridge.name = "Pont du Valhalla"
	_bridge.hide()


static func make_snowball() -> Node3D:
	if _snowball_mesh == null:
		var shape := SphereMesh.new()
		shape.radial_segments = 11
		shape.rings = 5
		_snowball_mesh = PaintedMesh.standard(shape, [0])
		_snowball_paint = _snow_paint(Color("#effbff"))
		_powder_paint = _snow_paint(Color("#daeef9"))
		_cold_paint = _snow_paint(Color("#a0c4da"))
	var ball := Node3D.new()
	ball.name = "Boule de neige"
	_mesh(ball, _snowball_mesh, _snowball_paint).scale = Vector3(2.18, 2.01, 2.17)
	for i in 9:
		var latitude := 2.0 * (i + 0.5) / 9.0 - 1.0
		var spread := sqrt(1.0 - latitude * latitude)
		var angle := 2.399963 * i
		var clump := _mesh(ball, _snowball_mesh, _cold_paint if i % 3 == 0 else _powder_paint)
		clump.position = Vector3(cos(angle) * spread, latitude, sin(angle) * spread) * 0.98
		clump.scale = Vector3.ONE * (0.34 + 0.18 * _seed(i + 41))
	return ball


static func _snow_paint(color: Color) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 0.95
	paint.emission_enabled = true
	paint.emission = color
	paint.emission_energy_multiplier = 0.50
	PaintedMesh.apply_detail(paint)
	return paint


static func _mesh(parent: Node3D, mesh: Mesh, paint: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = paint
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


static func _seed(index: int) -> float:
	return fposmod(float(index) * 0.61803398875, 1.0)
