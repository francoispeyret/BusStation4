extends "res://view/boss_actor.gd"

const SurferModel := preload("res://view/surfer_model.gd")
const TerrainGrid := preload("res://view/biomes/terrain_grid.gd")
const MODEL_SCALE := 1.32
const WAKE_ROWS := 9
const BOW_SPRAY := 12
const LANDING_SPRAY := 19
const FADE := Color("#d9fff3")

var _model := SurferModel.new()
var _wake := MultiMeshInstance3D.new()
var _bow := MultiMeshInstance3D.new()
var _landing := MultiMeshInstance3D.new()
var _sinking := MultiMeshInstance3D.new()


func _init() -> void:
	name = "SurferActor"
	add_child(_model)
	var wave := _make_wave()
	_foam(_wake, wave, 2 * WAKE_ROWS)
	_foam(_sinking, wave, 8)
	var spray := SphereMesh.new()
	spray.radial_segments = 5
	spray.rings = 2
	_foam(_bow, spray, BOW_SPRAY)
	_foam(_landing, spray, LANDING_SPRAY)


func render_boss(run, boss, camera: Camera3D, reduced_motion: bool) -> void:
	var time: float = run.time
	var z: float = run.boss_relative_z(boss.z)
	var farewell: float = boss.exit_progress
	var sink := smoothstep(0.27, 0.99, farewell)
	var sway := 0.0 if reduced_motion else sin(time * 2.2) * 0.49
	var roll := 0.0 if reduced_motion else sin(time * 2.7 + 0.30) * 0.10
	var water := _surface(run, boss.lane, z, camera)
	_model.visible = sink < 1.0
	var hit_age := time - float(boss.last_hit_at)
	var hit := (1.0 - smoothstep(0.0, 0.37, hit_age)) if hit_age >= 0.0 else 0.0
	var bob := (sin(time * 4.6) * 0.067 if not reduced_motion else 0.0) + 0.026
	_model.transform = water * Transform3D(Basis.from_euler(Vector3(-0.49 * sink,
		0.11 * sway, roll + 0.78 * sink + 0.16 * hit)).scaled(Vector3.ONE * MODEL_SCALE),
		Vector3(sway, bob - 5.85 * sink, 0.0))
	var throw := 0.0
	for shot: Dictionary in boss.projectiles:
		if not shot.get("returning", false):
			throw = maxf(throw, 1.0 - smoothstep(0.0, 0.30, shot.progress))
	_model.pose(time, throw, 0.0 if boss.active else maxf(farewell, 0.03), reduced_motion)
	_render_wake(run, boss, camera, z, reduced_motion)
	_render_bow(water, time, sway, 1.0 - smoothstep(0.0, 0.39, farewell), reduced_motion)
	_render_landing(run, boss.last_landing, camera, reduced_motion)
	_render_sinking(water, time, farewell, reduced_motion)


func hand_world_position() -> Vector3:
	return _model.hand_world_position()


func _render_wake(run, boss, camera: Camera3D, z: float, reduced_motion: bool) -> void:
	var time: float = run.time
	var moving := smoothstep(0.0, 28.0, float(run.speed))
	var intensity := maxf(moving, 0.50 * (1.0 - float(boss.entrance_progress)))
	intensity *= 1.0 - smoothstep(0.06, 0.50, float(boss.exit_progress))
	_wake.visible = intensity > 0.02
	if not _wake.visible:
		return
	var swell := 0.0 if reduced_motion else fposmod(time * (3.2 + 3.2 * moving), 1.0)
	for row in WAKE_ROWS:
		var age := (float(row) + swell) / float(WAKE_ROWS)
		var trail_z := z - lerpf(3.2, 22.0, age)
		var rear := _surface(run, boss.lane, trail_z, camera)
		var drift := sin((time - age * 0.82) * 2.2) * 0.56 if not reduced_motion else 0.0
		# Garder l'écume du côté de l'eau même aux virages et aux bosses de marée.
		var shore: float = Biomes.tide(run.road_z + trail_z) + run.road_half_width - Road.ROAD_HALF_WIDTH
		var shore_from_wake := Road.road_x(run.road_z + trail_z) + shore - rear.origin.x
		var opacity := intensity * smoothstep(0.0, 0.14, age) * (1.0 - smoothstep(0.30, 1.0, age))
		for column in 2:
			var side := float(column * 2 - 1)
			var spread := side * lerpf(0.20, 2.45, age)
			var width := 0.70 + 1.24 * age
			var along := Transform3D(Basis.from_euler(Vector3(0.0, side * (0.50 - 0.24 * age), 0.0)),
				Vector3(maxf(shore_from_wake + width + 0.15, drift + spread), 0.054 + 0.018 * column, 0.0))
			var pose := rear * along.scaled_local(Vector3(width, 1.0, 0.87 + 1.14 * age))
			var color := FADE.lerp(Color("#8ce9e8"), age)
			color.a = opacity * (0.82 if column == 0 else 0.96)
			_wake.multimesh.set_instance_transform(row * 2 + column, pose)
			_wake.multimesh.set_instance_color(row * 2 + column, color)


func _render_bow(water: Transform3D, time: float, sway: float, strength: float, reduced_motion: bool) -> void:
	_bow.visible = strength > 0.02
	if not _bow.visible:
		return
	for i in BOW_SPRAY:
		var side := -1.0 if i % 2 == 0 else 1.0
		var t := fposmod(floorf(float(i) / 2.0) * 2.0 / BOW_SPRAY + (0.35 if reduced_motion else time * 2.9), 1.0)
		var float_up := sin(PI * t) * (0.12 if reduced_motion else 0.32)
		var offset := Vector3(sway + side * lerpf(0.11, 1.29, t), 0.08 + float_up, lerpf(-3.29, -1.61, t) * MODEL_SCALE)
		var fleck := Vector3(0.53 - t * 0.28, 0.07 + float_up * 0.40, 0.38 + t * 0.14)
		_bow.multimesh.set_instance_transform(i, water * Transform3D(Basis.from_scale(fleck), offset))
		_bow.multimesh.set_instance_color(i, Color(FADE, strength * 0.96 * (1.0 - t)))


func _render_landing(run, impact: Dictionary, camera: Camera3D, reduced_motion: bool) -> void:
	var age: float = run.time - float(impact.get("time", -100.0))
	_landing.visible = age >= 0.0 and age < 0.34
	if not _landing.visible:
		return
	var t := age / 0.34
	var in_water: bool = impact.get("water", false)
	var z: float = impact.absolute_z - run.road_z
	var at := _surface(run, impact.lane, z, camera) if in_water \
		else road_pose(run.road_z, impact.lane, z, 0.045, camera)
	for i in LANDING_SPRAY:
		var angle := TAU * float(i) / LANDING_SPRAY
		var spread := lerpf(0.58, 2.10 + 0.49 * sin(i * 12.2), t) if not reduced_motion else 1.12
		var y := (1.0 + 0.43 * sin(i * 4.4)) * sin(PI * t) if not reduced_motion else 0.13
		var offset := Vector3(cos(angle) * spread, y + 0.055, sin(angle) * spread)
		var fleck := Vector3(0.34, 0.13, 0.20) * (1.0 - 0.54 * t)
		_landing.multimesh.set_instance_transform(i, at * Transform3D(Basis.from_scale(fleck), offset))
		var color := Color("#ffb958") if i % 3 == 0 else Color("#fff0c4")
		if in_water:
			color = FADE
		_landing.multimesh.set_instance_color(i, Color(color, 1.0 - smoothstep(0.27, 1.0, t)))


func _render_sinking(water: Transform3D, time: float, farewell: float, reduced_motion: bool) -> void:
	var foam := smoothstep(0.28, 0.69, farewell) * (1.0 - smoothstep(0.76, 1.0, farewell))
	_sinking.visible = foam > 0.02
	if not _sinking.visible:
		return
	for i in 8:
		var angle := TAU * float(i) / 8.0 + (0.0 if reduced_motion else 0.7 * time)
		var radius := lerpf(0.95, 4.3, farewell) * (0.88 + 0.12 * sin(i * 8.0))
		var offset := Vector3(radius * cos(angle), 0.075, radius * sin(angle))
		var pose := Transform3D(Basis.from_euler(Vector3(0.0, -angle + PI * 0.5, 0.0)), offset)
		_sinking.multimesh.set_instance_transform(i, water * pose.scaled_local(Vector3(0.7 + farewell, 1.0, 1.6)))
		_sinking.multimesh.set_instance_color(i, Color(FADE, foam * 0.90))


static func _surface(run, lane: float, z: float, camera: Camera3D) -> Transform3D:
	var water := Biomes.water_level("beach", run.road_z + z, run) + TerrainGrid.GROUND_Y
	return road_pose(run.road_z, lane, z, water, camera)


func _foam(node: MultiMeshInstance3D, mesh: Mesh, count: int) -> void:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.use_colors = true
	instances.mesh = mesh
	instances.instance_count = count
	node.multimesh = instances
	node.material_override = paint
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.hide()
	add_child(node)


static func _make_wave() -> ArrayMesh:
	var wave := SurfaceTool.new()
	wave.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		var a := -1.0 + float(i) * 0.2
		var b := a + 0.20
		var point_a := Vector3(a, 0.0, a * a * 0.80 + 0.09 * sin(a * 11.0))
		var point_b := Vector3(b, 0.0, b * b * 0.80 + 0.09 * sin(b * 11.0))
		var thickness_a := Vector3.BACK * (0.035 + 0.39 * (1.0 - a * a))
		var thickness_b := Vector3.BACK * (0.035 + 0.39 * (1.0 - b * b))
		wave.set_color(Color(1.0, 1.0, 1.0, 1.0 - absf((a + b) * 0.5)))
		for vertex: Vector3 in [point_a, point_b, point_a + thickness_a,
				point_b, point_b + thickness_b, point_a + thickness_a]:
			wave.set_normal(Vector3.UP)
			wave.add_vertex(vertex)
	return wave.commit()
