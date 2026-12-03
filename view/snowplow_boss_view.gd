extends "res://view/boss_actor.gd"

const Taxi := preload("res://arcade/bosses/taxi.gd")
const Snowplow := preload("res://view/snowplow.gd")
const SnowBanks := preload("res://view/snowplow_banks.gd")
const CoachShield := preload("res://view/coach_shield.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const POWDER_SHADER := preload("res://view/engine_smoke.gdshader")
const HALO_SHADER := preload("res://view/snowplow_halo.gdshader")
const JET_PUFFS := 17
const HIT_PUFFS := 24
const JET_INTERVAL := 0.048
const JET_LIFETIME := JET_PUFFS * JET_INTERVAL
const NOZZLE := Vector3(2.83, 4.54, 2.88)
const BEAM_HEIGHT := 104.0
const GOLD := Color("#ffdb72")

static var _snowball_mesh: Mesh
static var _snowball_paint: StandardMaterial3D
static var _powder_paint: StandardMaterial3D
static var _cold_paint: StandardMaterial3D

var _truck := Snowplow.new()
var _banks := SnowBanks.new()
var _shield: MeshInstance3D
var _shield_paint: StandardMaterial3D
var _nozzles := Node3D.new()
var _snow := MultiMesh.new()
var _snow_count := 0
var _beam: MeshInstance3D
var _halo: MeshInstance3D
var _ground_ring: MeshInstance3D
var _beam_paint := ShaderMaterial.new()
var _ring_paint := StandardMaterial3D.new()
var _light := OmniLight3D.new()


func _ready() -> void:
	name = "ChasseNeigeViking"
	add_child(_truck)
	add_child(_banks)
	_make_nozzles()
	_make_powder()
	_make_halo()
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
	if not boss.active:
		pose = Snowplow.flight_pose(ground, ascent, reduced_motion)
	var hit_age: float = run.time - boss.last_hit_at
	var flash := 0.0 if reduced_motion else 0.63 * (1.0 - smoothstep(0.0, 0.17, hit_age))
	var opacity := 1.0 - smoothstep(0.66, 0.89, ascent)
	_truck.show_boss(pose, run.time, reduced_motion, opacity, flash)
	_nozzles.transform = pose
	_nozzles.visible = ascent < 0.70
	_banks.render_course(boss.course, run.road_z, smoothstep(0.08, 0.96, exit))
	_render_shield(boss, ground, run.time, reduced_motion)
	_render_halo(ground, pose, exit, ascent, run.time, reduced_motion)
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


func _render_halo(ground: Transform3D, pose: Transform3D, exit: float, ascent: float,
		time: float, reduced_motion: bool) -> void:
	var intensity := smoothstep(0.0, 0.115, exit) * (1.0 - smoothstep(0.77, 1.0, exit))
	_beam.visible = intensity > 0.0
	_halo.visible = _beam.visible and ascent < 0.82
	_ground_ring.visible = _beam.visible
	_light.visible = _beam.visible and ascent < 0.48
	if not _beam.visible:
		return
	var core := ground.origin.lerp(pose.origin, 0.60)
	core.y = ground.origin.y
	_beam.position = core + Vector3.UP * (0.5 * BEAM_HEIGHT)
	_beam_paint.set_shader_parameter("strength", 0.34 * intensity)
	_beam_paint.set_shader_parameter("shimmer", 0.0 if reduced_motion else time * 2.15)
	_ground_ring.position = ground.origin + Vector3.UP * 0.19
	_halo.position = pose.origin + Vector3.UP * 6.65
	_halo.rotation = Vector3.ZERO if reduced_motion else Vector3(0.15, 0.2 * time, -0.08)
	_ring_paint.albedo_color.a = 0.58 * intensity
	_light.position = pose.origin + Vector3(0.0, 7.1, 2.0)
	_light.light_energy = 2.9 * intensity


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


func _make_halo() -> void:
	var cylinder := CylinderMesh.new()
	cylinder.height = BEAM_HEIGHT
	cylinder.top_radius = 8.2
	cylinder.bottom_radius = 5.05
	cylinder.radial_segments = 32
	cylinder.rings = 0
	cylinder.cap_top = false
	cylinder.cap_bottom = false
	_beam_paint.shader = HALO_SHADER
	_beam = _mesh(self, cylinder, _beam_paint)
	_beam.name = "Rayon du Valhalla"
	_ring_paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ring_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_paint.albedo_color = GOLD
	var ring := TorusMesh.new()
	ring.inner_radius = 4.62
	ring.outer_radius = 4.80
	ring.rings = 36
	ring.ring_segments = 6
	_ground_ring = _mesh(self, ring, _ring_paint)
	_ground_ring.name = "Cercle au sol"
	_halo = _mesh(self, ring, _ring_paint)
	_halo.name = "Auréole"
	_halo.scale = Vector3(0.78, 0.78, 0.78)
	_light.light_color = GOLD
	_light.omni_range = 18.0
	_light.omni_attenuation = 1.5
	_light.hide()
	add_child(_light)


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
