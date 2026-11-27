extends Node3D
## Effets échantillonnés sur run.time. Les positions d'impact restent fixes dans le repère de la route.

const Props = preload("res://view/road_props.gd")
const ShoulderSpray = preload("res://view/shoulder_spray.gd")
const SPARK_COUNT := 384
var _props := Props.new()
var _pack := Node3D.new()
var _motor: MeshInstance3D
var _plume: MeshInstance3D
var _sparks := MultiMeshInstance3D.new()
var _spark_paint := ShaderMaterial.new()
var reduced_motion := false
var _glow := MeshInstance3D.new()
var _glow_paint := ShaderMaterial.new()
var _prepare_boost := true
var _spray := ShoulderSpray.new()
var _parts := {}
var _drawn := {}
var _origin_z := 0.0
var _frame := Transform3D.IDENTITY

func _ready() -> void:
	add_child(_pack)
	_motor = _props.make_prop("rocketMotor")
	_plume = _props.make_prop("rocketFlame")
	_spark_paint.shader = preload("res://view/boost_sparks.gdshader")
	_sparks.material_override = _spark_paint
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ribbon := QuadMesh.new()
	ribbon.subdivide_depth = 5
	var streaks := MultiMesh.new()
	streaks.transform_format = MultiMesh.TRANSFORM_3D
	streaks.mesh = ribbon
	streaks.instance_count = SPARK_COUNT
	for i in SPARK_COUNT:
		streaks.set_instance_transform(i, Transform3D.IDENTITY)
	_sparks.multimesh = streaks
	# Les trajectoires calculées dans le shader dépassent le quad d'origine.
	_sparks.custom_aabb = AABB(Vector3(-7, -4, -0.5), Vector3(14, 8, 10))
	for attachment in [_motor, _plume, _glow, _sparks]:
		_pack.add_child(attachment)
		attachment.hide()
	_glow_paint.shader = preload("res://view/scenery_shadow.gdshader")
	_glow_paint.set_shader_parameter("bend_with_terrain", false)
	_glow_paint.render_priority = 1
	_glow.material_override = _glow_paint
	_glow.mesh = BoxMesh.new()
	_glow.scale = Vector3.ONE * 16.0
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parts["boostHalo"] = [_new_impact("boostHalo")]
	add_child(_spray)

func render_run(run, coach: Node3D, model: Dictionary, shoulder_color: Callable, showroom := false, night := 0.0) -> void:
	if _prepare_boost:
		_prepare_boost = false
		if DisplayServer.get_name() != "headless":
			_warm_boost(coach)
	visible = not showroom
	if showroom:
		return
	_props.set_night(night)
	_pack.global_transform = coach.global_transform
	_origin_z = run.road_z
	_propulsion(run, model, night)
	_spray.render_run(run, shoulder_color)
	_drawn.clear()
	for hit in run.impacts:
		_impact(run, hit)
	for kind: String in _parts:
		var pool: Array = _parts[kind]
		for i in range(_drawn.get(kind, 0), pool.size()):
			pool[i].hide()

func _warm_boost(coach: Node3D) -> void:
	# Compatibility compile un matériau à son premier dessin. Ces deux copies
	# partagent les matériaux du turbo et restent sous la chaussée du garage.
	var warmup := Node3D.new()
	coach.add_child(warmup)
	warmup.position.y = -0.6
	var sparks := _sparks.duplicate() as MultiMeshInstance3D
	warmup.add_child(sparks)
	sparks.position.y = -2.0
	sparks.show()
	var halo := (_parts["boostHalo"][0] as MeshInstance3D).duplicate() as MeshInstance3D
	warmup.add_child(halo)
	halo.scale = Vector3(1.47, 1.0, 2.88)
	halo.show()
	RenderingServer.frame_post_draw.connect(warmup.queue_free, CONNECT_ONE_SHOT)

func _propulsion(run, model: Dictionary, night: float) -> void:
	var t: float = run.time
	var powered: bool = run.rocket_remaining > 0.0
	_motor.visible = powered
	_plume.visible = powered
	_glow.visible = powered
	var tail: float = -model.taillamp[2]
	if powered:
		var pulse := 0.5 + 0.28 * sin(31.0 * t) + 0.22 * sin(49.0 * t + 0.6)
		var length := 2.04 + 1.04 * pulse
		var width := 0.91 + 0.18 * sin(35.0 * t)
		_motor.position = Vector3(0, model.height + 0.20, tail + 1.09)
		_plume.position = _motor.position
		_plume.scale = Vector3(width, width, length)
		_glow.position = _motor.position + Vector3.BACK * length * 0.65
		_glow_paint.set_shader_parameter("rocket_power", (0.87 + 0.13 * pulse) * lerpf(0.38, 1.15, night))
	_sparks.visible = run.boost > 0.0
	if _sparks.visible:
		_sparks.position = Vector3(0, model.taillamp[1] * 0.52, tail + 0.04)
		_sparks.multimesh.visible_instance_count = 128 if reduced_motion else SPARK_COUNT
		_spark_paint.set_shader_parameter("nozzle_spacing", model.taillamp[0] * 0.9)
		_spark_paint.set_shader_parameter("spark_clock", t)

func _impact(run, hit: Dictionary) -> void:
	var age: float = run.time - hit.start
	var p: float = age / hit.duration
	if p < 0.0 or p >= 1.0:
		return
	var moving: bool = hit.type == "repair" or hit.type == "boost"
	var z: float = run.road_z if moving else hit.z
	var x: float = run.road_x(z) + run.lane_x * run.LANE_WIDTH if moving else hit.x
	var yaw: float = run.world_heading if moving else hit.yaw
	_frame = Transform3D(Basis(Vector3.UP, -yaw), Vector3(x, 0, _origin_z - z))
	match hit.type:
		"cone":
			var verge := maxf(2.2, 1.5 * run.LANE_WIDTH - hit.side * (hit.x - run.road_x(hit.z)) + 1.9)
			_part("cone", hit.side * verge * p * (1.5 - 0.5 * p), 8 * p - 6.4 * p * p,
				hit.speed * age * (1.04 - 0.20 * p), hit.side * p * 2.4, -hit.side * p * 5.9,
				p * 3.4, Vector3.ONE, 1.0 - smoothstep(0.52, 1.0, p))
		"barrier":
			var fall := smoothstep(0.08, 0.51, p)
			var crush := smoothstep(0, 0.40, p)
			var pitch := fall * PI * 0.5
			var depth := 1.0 - 0.46 * crush
			var skid := 1.0 - pow(1.0 - minf(1.0, p / 0.60), 3.0)
			_part("barrier", hit.side * 1.90 * skid, 0.01 + 0.425 * depth * sin(pitch),
				(2.0 + hit.speed * 0.36) * skid, hit.side * 0.16 * fall, 0, pitch,
				Vector3(1.0 + 0.11 * crush, 1.0 - 0.29 * crush, depth), 1.0 - smoothstep(0.57, 1.0, p))
		"oil":
			_water(p)
		"repair", "boost":
			_pickup(p, hit.type == "repair")

func _water(p: float) -> void:
	var spread := 1.0 - (1.0 - p) * (1.0 - p)
	_part("oil", 0, 0, 0, 0, 0, 0, Vector3(1 + 1.38 * spread, 1, 1 + 0.80 * spread), 1 - smoothstep(0.32, 1, p))
	_part("waterRipple", 0, 0.048, 0, 0, 0, 0, Vector3(1.10 + 2.2 * spread, 1, 1.05 + 1.27 * spread), 0.72 * sin(PI * p))
	for i in 6:
		var side := 1.0 if i % 2 else -1.0
		var row := floorf(i * 0.5)
		var t := minf(1, p / (0.63 + 0.09 * row))
		_part("waterDrop", side * (0.70 + (0.95 + 0.38 * row) * t), 0.11 + 3.7 * t * (1 - t),
			(row - 1) * 0.64 + 1.35 * t, 0, -side * t * 0.9, 0, Vector3.ONE * (0.80 + 0.18 * row),
			(1 - smoothstep(0.60, 1.0, t)) * smoothstep(0.0, 0.08, p))

func _pickup(p: float, repair: bool) -> void:
	var spread := 1.0 - (1.0 - p) * (1.0 - p)
	var strength := (1.0 - smoothstep(0.24, 1.0, p)) * (0.40 + 0.60 * smoothstep(0, 0.12, p))
	var ring := "repairHalo" if repair else "boostHalo"
	_part(ring, 0, 0.055, 0, 0, 0, 0, Vector3(1.47 + 1.13 * spread, 1, 2.88 + 1.23 * spread), 0.92 * strength)
	if repair:
		_part(ring, 0, 0.050, 0, 0, 0, 0, Vector3(1.48 + 1.60 * spread, 1, 2.90 + 1.73 * spread), 0.29 * strength)
		for i in 8:
			var t := (p - (i % 3) * 0.065) / 0.84
			if t <= 0 or t >= 1:
				continue
			var side := 1 if i % 2 else -1
			var row := floorf(i * 0.5)
			_part("repairSpark", side * (1.28 + 0.65 * t), 0.60 + 2.65 * t + row * 0.16,
				(row - 1.5) * 1.43, 0, side * t * 0.30, 0.48, Vector3.ONE * (0.58 + 0.64 * sin(t * PI)), sin(t * PI))

func _new_impact(kind: String) -> MeshInstance3D:
	var part := _props.make_prop(kind)
	var paint: StandardMaterial3D = part.mesh.surface_get_material(0).duplicate()
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	part.material_override = paint
	part.hide()
	add_child(part)
	return part

func _part(kind: String, across: float, y: float, forward: float, turn: float, roll: float, pitch: float, size: Vector3, alpha: float) -> void:
	if alpha <= 0.0:
		return
	if not _parts.has(kind):
		_parts[kind] = []
	var pool: Array = _parts[kind]
	var index: int = _drawn.get(kind, 0)
	if index == pool.size():
		pool.append(_new_impact(kind))
	var actor: MeshInstance3D = pool[index]
	var pose := Basis(Vector3.UP, -turn) * Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, -pitch)
	actor.transform = _frame * Transform3D(pose * Basis.from_scale(size), Vector3(across, y, -forward))
	actor.material_override.albedo_color.a = alpha
	actor.show()
	_drawn[kind] = index + 1
