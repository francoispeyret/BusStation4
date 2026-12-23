extends "res://view/boss_actor.gd"

const Spider := preload("res://arcade/bosses/spider.gd")
const Model := preload("res://view/spider_model.gd")
const Burst := preload("res://view/spider_burst.gd")
const GROUND_SHADER := preload("res://view/spider_ground.gdshader")
const LIGHT_SHADER := preload("res://view/spider_light.gdshader")
const SMOKE_SHADER := preload("res://view/engine_smoke.gdshader")
const SCORCH_CAPACITY := Spider.SCORCH_CAPACITY
const PUFF_CAPACITY := 64
const DISCHARGE_RECOIL_SECONDS := 0.35
const DISCHARGE_MAX_FRAME_STEP := 1.0 / 30.0
const DISCHARGE_CATCH_UP := 0.50

var _model := Model.new()
var _beam: MeshInstance3D
var _beam_halo: MeshInstance3D
var _sweep_guide: MeshInstance3D
var _sweep_target: MeshInstance3D
var _impact: MeshInstance3D
var _charge_orb: MeshInstance3D
var _warning: MeshInstance3D
var _burst := Burst.new()
var _barrel_light := OmniLight3D.new()
var _impact_light := OmniLight3D.new()
var _rim_light := OmniLight3D.new()
var _halos: Array[MeshInstance3D] = []
var _flare: MeshInstance3D
var _beam_paint := ShaderMaterial.new()
var _eyes: Array[SpotLight3D] = []
var _shafts: Array[MeshInstance3D] = []
var _pools: Array[MeshInstance3D] = []
var _smoke: MultiMesh
var _scorches: MultiMesh
var _smoke_count := 0
var _plane := PlaneMesh.new()
var _filament := CylinderMesh.new()
var _cone := CylinderMesh.new()
var _plume := SphereMesh.new()
var _shaft_paint := ShaderMaterial.new()
var _glow_paint: StandardMaterial3D
var _discharge: Dictionary = {}
var _discharge_age := DISCHARGE_RECOIL_SECONDS
var _discharge_frame := -1
var _wrecked := false


func _ready() -> void:
	name = "AraigneeMecanique"
	_model.name = "Araignee"
	add_child(_model)
	_plane.size = Vector2.ONE
	for cylinder in [_filament, _cone]:
		cylinder.height = 1.0
		cylinder.radial_segments = 12
		cylinder.rings = 0
		cylinder.top_radius = 1.0
		cylinder.bottom_radius = 1.0
		cylinder.cap_top = false
		cylinder.cap_bottom = false
	_cone.top_radius = 0.07
	_plume.radial_segments = 10
	_plume.rings = 4
	_shaft_paint.shader = LIGHT_SHADER
	_glow_paint = _paint(Color(1.0, 0.45, 0.15, 0.83), true)
	_beam_paint.shader = preload("res://view/spider_beam.gdshader")
	_beam_halo = _mesh("Halo laser", _filament, _beam_paint)
	_beam = _mesh("Rayon laser", _filament, _paint(Color("#ffe585")))
	_sweep_guide = _mesh("Faisceau de visée", _filament, _paint(Color("#ffbf63")))
	_sweep_target = _mesh("Cible du balayage", _plane, _ground(2.0))
	_impact = _mesh("Impact du rayon", _plume, _paint(Color("#ffc078"), true))
	_charge_orb = _mesh("Charge du canon", _plume, _glow_paint)
	_warning = _mesh("Zone à évacuer", _plane, _ground(2.0))
	add_child(_burst)
	_burst.prepare(_model)
	_flare = Burst.flare(self, "Lueur de la bouche", Color("#ff8032"))
	for lamp in [_barrel_light, _impact_light, _rim_light]:
		lamp.omni_attenuation = 0.9
		lamp.hide()
		add_child(lamp)
	_barrel_light.light_color = Color("#ff9a42")
	_barrel_light.omni_range = 10.0
	_impact_light.light_color = Color("#ff601e")
	_impact_light.omni_range = 6.0
	_rim_light.light_color = Color("#57dfff")
	_rim_light.omni_range = 12.0
	for i in Model.EYES.size():
		var lamp := SpotLight3D.new()
		lamp.name = "Projecteur %d" % (i + 1)
		lamp.light_color = Color("#ff3025")
		lamp.spot_range = 39.0
		lamp.spot_attenuation = 0.66
		lamp.spot_angle = 11.0
		lamp.spot_angle_attenuation = 1.6
		add_child(lamp)
		_eyes.append(lamp)
		_halos.append(Burst.flare(self, "Reflet rouge %d" % i, Color(1.0, 0.13, 0.035, 0.56)))
		_shafts.append(_mesh("Faisceau %d" % (i + 1), _cone, _shaft_paint))
		_pools.append(_mesh("Foyer %d" % (i + 1), _plane, _ground(3.0)))
	var haze := ShaderMaterial.new()
	haze.shader = SMOKE_SHADER
	haze.set_shader_parameter("tint", Color(0.21, 0.18, 0.215, 0.79))
	haze.set_shader_parameter("size_scale", 3.6)
	_smoke = Burst.batch(self, "Fumée noire", QuadMesh.new(), haze, PUFF_CAPACITY, true)
	_scorches = Burst.batch(self, "Traces brûlées", _plane, _ground(1.0, true), SCORCH_CAPACITY, true)


func render_boss(run, boss, camera: Camera3D, reduced_motion: bool) -> void:
	var pose := road_pose(run.road_z, boss.lane, run.boss_relative_z(boss.z), 0.0, camera)
	var beam_target := road_pose(run.road_z, boss.beam_lane, run.boss_relative_z(boss.beam_z), Spider.BEAM_HEIGHT, camera).origin
	var charge_pose := road_pose(run.road_z, boss.target_lane, run.boss_relative_z(boss.charge_z), 0.08, camera)
	var now: float = run.time
	var charging: bool = boss.active and boss.attack_warning > 0.0
	_burst.reset()
	_update_discharge(boss.explosions, now)
	var recoil := 0.0
	if boss.active and _discharge_age < DISCHARGE_RECOIL_SECONDS:
		charge_pose = road_pose(run.road_z, _discharge.lane, _discharge.absolute_z - run.road_z, 0.16, camera)
		recoil = 1.0 - smoothstep(0.0, DISCHARGE_RECOIL_SECONDS, _discharge_age)
	var entered: float = boss.entrance_progress * boss.entrance_seconds
	var gait := smoothstep(Spider.ENTRANCE_MOVE_AT, Spider.ENTRANCE_MOVE_AT + 0.55, entered)
	var heat: float = boss.charge_progress if charging else 0.0
	var glow := maxf(boss.outro_glow, heat * 0.63)
	_model.visible = not boss.exploded
	_model.transform = pose
	_rim_light.visible = _model.visible and lamp_level > 0.0
	_rim_light.position = pose * Vector3(-1.6, 5.2, -2.0)
	_rim_light.light_energy = lamp_level * (1.3 + heat * 1.4) * (1.0 - boss.collapse_progress)
	if _model.visible or not _wrecked:
		_wrecked = boss.exploded
		var stomp_age: float = now - boss.stomp_started_at
		var stomp_target := Vector3.ZERO
		var stomp_weight := 0.0
		if stomp_age >= 0.0 and stomp_age < Spider.STOMP_WINDUP + Spider.STOMP_RECOVERY:
			var relative: float = run.boss_relative_z(boss.z) - Spider.STOMP_BEHIND
			if is_finite(boss.stomp_impact_z):
				relative = boss.stomp_impact_z - run.road_z
			var raised := smoothstep(0.0, 0.34, stomp_age)
			var drop := smoothstep(0.39, Spider.STOMP_WINDUP, stomp_age)
			var height := -0.03 + 3.2 * raised * (1.0 - drop)
			stomp_target = road_pose(run.road_z, boss.stomp_lane, relative, height, camera).origin
			stomp_weight = raised * (1.0 - smoothstep(Spider.STOMP_WINDUP,
				Spider.STOMP_WINDUP + Spider.STOMP_RECOVERY, stomp_age))
		_model.animate_model(boss.walk_distance, gait, boss.collapse_progress, glow, heat, recoil,
			now - boss.last_hit_at, reduced_motion, _foot_ground.bind(run, camera),
			signf(boss.stomp_lane), stomp_target, stomp_weight, lamp_level)
		var aim_point := pose * Vector3(0, 1.2, 28.0)
		if charging or recoil > 0.0:
			aim_point = charge_pose.origin
		elif boss.sweeping or boss.sweep_warning > 0.0:
			aim_point = beam_target
		_model.aim_cannon(aim_point, boss.collapse_progress)
	_render_eyes(run, boss, camera, charge_pose, charging, glow, reduced_motion)
	_render_weapons(run, boss, camera, beam_target, charge_pose, charging, heat, recoil, reduced_motion)
	_render_scorches(run, boss.scorches, camera)
	_smoke_count = 0
	_render_entry_smoke(pose, entered, boss.entrance_seconds, reduced_motion)
	_render_explosions(run, boss.explosions, camera, reduced_motion)
	_render_stomp_dust(run, boss, camera, reduced_motion)
	_smoke.visible_instance_count = _smoke_count


func _foot_ground(point: Vector3, run, camera: Camera3D) -> float:
	var absolute_z: float = run.road_z - point.z
	var offset := point.x - Road.road_x(absolute_z)
	var surface := -0.03
	if absf(offset) > run.drivable_half_width:
		surface = Biomes.height_at(offset, absolute_z, run)
	return surface + Biomes.ground_bend(point, camera)


func _render_eyes(run, boss, camera: Camera3D, charge_pose: Transform3D,
		charging: bool, glow: float, reduced_motion: bool) -> void:
	var on: bool = _model.visible and (boss.active or glow > 0.0)
	for i in _eyes.size():
		_halos[i].visible = on
		_eyes[i].visible = on
		_shafts[i].visible = on
		_pools[i].visible = on and not charging
		if not on:
			continue
		var index := float(i) - 1.5
		var scan := 0.68 * sin(run.time * 1.33 + i * 0.34) if not reduced_motion else 0.0
		var relative: float = run.boss_relative_z(boss.z) - (19.0 + absf(index) * 3.2)
		var ground := road_pose(run.road_z, boss.lane + index * 0.47 + scan, relative, 0.052, camera)
		if charging:
			ground = charge_pose.translated_local(Vector3(index * 1.65, 0.008, 0.73 * sin(i * 2.4)))
		var outlet := _model.eye(i)
		_halos[i].position = outlet + _model.basis.z * 0.05
		_halos[i].scale = Vector3.ONE * (2.5 if i == 0 or i == 3 else 4.1) * (1.0 + glow * 0.65)
		_eyes[i].global_position = outlet
		_eyes[i].look_at(ground.origin)
		_eyes[i].light_energy = lerpf(3.0, 7.8, glow)
		_eyes[i].spot_range = outlet.distance_to(ground.origin) + 6.0
		_connect(_shafts[i], ground.origin, outlet, 0.95 if charging else 1.25)
		_pools[i].transform = _stretched(ground, 2.7 + glow, 4.9 + glow)
	_shaft_paint.set_shader_parameter("strength", (0.115 if charging else 0.063) + 0.09 * glow)


func _render_weapons(run, boss, camera: Camera3D, beam_target: Vector3, charge_pose: Transform3D,
		charging: bool, heat: float, recoil: float, reduced_motion: bool) -> void:
	var firing: bool = _model.visible and boss.sweeping
	var aiming: bool = _model.visible and boss.active and boss.sweep_warning > 0.0
	var discharging := _model.visible and recoil > 0.52
	var pulse := 0.5 if reduced_motion else 0.5 + 0.5 * sin(run.time * 22.0)
	_beam.visible = firing or discharging
	_beam_halo.visible = _beam.visible
	_beam_paint.set_shader_parameter("phase", 0.0 if reduced_motion else fmod(run.time * 33.0, TAU))
	_beam_paint.set_shader_parameter("surge", recoil)
	var energy := maxf(heat, recoil)
	if firing:
		energy = 0.72 + 0.12 * pulse
	elif aiming:
		energy = 0.28
	_barrel_light.visible = energy > 0.01 and _model.visible
	_flare.visible = _barrel_light.visible
	if _barrel_light.visible:
		_flare.position = _model.muzzle()
		_flare.scale = Vector3.ONE * (2.2 + 5.7 * energy)
		_flare.material_override.set_shader_parameter("aperture", energy)
		_barrel_light.position = _model.muzzle() - _model.basis.z * 0.88
		_barrel_light.light_energy = energy * (2.6 if reduced_motion else 5.6)
	_impact_light.visible = firing
	_impact.visible = firing
	_sweep_guide.visible = aiming
	_sweep_target.visible = aiming
	if aiming:
		_connect(_sweep_guide, _model.muzzle(), beam_target, 0.055)
		var target := road_pose(run.road_z, boss.beam_lane, run.boss_relative_z(boss.beam_z), 0.08, camera)
		_pattern(_sweep_target, 5.0, 1.0 - boss.sweep_warning / Spider.SWEEP_WARNING_SECONDS, 0.0, 1.0)
		_sweep_target.transform = _stretched(target, 2.0 * Spider.BEAM_RADIUS, 2.0 * Spider.BEAM_HALF_DEPTH)
	if firing:
		var muzzle := _model.muzzle()
		_connect(_beam, muzzle, beam_target, 0.10 + pulse * 0.055)
		_connect(_beam_halo, muzzle, beam_target, Spider.BEAM_RADIUS * (0.90 + 0.20 * pulse))
		var ground := road_pose(run.road_z, boss.beam_lane, run.boss_relative_z(boss.beam_z), 0.20, camera).origin
		_impact.position = (beam_target + ground) * 0.5
		_impact_light.position = beam_target
		_impact_light.light_energy = 3.1 + 1.2 * pulse
		if not reduced_motion:
			_burst.cutting(Transform3D(Basis.IDENTITY, ground), run.time)
		_impact.scale = Vector3(0.48, 1.80, 0.48) * (0.91 + 0.18 * pulse)
	elif discharging:
		var muzzle := _model.muzzle()
		var width := smoothstep(0.52, 0.99, recoil)
		_connect(_beam, muzzle, charge_pose.origin, 0.12 + 0.39 * width)
		_connect(_beam_halo, muzzle, charge_pose.origin, 0.34 + 0.69 * width)
	_warning.visible = charging
	_charge_orb.visible = charging
	if charging:
		_warning.transform = _stretched(charge_pose, 2.0 * Road.LANE_WIDTH, Spider.CHARGE_DEPTH)
		_pattern(_warning, 5.0, heat, 0.0, 1.0)
		_charge_orb.position = _model.muzzle()
		_charge_orb.scale = Vector3.ONE * (0.32 + 1.30 * heat * (0.90 + pulse * 0.12))
		_glow_paint.albedo_color = Color(1.0, 0.12, 0.04, 0.50).lerp(Color(1.0, 0.86, 0.56, 0.90), heat)


func _render_entry_smoke(pose: Transform3D, elapsed: float, duration: float, reduced_motion: bool) -> void:
	var opacity := 1.0 - smoothstep(Spider.ENTRANCE_MOVE_AT - 0.30, duration - 0.15, elapsed)
	if opacity < 0.01:
		return
	for i in (17 if reduced_motion else 28):
		var seed := _seed(i)
		var age := fposmod(seed + elapsed * 0.18, 1.0)
		var lateral := 2.0 * _seed(i * 8 + 3) - 1.0
		var p := Vector3(lateral * (4.6 + age * 4.3) * Model.WIDTH_SCALE, 1.3 + age * (5.0 + 5.9 * seed),
			2.5 + (2.0 * _seed(i * 5 + 3) - 1.0) * 6.0 + 1.4 * age)
		_add_smoke(pose * p, age, seed, 0.92, opacity)


func _render_scorches(run, marks: Array[Dictionary], camera: Camera3D) -> void:
	var count := 0
	# Les dernières traces comprennent le cratère laissé par l’explosion finale.
	for index in range(marks.size() - 1, -1, -1):
		var mark := marks[index]
		var relative: float = mark.absolute_z - run.road_z
		if relative < -31.0 or relative > 96.0:
			continue
		var pose := road_pose(run.road_z, mark.lane, relative, 0.058, camera)
		var size := Vector2(1.44, 1.44)
		if mark.kind == "charge":
			size = Vector2(Road.LANE_WIDTH * 1.87, Spider.CHARGE_DEPTH)
		elif mark.kind == "outro":
			size = Vector2(16.2, 13.2)
		elif mark.has("previous_absolute_z"):
			var from := road_pose(run.road_z, mark.previous_lane, mark.previous_absolute_z - run.road_z,
				0.058, camera).origin
			var span := pose.origin - from
			if span.length_squared() > 0.0001:
				size.y += span.length()
				pose = Transform3D(Basis.looking_at(span, pose.basis.y), (pose.origin + from) * 0.5)
		var seed := _seed(mark.id)
		var heat := 1.0 - smoothstep(0.2, 1.45, run.time - mark.time)
		_scorches.set_instance_transform(count, _stretched(pose, size.x, size.y))
		_scorches.set_instance_custom_data(count, Color(1.0, heat, seed, 1.0))
		count += 1
		if count >= SCORCH_CAPACITY:
			break
	_scorches.visible_instance_count = count


func _render_explosions(run, blasts: Array[Dictionary], camera: Camera3D, reduced_motion: bool) -> void:
	for blast in blasts:
		var age: float = run.time - blast.time
		if age < 0.0 or age >= 3.05:
			continue
		var relative: float = blast.absolute_z - run.road_z
		var pose := road_pose(run.road_z, blast.lane, relative, 0.06, camera)
		var final_blast: bool = blast.kind == "outro"
		var power := 1.75 if final_blast else 1.0
		var seed_base: int = 5 * blast.id
		_burst.explode(pose, age, final_blast, reduced_motion, _model)
		for i in (10 if reduced_motion else 20):
			var seed := _seed(i * (i + 7) + seed_base)
			var delay := 0.024 * float(i)
			var life := (age - delay) / 2.53
			if life < 0.0 or life >= 1.0:
				continue
			var angle := i * 2.4 + _seed(i * i + seed_base)
			var drift := Vector3(cos(angle) * 1.23, 0, sin(angle))
			var center := pose * (drift * (1.1 + 5.3 * life) * power
				+ Vector3.UP * (0.9 + life * (3.4 + 8.6 * seed)) * power)
			_add_smoke(center, life, seed, 0.20 * power, 0.76 * smoothstep(0.035, 0.24, life))


func _add_smoke(center: Vector3, age: float, seed: float, volume: float, opacity: float) -> void:
	if _smoke_count >= PUFF_CAPACITY:
		return
	_smoke.set_instance_transform(_smoke_count, Transform3D(Basis.IDENTITY, center))
	_smoke.set_instance_custom_data(_smoke_count, Color(age, seed, volume, opacity))
	_smoke_count += 1


func _render_stomp_dust(run, boss, camera: Camera3D, reduced_motion: bool) -> void:
	var age: float = run.time - boss.stomp_started_at - Spider.STOMP_WINDUP
	if not is_finite(boss.stomp_impact_z) or age < 0.0 or age >= 0.59:
		return
	var pose := road_pose(run.road_z, boss.stomp_lane, boss.stomp_impact_z - run.road_z, 0.09, camera)
	_burst.stomp(pose, age, reduced_motion)


func _mesh(label: String, geometry: Mesh, paint: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = geometry
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.hide()
	add_child(part)
	return part


static func _ground(mode: float, instanced := false) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = GROUND_SHADER
	paint.set_shader_parameter("instanced", instanced)
	paint.set_shader_parameter("decal", Vector4(mode, 0.0, 0.0, 1.0))
	return paint


static func _pattern(node: MeshInstance3D, mode: float, heat: float, seed: float, strength: float) -> void:
	node.material_override.set_shader_parameter("decal", Vector4(mode, heat, seed, strength))


static func _paint(color: Color, additive := false) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if additive:
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	return paint


static func _stretched(pose: Transform3D, width: float, length: float) -> Transform3D:
	return Transform3D(pose.basis.scaled_local(Vector3(width, 1.0, length)), pose.origin)


static func _connect(mesh: MeshInstance3D, start: Vector3, end: Vector3, width: float) -> void:
	var span := end - start
	var direction := span.normalized()
	var axis := Vector3.RIGHT if absf(direction.x) < 0.96 else Vector3.BACK
	var z := axis.cross(direction).normalized()
	var x := direction.cross(z)
	mesh.global_transform = Transform3D(Basis(x * width, span, z * width), (start + end) * 0.5)


func _update_discharge(blasts: Array[Dictionary], now: float) -> void:
	var frame := Engine.get_process_frames()
	for i in range(blasts.size() - 1, -1, -1):
		var blast := blasts[i]
		if blast.kind != "charge":
			continue
		if blast.id > _discharge.get("id", 0) and now - blast.time < DISCHARGE_CATCH_UP:
			_discharge = blast
			_discharge_age = 0.0
			_discharge_frame = frame
		break
	if not _discharge.is_empty() and now - _discharge.time > DISCHARGE_CATCH_UP + DISCHARGE_RECOIL_SECONDS:
		_discharge_age = DISCHARGE_RECOIL_SECONDS
	# Le rattrapage LAN peut rejouer plusieurs pas avant l’affichage d’une image.
	if _discharge_age < DISCHARGE_RECOIL_SECONDS and _discharge_frame != frame:
		_discharge_age += minf(get_process_delta_time(), DISCHARGE_MAX_FRAME_STEP)
		_discharge_frame = frame


static func _seed(id: int) -> float:
	return fposmod(0.6180339887499 * (id + 1), 1.0)
