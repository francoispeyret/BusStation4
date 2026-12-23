extends "res://view/boss_actor.gd"

const Michu := preload("res://arcade/bosses/michu.gd")
const Model := preload("res://view/michu_model.gd")
const Blast := preload("res://view/michu_blast.gd")
const Models := preload("res://view/boss_models.gd")
const Shield := preload("res://view/coach_shield.gd")
const Items := preload("res://view/road_item_models.gd")
const WATER_ARC := 2.0

var _van := Model.new()
var _shield := Shield.make_panel()
var _fuse := ShaderMaterial.new()
var _grenade := _make_grenade(_fuse)
var _warning := MeshInstance3D.new()
var _blast := Blast.new()
var _stream := MeshInstance3D.new()
var _splash := MeshInstance3D.new()
var _drops := MultiMesh.new()
var _smoke := MultiMesh.new()
var _impact := MultiMesh.new()


static func stop_sign() -> Node3D:
	var pivot := Node3D.new()
	var sign := MeshInstance3D.new()
	sign.mesh = Items.model("stop_sign")
	sign.scale = Vector3.ONE * Michu.STOP_RADIUS / 1.04
	sign.position.y = -1.90 * sign.scale.y
	pivot.add_child(sign)
	return pivot


func launch_sign(prop: Node3D, index: int, elapsed: float) -> void:
	# La volée sort par le seuil central, puis rejoint les voies de la simulation.
	var begin := 0.16 + (2 - index) * 0.19
	var t := smoothstep(begin, begin + 0.37, elapsed)
	if t >= 1.0:
		return
	var launch := _van.to_global(Vector3(0, 3.2, 3.1 + 0.86 * index))
	var offset := Vector3.UP * 0.62 * sin(PI * t)
	prop.global_position = launch.lerp(prop.global_position, t) + offset
	prop.scale = Vector3.ONE * lerpf(0.52, 1.0, t)


static func _make_grenade(paint: ShaderMaterial) -> MeshInstance3D:
	paint.shader = Model.PAINT
	paint.set_shader_parameter("night", 1.0)
	var body := Models._surface(paint)
	Models._place(body, Models._oval, Vector3.ZERO, Vector3.ONE * 1.6, Color("#263853"))
	Models._tube(body, Vector3.UP * 0.6, Vector3.UP, 0.34, Models.CHROME)
	Models._box_at(body, Vector3(0.26, 1, 0), Vector3(0.94, 0.18, 0.42), Color("#ffb832"))
	var mesh := Models._commit(body)
	var band := Models._surface(Models._lit_paint)
	Models._tube(band, Vector3.DOWN * 0.13, Vector3.UP * 0.13, 0.82, Color("#ff3d38"))
	Models._commit(band, mesh)
	return Models._instance(mesh)


func _build(half: float) -> void:
	name = "SergeantMichu"
	add_child(_van)
	_van.fit_road(half)
	_van.add_child(_shield)
	_shield.position = Vector3(0, 0, 6.37)
	_shield.basis = Basis(Vector3.UP, PI).scaled_local(Vector3(half * 1.82, 6.33, 2.85))
	add_child(_grenade)
	add_child(_blast)
	_blast.prepare(_van)
	_warning.mesh = PlaneMesh.new()
	_warning.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var warning := ShaderMaterial.new()
	warning.shader = preload("res://view/spider_ground.gdshader")
	_warning.material_override = warning
	add_child(_warning)
	var mist := ShaderMaterial.new()
	mist.shader = preload("res://view/engine_smoke.gdshader")
	mist.set_shader_parameter("tint", Color("#bfcada"))
	mist.set_shader_parameter("size_scale", 1.8)
	Blast.batch(self, _smoke, QuadMesh.new(), mist, 24, true)
	var pipe := CylinderMesh.new()
	pipe.bottom_radius = 0.245
	pipe.top_radius = 0.43
	pipe.height = 1.0
	pipe.radial_segments = 10
	pipe.rings = 27
	_stream.mesh = pipe
	var water := ShaderMaterial.new()
	water.shader = preload("res://view/michu_jet.gdshader")
	water.set_shader_parameter("arch", WATER_ARC)
	_stream.material_override = water
	_stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stream.extra_cull_margin = WATER_ARC
	add_child(_stream)
	_splash.mesh = PlaneMesh.new()
	var ripple := ShaderMaterial.new()
	ripple.shader = preload("res://view/michu_wave.gdshader")
	ripple.set_shader_parameter("water", true)
	_splash.material_override = ripple
	_splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_splash)
	var drop := SphereMesh.new()
	drop.radial_segments = 8
	drop.rings = 4
	var color := Models._material(true)
	Blast.batch(self, _drops, drop, color, 89)
	Blast.batch(self, _impact, BoxMesh.new(), color, 22)


func render_boss(run, boss, camera: Camera3D, reduced_motion: bool) -> void:
	if not _van.get_parent():
		_build(run.road_half_width)
	var z: float = run.boss_relative_z(boss.z)
	var pose := road_pose(run.road_z, boss.lane, z, 0.0, camera)
	var elapsed: float = boss.exit_progress * boss.outro_seconds
	_smoke.visible_instance_count = 0
	_drops.visible_instance_count = 0
	_impact.visible_instance_count = 0
	var firing: bool = boss.attack == "jet" and boss.attack_warning <= 0.0 and not boss.exploded
	_stream.visible = firing
	_splash.visible = firing
	_warning.hide()
	_grenade.visible = boss.attack == "grenade" and boss.attack_warning > 0.0 and not boss.exploded
	if not boss.exploded and boss.attack != "grenade":
		_blast.hide()
	_van.visible = not boss.exploded
	if boss.exploded:
		_blast.render_blast(pose, elapsed - Michu.EXPLODE_AT, true, reduced_motion, boss.yaw)
		return
	var arrival: float = boss.entrance_progress * boss.entrance_seconds
	var drift := smoothstep(Michu.DRIFT_AT, Michu.ENTRANCE_SECONDS, arrival)
	var skid := sin(PI * drift) + sin(PI * smoothstep(Michu.SKID_AT, Michu.ROLL_AT, elapsed))
	var roll := clampf((elapsed - Michu.ROLL_AT) / (Michu.EXPLODE_AT - Michu.ROLL_AT), 0.0, 1.0)
	var angle := -0.07 * skid + roll * TAU * 2.0 if not reduced_motion else -0.12 * roll
	var pivot := Vector3.UP * 3.08
	var tilt := Basis(Vector3.UP, boss.yaw) * Basis(Vector3.BACK, angle)
	# Pendant les tonneaux, tenir compte des gyrophares lorsque le pavillon touche la route.
	var clearance := pivot.y if cos(angle) >= 0.0 else 4.54
	var lift: float = absf(cos(angle)) * clearance + absf(sin(angle)) * run.road_half_width
	if not reduced_motion:
		lift += 0.82 * absf(sin(roll * TAU * 2.0))
	_van.transform = pose * Transform3D(tilt, Vector3.UP * lift - tilt * pivot)
	_shield.visible = boss.invulnerability > 0.0
	if not reduced_motion and skid > 0.025:
		_skid(run.time, skid, run.road_half_width)
	var target := road_pose(run.road_z, boss.target_lane, run.boss_relative_z(boss.target_z), 0.076, camera)
	var local_target := _van.transform.affine_inverse() * target.origin
	_van.animate(run, boss, local_target, skid, lamp_level, reduced_motion)
	_render_attack(run, boss, target, reduced_motion)


func _skid(time: float, strength: float, half: float) -> void:
	_smoke.visible_instance_count = _smoke.instance_count
	for i in _smoke.instance_count:
		var seed := fposmod(i * 0.618, 1.0)
		var age := fposmod(seed + time * 1.8, 1.0)
		var side := (2 * (i % 2) - 1) * (half - 0.73)
		var point := _van.transform * Vector3(side, 0.17, 4.12 + 2.8 * age)
		point += Vector3(0, 2.2 * age, 4.3 * age)
		_smoke.set_instance_transform(i, Transform3D(Basis.IDENTITY, point))
		_smoke.set_instance_custom_data(i, Color(age, seed, 0.81, strength))


func _render_attack(run, boss: Michu, target: Transform3D, reduced: bool) -> void:
	match boss.attack:
		"jet":
			if boss.attack_warning > 0.0:
				_warn(target, Michu.JET_RADIUS, Michu.JET_HALF_DEPTH, 1.0 - boss.attack_warning / Michu.JET_WARNING)
			else:
				var origin := to_local(_van.mouth.global_position)
				_jet(origin, target, boss.attack_elapsed - Michu.JET_WARNING, reduced)
		"grenade":
			if boss.attack_warning > 0.0:
				_blast.hide()
				var t := boss.attack_elapsed / Michu.GRENADE_SECONDS
				_warn(target, Road.LANE_WIDTH, Michu.GRENADE_HALF_DEPTH, t)
				var origin := to_local(_van.mouth.global_position)
				_grenade.position = origin.lerp(target.origin + Vector3.UP * 0.66, t) + Vector3.UP * 17.0 * t * (1.0 - t)
				_grenade.rotation.x = 0.0 if reduced else TAU * t
				_fuse.set_shader_parameter("heat", 0.04 + 0.68 * smoothstep(0.59, 1.0, t))
			else:
				_blast.render_blast(target, boss.attack_elapsed - Michu.GRENADE_SECONDS, false, reduced)
		"baton":
			if boss.attack_warning > 0:
				_warn(target, Michu.STRIKE_HALF_WIDTH + run.BUS_HALF_WIDTH, Michu.STRIKE_HALF_DEPTH + run.BUS_HALF_LENGTH,
					1.0 - boss.attack_warning / Michu.STRIKE_AT)
			var age := boss.strike_progress - Michu.STRIKE_AT
			if not reduced and age >= 0.0 and age < 0.24:
				_strike(target, age / 0.24)


func _warn(target: Transform3D, width: float, depth: float, progress: float) -> void:
	_warning.show()
	_warning.transform = target.scaled_local(Vector3(width * 2, 1, depth * 2))
	(_warning.material_override as ShaderMaterial).set_shader_parameter("decal", Vector4(2, maxf(0, progress), 0, 1))


func _strike(target: Transform3D, t: float) -> void:
	_impact.visible_instance_count = _impact.instance_count
	for i in _impact.instance_count:
		var seed := fposmod(i * 0.618, 1.0)
		var direction := Vector3(cos(i * 2.4), 0, sin(i * 2.4))
		var pos := direction * (0.32 + t * (1.7 + seed * 2.1))
		pos.y = 0.09 + sin(t * PI) * (0.55 + seed * 0.75)
		var basis := Basis.looking_at(direction).scaled_local(Vector3(0.10, 0.08, 0.78) * (1.0 - t))
		_impact.set_instance_transform(i, target * Transform3D(basis, pos))
		_impact.set_instance_color(i, Color("#ffbb47").lerp(Color("#fff8cf"), seed))


func _jet(origin: Vector3, target: Transform3D, time: float, reduced: bool) -> void:
	# Un filet continu suit la buse. Les gouttelettes et l’écume restent autour du point de contact.
	var end := target.origin + Vector3.UP * Michu.JET_HEIGHT
	var delta := end - origin
	var clock := 0.0 if reduced else time
	var axis := Basis.looking_at(delta)
	var tube := axis * Basis(Vector3.RIGHT, -PI * 0.5)
	_stream.transform = Transform3D(tube.scaled_local(Vector3(1, delta.length(), 1)), origin.lerp(end, 0.5))
	(_stream.material_override as ShaderMaterial).set_shader_parameter("flow", clock)
	var radius := 1.36 + 0.23 * sin(clock * 15.0)
	_splash.transform = target.scaled_local(Vector3(radius, 1, radius))
	_drops.visible_instance_count = 0 if reduced else _drops.instance_count
	for i in _drops.visible_instance_count:
		var seed := fposmod(i * 0.618, 1.0)
		var t := fposmod(seed + clock * 1.72, 1.0)
		var radial := Vector3(cos(i * 2.4), 0, sin(i * 2.4))
		var pos: Vector3
		var size: Vector3
		var direction := axis
		var tint := Color("#258ced").lerp(Color("#d1fcff"), seed)
		if i < 36:
			pos = origin.lerp(end, t) + Vector3.UP * WATER_ARC * t * (1.0 - t)
			direction = Basis.looking_at(delta + Vector3.UP * WATER_ARC * (1.0 - 2.0 * t))
			pos += axis * Vector3(radial.x, radial.z, 0.0) * (0.27 + 0.58 * t * seed)
			size = Vector3(0.112, 0.112, 0.53 + 1.43 * seed)
		else:
			var spray := radial * (0.76 + 1.42 * seed)
			var lift := 2.4 + 2.7 * sin(i * 3.57)
			pos = end + spray * t + Vector3.UP * (lift * t - 6.0 * t * t)
			direction = Basis.looking_at(spray + Vector3.UP * (lift - 12.0 * t))
			size = Vector3(0.16, 0.16, 0.61) * (1.15 - 0.7 * t)
		_drops.set_instance_transform(i, Transform3D(direction.scaled_local(size), pos))
		_drops.set_instance_color(i, tint)
