extends "res://view/boss_actor.gd"

const Michu := preload("res://arcade/bosses/michu.gd")
const Model := preload("res://view/michu_model.gd")
const Shield := preload("res://view/coach_shield.gd")
const Lights := preload("res://view/vehicle_lights.gd")
const Items := preload("res://view/road_item_models.gd")
const SCAN_TIME := 1.65

var _van: MeshInstance3D
var _wheels: Array[MeshInstance3D] = []
var _doors: Array[MeshInstance3D] = []
var _spots: Array[SpotLight3D] = []
var _beacons: Array[StandardMaterial3D] = []
var _nozzle := Model.nozzle()
var _shield := Shield.make_panel()
var _arm := Node3D.new()
var _upper := MeshInstance3D.new()
var _lower := MeshInstance3D.new()
var _elbow := MeshInstance3D.new()
var _club := Model.club()
var _grenade := Model.grenade()
var _warning := MeshInstance3D.new()
var _glow := OmniLight3D.new()
var _drops := MultiMesh.new()
var _smoke := MultiMesh.new()
var _fire := MultiMesh.new()


static func stop_sign() -> Node3D:
	var pivot := Node3D.new()
	var sign := MeshInstance3D.new()
	sign.mesh = Items.model("stop_sign")
	sign.scale = Vector3.ONE * Michu.STOP_RADIUS / 1.04
	sign.position.y = -1.90 * sign.scale.y
	pivot.add_child(sign)
	return pivot


func _build(half: float) -> void:
	name = "SergeantMichu"
	_van = Model.van(half)
	_van.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_van)
	_van.add_child(_nozzle)
	_nozzle.position = Model.PUMP
	_van.add_child(_shield)
	_shield.position = Vector3(0, 0, 6.37)
	_shield.basis = Basis(Vector3.UP, PI).scaled_local(Vector3(half * 1.82, 6.33, 2.85))
	var tire := Model.wheel()
	for side: float in [-1, 1]:
		var door := Model.door(side)
		_van.add_child(door)
		door.position = Model.HINGE * Vector3(side, 1, 1)
		_doors.append(door)
		for axle: float in [-4.3, 1.58, 4.12]:
			var wheel := MeshInstance3D.new()
			wheel.mesh = tire
			_van.add_child(wheel)
			wheel.position = Vector3(side * (half - 0.73), Model.WHEEL_RADIUS, axle)
			_wheels.append(wheel)
		_add_lights(side, half)
	_van.add_child(_arm)
	_arm.add_child(_upper)
	_arm.add_child(_lower)
	_arm.add_child(_elbow)
	_arm.add_child(_club)
	_upper.mesh = Model.link()
	_lower.mesh = _upper.mesh
	_elbow.mesh = SphereMesh.new()
	_elbow.scale = Vector3.ONE * 1.52
	var joint := StandardMaterial3D.new()
	joint.albedo_color = Model.GOLD
	_elbow.material_override = joint
	add_child(_grenade)
	add_child(_warning)
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE
	_warning.mesh = plane
	_warning.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var warning := ShaderMaterial.new()
	warning.shader = preload("res://view/spider_ground.gdshader")
	_warning.material_override = warning
	_glow.light_color = Color("#ff8b38")
	add_child(_glow)
	var mist := ShaderMaterial.new()
	mist.shader = preload("res://view/engine_smoke.gdshader")
	mist.set_shader_parameter("tint", Color("#bfcada"))
	mist.set_shader_parameter("size_scale", 2.3)
	_batch(_smoke, QuadMesh.new(), mist, 24)
	var drop := SphereMesh.new()
	drop.radial_segments = 8
	drop.rings = 4
	var color := StandardMaterial3D.new()
	color.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	color.vertex_color_use_as_albedo = true
	color.vertex_color_is_srgb = true
	_batch(_drops, drop, color, 150)
	var flame := ShaderMaterial.new()
	flame.shader = preload("res://view/spider_light.gdshader")
	flame.set_shader_parameter("fire", true)
	_batch(_fire, drop, flame, 24)


func _batch(batch: MultiMesh, mesh: Mesh, paint: Material, amount: int) -> void:
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.use_custom_data = batch == _smoke
	batch.use_colors = batch != _smoke
	batch.instance_count = amount
	var part := MultiMeshInstance3D.new()
	part.extra_cull_margin = 32.0
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.material_override = paint
	part.multimesh = batch
	add_child(part)


func _add_lights(side: float, half: float) -> void:
	var spot := Lights.headlight(Vector3(side * (half - 1.45), 6.96, 4.87), 44, 13, 0)
	spot.light_color = Color.WHITE
	spot.add_child(Model.floodlight())
	_van.add_child(spot)
	_spots.append(spot)
	var cone := CylinderMesh.new()
	cone.radial_segments = 16
	cone.top_radius = 0.44
	cone.bottom_radius = 4.0
	cone.height = 21.0
	cone.cap_bottom = false
	var shaft := MeshInstance3D.new()
	shaft.mesh = cone
	shaft.rotation.x = PI * 0.5
	shaft.position.z = -10.5
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var veil := ShaderMaterial.new()
	veil.shader = preload("res://view/michu_beam.gdshader")
	shaft.material_override = veil
	spot.add_child(shaft)
	var flash := StandardMaterial3D.new()
	flash.albedo_color = Color("#168cff") if side < 0 else Color("#ff3143")
	flash.emission_enabled = true
	flash.emission = flash.albedo_color
	_beacons.append(flash)
	var bar := MeshInstance3D.new()
	bar.mesh = BoxMesh.new()
	bar.scale = Vector3(2.42, 0.54, 0.76)
	bar.position = Vector3(1.25 * side, 6.4, -4.51)
	bar.material_override = flash
	_van.add_child(bar)


func _scan(time: float, key: int, reduced: bool) -> void:
	for i in 2:
		var side := 2.0 * i - 1.0
		var spot := _spots[i]
		var phase := time / SCAN_TIME + 0.42 * i
		var tick := floori(phase)
		var aim := Vector3(side * 7.0, 0, 22)
		if not reduced:
			aim = _scan_point(tick, key, i).lerp(_scan_point(tick + 1, key, i), smoothstep(0, 1, phase - tick))
		spot.basis = Basis.looking_at(aim - spot.position)
		spot.light_energy = lerpf(8.0, 4.1, lamp_level)
		_beacons[i].emission_energy_multiplier = 1.15 if reduced else 1.7 + side * 1.55 * sin(time * 11.0)


static func _scan_point(tick: int, key: int, i: int) -> Vector3:
	# Les faisceaux visitent tour à tour la chaussée et les façades sans consommer le tirage de la partie.
	var seed := float(hash([key, tick, i]) & 0xffff) / 65535.0
	if (tick + i) % 2 == 0:
		return Vector3(10.0 * seed - 5.0, 0, 17.0 + 14.0 * seed)
	return Vector3((2 * i - 1) * (12.0 + 9.0 * seed), 2.0 + seed * 6.0, 19.0)


func render_boss(run, boss, camera: Camera3D, reduced_motion: bool) -> void:
	if not _van:
		_build(run.road_half_width)
	var z: float = run.boss_relative_z(boss.z)
	var pose := road_pose(run.road_z, boss.lane, z, 0.0, camera)
	var elapsed: float = boss.exit_progress * boss.outro_seconds
	var arrival: float = boss.entrance_progress * boss.entrance_seconds
	var drift := smoothstep(Michu.DRIFT_AT, Michu.ENTRANCE_SECONDS, arrival)
	var skid := sin(PI * drift) + sin(PI * smoothstep(Michu.SKID_AT, Michu.ROLL_AT, elapsed))
	var roll := clampf((elapsed - Michu.ROLL_AT) / (Michu.EXPLODE_AT - Michu.ROLL_AT), 0.0, 1.0)
	var angle := -0.07 * skid + roll * TAU * 2.0 if not reduced_motion else -0.25 * roll
	# Rotation autour du centre du fourgon. Les angles de caisse soulèvent l'essieu à chaque rebond.
	var pivot := Vector3.UP * 3.08
	var tilt := Basis(Vector3.UP, boss.yaw) * Basis(Vector3.BACK, angle)
	var lift: float = absf(cos(angle)) * pivot.y + absf(sin(angle)) * run.road_half_width
	_van.transform = pose * Transform3D(tilt, Vector3.UP * lift - tilt * pivot)
	_van.visible = not boss.exploded
	_shield.visible = boss.invulnerability > 0.0
	_van.set_surface_override_material(0, Model._flash_paint if run.time - boss.last_hit_at < 0.13 else null)
	var rotation_angle := -Road.metres_at_z(run.road_z + z) / Model.WHEEL_RADIUS
	for wheel in _wheels:
		wheel.rotation.x = rotation_angle
	_scan(run.time, run.course_seed, reduced_motion)
	_smoke.visible_instance_count = 0
	_drops.visible_instance_count = 0
	_fire.visible_instance_count = 0
	_glow.hide()
	if not reduced_motion and skid > 0.025:
		_skid(run.time, skid, run.road_half_width)
	_render_attack(run, boss, camera, reduced_motion)
	if boss.exploded:
		_blast(pose, elapsed - Michu.EXPLODE_AT, true, reduced_motion)


func _skid(time: float, strength: float, half: float) -> void:
	_smoke.visible_instance_count = _smoke.instance_count
	for i in _smoke.instance_count:
		var seed := fposmod(i * 0.618, 1.0)
		var age := fposmod(seed + time * 1.8, 1.0)
		var side := (2 * (i % 2) - 1) * (half - 0.9)
		var point := _van.transform * Vector3(side, 0.17, 4.25 + 2.8 * age)
		point += Vector3(0, 2.2 * age, 4.3 * age)
		_smoke.set_instance_transform(i, Transform3D(Basis.IDENTITY, point))
		_smoke.set_instance_custom_data(i, Color(age, seed, 0.81, strength))


func _render_attack(run, boss: Michu, camera: Camera3D, reduced: bool) -> void:
	var target := road_pose(run.road_z, boss.target_lane, run.boss_relative_z(boss.target_z), 0.076, camera)
	var point := target.origin + Vector3.UP * Michu.JET_HEIGHT
	_warning.hide()
	_grenade.hide()
	_arm.hide()
	for door in _doors:
		door.rotation.y = 0
	_nozzle.basis = Basis.IDENTITY
	match boss.attack:
		"jet":
			var direction := _van.transform.affine_inverse() * point - Model.PUMP
			_nozzle.basis = Basis.looking_at(direction + Vector3.UP * 1.9, Vector3.UP, true)
			if boss.attack_warning > 0.0:
				_warn(target, Michu.JET_RADIUS, Michu.JET_HALF_DEPTH, 1.0 - boss.attack_warning / Michu.JET_WARNING)
			else:
				_jet(_van.transform * _nozzle.transform * Model.MOUTH, point, boss.attack_elapsed, reduced)
		"grenade":
			if boss.attack_warning > 0.0:
				var t := boss.attack_elapsed / Michu.GRENADE_SECONDS
				_warn(target, Road.LANE_WIDTH, Michu.GRENADE_HALF_DEPTH, t)
				_grenade.show()
				var origin := _van.transform * (Model.PUMP + Model.MOUTH)
				_grenade.position = origin.lerp(target.origin + Vector3.UP * 0.66, t) + Vector3.UP * 17.0 * t * (1.0 - t)
				_grenade.rotation.x = 0.0 if reduced else TAU * t
			else:
				_blast(target, boss.attack_elapsed - Michu.GRENADE_SECONDS, false, reduced)
		"baton":
			if boss.attack_warning > 0:
				# Marquer les positions dangereuses du centre du car, même sous la carrosserie.
				_warn(target, Michu.STRIKE_HALF_WIDTH + run.BUS_HALF_WIDTH, Michu.STRIKE_HALF_DEPTH + run.BUS_HALF_LENGTH,
					1.0 - boss.attack_warning / Michu.STRIKE_AT)
			_swing(boss, _van.transform.affine_inverse() * target.origin)


func _warn(target: Transform3D, width: float, depth: float, progress: float) -> void:
	_warning.show()
	_warning.transform = target.scaled_local(Vector3(width * 2, 1, depth * 2))
	(_warning.material_override as ShaderMaterial).set_shader_parameter("decal", Vector4(2, maxf(0, progress), 0, 1))


func _swing(boss: Michu, target: Vector3) -> void:
	var left := Michu.STRIKE_COUNT + 2.0 * Michu.BATON_OPEN - boss.attack_elapsed
	var time := minf(boss.attack_elapsed, left) / Michu.BATON_OPEN
	var hinges := smoothstep(0.0, 0.65, time)
	for door in _doors:
		door.rotation.y = signf(door.position.x) * hinges * 1.98
	var reach := smoothstep(0.52, 1.18, time)
	if reach <= 0.01:
		return
	_arm.show()
	var t := boss.strike_progress
	var drop := smoothstep(0.43, Michu.STRIKE_AT, t) * (1.0 - smoothstep(Michu.STRIKE_AT, 1.0, t))
	# Les trois gestes reviennent à la même garde avant de choisir la prochaine cible.
	var sweep := smoothstep(0.0, 0.42, t) * (1.0 - smoothstep(Michu.STRIKE_AT, 1.0, t))
	var side := 1.0 if boss.strike_index % 2 == 0 else -1.0
	var guard := Vector3(0, 5.3, 10.2)
	var fist := target + Vector3(side * (1.0 - drop), 6.1 - 2.2 * drop, -1.32 * (1.0 - drop))
	var hand := Model.SHOULDER.lerp(guard.lerp(fist, sweep), reach)
	var hinge := Model.SHOULDER.lerp(hand, 0.42) + Vector3(side * 3.92 * sweep, 3.1, 0) * reach
	_link(_upper, Model.SHOULDER, hinge)
	_link(_lower, hinge, hand)
	_elbow.position = hinge
	_club.position = hand
	_club.rotation = Vector3(lerpf(0.36, PI, drop), 0, -side * 0.88 * sweep * (1.0 - drop))
	_club.scale = Vector3.ONE * reach


static func _link(part: MeshInstance3D, a: Vector3, b: Vector3) -> void:
	var delta := b - a
	part.transform = Transform3D(Basis.looking_at(delta).scaled_local(Vector3(1, 1, delta.length())), a.lerp(b, 0.5))


func _jet(origin: Vector3, end: Vector3, time: float, reduced: bool) -> void:
	_drops.visible_instance_count = _drops.instance_count
	var axis := Basis.looking_at(end - origin)
	for i in _drops.instance_count:
		var seed := float(hash(i) & 0xffff) / 65535.0
		var t := fposmod(0.618 * i + (0.0 if reduced else time * 2.0), 1.0)
		var radial := Vector3(cos(i * 2.4), 0, sin(i * 2.4))
		var pos: Vector3
		var size: Vector3
		var direction := axis
		if i < 64:
			pos = origin.lerp(end, t) + Vector3.UP * (2.0 * t * (1.0 - t))
			pos += radial * seed * (0.12 + 0.64 * t)
			size = Vector3(0.52, 0.52, 3.18) * (1.0 - 0.66 * seed)
		else:
			t = fposmod(seed + (0.0 if reduced else time * 1.6), 1.0)
			var spray := radial * (0.76 + 1.42 * seed)
			var lift := 2.6 + 3.46 * sin(i * 3.57)
			pos = end + spray * t + Vector3.UP * (lift * t - 6.0 * t * t)
			direction = Basis.looking_at(spray + Vector3.UP * (lift - 12.0 * t))
			size = Vector3(0.16, 0.16, 0.61) * (1.15 - 0.82 * t)
		_drops.set_instance_transform(i, Transform3D(direction.scaled_local(size), pos))
		_drops.set_instance_color(i, Color("#128ee0").lerp(Model.FROST, seed))


func _blast(pose: Transform3D, age: float, finale: bool, reduced: bool) -> void:
	var duration := Michu.OUTRO_SECONDS - Michu.EXPLODE_AT if finale else Michu.BLAST_SECONDS
	var strength := 2.25 if finale else 1.0
	var t := clampf(age / duration, 0.0, 1.0)
	if t >= 1:
		return
	_glow.show()
	_glow.position = pose.origin + Vector3.UP * strength
	_glow.light_energy = (2.0 if reduced else 6.0) * (1.0 - smoothstep(0.03, 0.77, t))
	_glow.omni_range = 14.0 * strength
	var width := strength * (2.0 + 23.0 * t)
	_warning.show()
	_warning.transform = pose.translated_local(Vector3.UP * 0.06).scaled_local(Vector3(width, 1, width))
	(_warning.material_override as ShaderMaterial).set_shader_parameter("decal", Vector4(4, 0, 0, 1.0 - t))
	_fire.visible_instance_count = 10 if reduced else _fire.instance_count
	_smoke.visible_instance_count = _fire.visible_instance_count
	_drops.visible_instance_count = 0 if reduced else _fire.visible_instance_count
	for i in _fire.visible_instance_count:
		var seed := float(hash(i) & 0xffff) / 65535.0
		var radial := Vector3(cos(2.4 * i), 0, sin(2.4 * i))
		var drift := radial * (0.47 + 3.42 * seed) * smoothstep(0, 0.46, t)
		var pos := drift + Vector3.UP * (0.55 + t * (3.15 + 8.6 * (1.0 - seed)) - t * t * 3.34)
		var size := (1.8 + 1.8 * seed) * (0.25 + 0.75 * sin(PI * pow(t, 0.56))) * (1.0 - t)
		var fire := Color("#ffe671").lerp(Color("#ff4513"), minf(1, t + (i % 3) * 0.37))
		_fire.set_instance_transform(i, pose * Transform3D(Basis.from_scale(Vector3.ONE * size * strength), pos * strength))
		_fire.set_instance_color(i, fire)
		var plume := pos + Vector3.UP * t * (1.7 + seed)
		_smoke.set_instance_transform(i, Transform3D(Basis.IDENTITY, pose * (plume * strength)))
		_smoke.set_instance_custom_data(i, Color(t, seed, strength, smoothstep(0.27, 0.86, t)))
		if not reduced:
			var direction := radial + Vector3.UP * (0.2 + seed * 1.6)
			var streak := Basis.looking_at(direction).scaled_local(Vector3(0.16, 0.16, 1.92) * strength * (1.0 - t))
			var chip := direction * (0.3 + 15.0 * t) + Vector3.UP * (0.4 - 15.0 * t * t)
			_drops.set_instance_transform(i, pose * Transform3D(streak, chip * strength))
			_drops.set_instance_color(i, Model.GOLD)
