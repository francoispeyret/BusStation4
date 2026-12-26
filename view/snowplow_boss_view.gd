extends "res://view/boss_actor.gd"

const Taxi := preload("res://arcade/bosses/taxi.gd")
const SnowCourse := preload("res://arcade/bosses/snow_course.gd")
const Snowplow := preload("res://view/snowplow_boss_model.gd")
const SnowBanks := preload("res://view/snowplow_banks.gd")
const CoachShield := preload("res://view/coach_shield.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const POWDER_SHADER := preload("res://view/snowplow_powder.gdshader")
const BRIDGE_SHADER := preload("res://view/snowplow_bridge.gdshader")
const JET_PUFFS := 22
const SPLASH_PUFFS := 11
const DRIFT_PATCHES := 8
const DRIFT_STEP := 4.0
const HIT_PUFFS := 24
const JET_LIFETIME := 0.72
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
var _snow := MultiMesh.new()
var _snow_count := 0
var _bridge: MeshInstance3D
var _bridge_paint := ShaderMaterial.new()


func _ready() -> void:
	name = "ChasseNeigeViking"
	add_child(_truck)
	add_child(_banks)
	_make_powder()
	_make_bridge()
	_shield = CoachShield.make_panel()
	_shield.name = "Bouclier de givre"
	_shield_paint = _shield.material_override as StandardMaterial3D
	_shield.hide()
	add_child(_shield)


func prepare_preview() -> void:
	# Le GLB en mémoire ne suffit pas à compiler les peintures du camion.
	# Dessiner aussi les effets normalement masqués jusqu’au dérapage ou au combat.
	_truck.animate(0.0, 0.0, 0.0, 1.0, false, 1.0, 0.0)
	_add_puff(Vector3.UP * 4.0, 0.5, 0.5, 2.0, 1.0)
	_snow.visible_instance_count = _snow_count
	var course := SnowCourse.new(0.0, 1.5, Road.ROAD_HALF_WIDTH / Road.LANE_WIDTH)
	course.extend(SnowBanks.CHUNK)
	_banks.render_course(course, 0.0)
	_shield.show()
	_render_bridge(Transform3D.IDENTITY, 0.5)
	add_child(make_snowball())


func render_boss(run, boss, camera: Camera3D, reduced_motion: bool) -> void:
	var relative_z: float = run.boss_relative_z(boss.z)
	var ground := road_pose(run.road_z, boss.lane, relative_z, 0.0, camera)
	var pose := ground
	if boss.entrance_progress < 1.0:
		pose = turning_approach(run.road_z, relative_z, boss.entrance_progress * boss.entrance_seconds,
			Taxi.ENTRANCE_DRIFT_AT, boss.entrance_seconds, camera, reduced_motion)
		# Conserver le dérapage en lacet sans soulever les roues du côté extérieur.
		pose.basis = Basis.looking_at(-pose.basis.z, Vector3.UP - Biomes.ground_bend_gradient(pose.origin, camera))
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
	_truck.transform = pose
	var jet_time: float = run.time - boss.jets_started_at if boss.jets_active else 0.0
	var metres := Road.metres_at_z(run.road_z - pose.origin.z)
	if boss.entrance_progress < 1.0:
		# Le camion arrive en sens inverse. Les deux rotations coïncident à la fin du virage.
		metres = 2.0 * Road.metres_at_z(run.road_z + relative_z) - metres
	_truck.animate(run.time, metres, jet_time,
		lamp_level, reduced_motion, opacity, flash)
	_banks.render_course(boss.course, run.road_z, smoothstep(0.08, 0.96, exit), reduced_motion)
	_render_shield(boss, ground, run.time, reduced_motion)
	_snow_count = 0
	if boss.jets_active:
		_render_jets(run, boss.course, jet_time, camera, reduced_motion)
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


func _render_jets(run, course: SnowCourse, elapsed: float, camera: Camera3D, reduced: bool) -> void:
	var landing_z := course.end_z
	var cycles := elapsed / JET_LIFETIME
	var count := JET_PUFFS / 2 if reduced else JET_PUFFS
	for side: int in [-1, 1]:
		var bank: Vector2 = course.bounds(landing_z, side)
		var lane := lerpf(bank.x, bank.y, 0.66 if side < 0 else 0.34)
		var target := road_pose(run.road_z, lane, landing_z - run.road_z, 0.44, camera).origin
		# L'axe Y de chaque repère Blender suit la bouche, même dans les virages.
		var socket := global_transform.affine_inverse() * _truck.outlet(side)
		var outward := _truck.basis.x * side
		var start := socket.origin
		var launch := start + socket.basis.y * 4.3
		var crest := target + outward * 1.3 + Vector3.UP * 5.2 - _truck.basis.z * 1.4
		for i in count:
			# En mouvement réduit, un seul cordon fixe s'allonge au démarrage.
			var age := (i + 0.5) / count if reduced else fposmod(cycles - float(i) / count, 1.0)
			if age > cycles:
				continue
			var seed := _seed(i * 19 + side)
			var spread := sin(PI * age)
			var center := start.bezier_interpolate(launch, crest, target, age)
			center += (outward * (seed - 0.5) + Vector3.UP * (_seed(i * 7) - 0.5)) * (0.50 * spread)
			var size := lerpf(0.86, 2.85, smoothstep(0.0, 0.93, age))
			_add_puff(center, age, seed, size, 0.92)
			if not reduced:
				var drift := outward * (0.58 + 1.24 * seed) + Vector3.UP * (2.12 * _seed(i * 5) - 1.06)
				_add_puff(center + drift * spread, age, 1.0 - seed, size * (0.17 + 0.36 * seed), 0.89)
		if not reduced:
			_render_drift(run, course, camera, side)
			if cycles >= 1.0 and not course.is_cleared(landing_z, side):
				_render_splash(target, outward, _truck.basis.z, elapsed - JET_LIFETIME, side)


# Le vent soulève de petits tourbillons au sommet du banc déjà formé.
func _render_drift(run, course: SnowCourse, camera: Camera3D, side: int) -> void:
	var first := floori(run.road_z / DRIFT_STEP)
	for i in range(first, first + DRIFT_PATCHES):
		var seed := _seed(i * 23 + side)
		var age := fposmod(run.time * 0.84 + seed * 5.0, 1.0)
		var z := i * DRIFT_STEP + seed * 2.8 - age * 1.25
		if z <= course.start_z + 1.0 or z > course.end_z - 3.0 or course.is_cleared(z, side):
			continue
		var bounds: Vector2 = course.bounds(z, side)
		var lane := lerpf(bounds.x, bounds.y, 0.5 + side * (0.32 * age - 0.20))
		var height := 1.06 + (0.42 + 0.40 * seed) * sin(PI * age)
		var point := road_pose(run.road_z, lane, z - run.road_z, height, camera).origin
		var opacity := smoothstep(0.0, 0.30, age) * smoothstep(0.0, 4.0, z - run.road_z)
		_add_puff(point, age, seed, 0.62 + 1.4 * age, opacity * 0.34)
		_add_puff(point + Vector3(side * 0.56, 0.4, seed), age, seed, 0.16 + 0.20 * seed, opacity * 0.88)


func _render_splash(target: Vector3, outward: Vector3, back: Vector3, elapsed: float, side: int) -> void:
	for i in SPLASH_PUFFS:
		var age := fposmod(elapsed * 1.92 + float(i) / SPLASH_PUFFS, 1.0)
		if age > elapsed * 1.92:
			continue
		var seed := _seed(11 * i + side)
		var point := target + age * (back * (2.3 + 3.4 * seed) + outward * (2.9 * _seed(i) - 0.85))
		point.y += sin(PI * age) * (0.64 + 0.91 * seed)
		_add_puff(point, age, seed, (0.45 + seed) * (1.0 + age), 0.81)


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
		_add_puff(point, age, seed, 1.1 + 3.2 * age, opacity)


func _render_contact(pose: Transform3D, hit_age: float, reduced_motion: bool) -> void:
	for i in (12 if reduced_motion else HIT_PUFFS):
		var seed := _seed(i * 19 + 5)
		var age := clampf((hit_age - seed * 0.12) / 0.52, 0.0, 1.0)
		var angle := i * 2.399963
		var spread := age * (1.8 + 2.8 * seed)
		var point := pose * (Vector3(0.0, 2.5, 4.9) + spread * Vector3(cos(angle), sin(angle), seed))
		point.y += (0.45 - age) * age * 4.4
		_add_puff(point, age, seed, 0.91 + 2.8 * age, 0.78)


static func bridge_pose(base: Transform3D, progress: float) -> Transform3D:
	var center := BRIDGE_START.bezier_interpolate(BRIDGE_ENTRY, BRIDGE_CLIMB, BRIDGE_END, progress)
	var tangent := BRIDGE_START.bezier_derivative(BRIDGE_ENTRY, BRIDGE_CLIMB, BRIDGE_END, progress)
	return base * Transform3D(Basis.looking_at(tangent), center)


func _render_bridge(base: Transform3D, exit: float) -> void:
	var opacity := smoothstep(0.0, 0.12, exit) * (1.0 - smoothstep(0.79, 0.98, exit))
	_bridge.visible = opacity > 0.0
	_bridge.transform = base
	_bridge_paint.set_shader_parameter("opacity", opacity)


func _make_powder() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = POWDER_SHADER
	_snow.transform_format = MultiMesh.TRANSFORM_3D
	_snow.use_custom_data = true
	_snow.mesh = QuadMesh.new()
	_snow.instance_count = 2 * (2 * JET_PUFFS + SPLASH_PUFFS + 2 * DRIFT_PATCHES) + HIT_PUFFS
	_snow.visible_instance_count = 0
	_snow.custom_aabb = AABB(Vector3(-38, -75, -275), Vector3(76, 100, 282))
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
