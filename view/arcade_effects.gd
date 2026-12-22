extends Node3D
## Effets échantillonnés sur run.time. Les positions d'impact restent fixes dans le repère de la route.

const Props = preload("res://view/road_props.gd")
const ShoulderSpray = preload("res://view/shoulder_spray.gd")
const BoostSparks = preload("res://view/boost_sparks.gd")
const EngineSmoke = preload("res://view/engine_smoke.gd")
const CoachShield = preload("res://view/coach_shield.gd")
const SpellPulses := preload("res://view/spell_pulses.gd")
const Run := preload("res://arcade/run.gd")
const RoadDebris := preload("res://view/road_debris.gd")
# Un impact complet est prêt par bus. Les contacts simultanés peuvent agrandir les réserves.
const IMPACT_COUNTS := {
	"cone": 1, "barrier": 1, "oil": 1, "oil_spill": 1, "waterRipple": 1,
	"hypnosis": 1, "stop_sign": 1,
	"waterDrop": 6, "oilDrop": 6, "boostHalo": 1, "repairHalo": 2, "repairSpark": 8,
}
const CONTACT_SPARK_CAPACITY := 64
const CONTACT_SPARK_HOT := Color("#fff4b8")
const CONTACT_SPARK_COOL := Color("#ff7b32")
var _props := Props.new()
var _pack := Node3D.new()
var _motor: MeshInstance3D
var _plume: MeshInstance3D
var _sparks := BoostSparks.new()
var _smoke := EngineSmoke.new()
var _shield := CoachShield.new()
var _pulses := SpellPulses.new()
var _contact_sparks: MultiMeshInstance3D
var _contact_spark_count := 0
var _debris := RoadDebris.new()
var reduced_motion := false
var _glow := MeshInstance3D.new()
var _glow_paint := ShaderMaterial.new()
var _spray := ShoulderSpray.new()
var _parts := {}
var _drawn := {}
var _origin_z := 0.0
var _frame := Transform3D.IDENTITY

func _ready() -> void:
	add_child(_pack)
	_motor = _props.make_prop("rocketMotor")
	_plume = _props.make_prop("rocketFlame")
	add_child(_sparks)
	add_child(_smoke)
	add_child(_shield)
	add_child(_pulses)
	for attachment in [_motor, _plume, _glow]:
		_pack.add_child(attachment)
		attachment.hide()
	_glow_paint.shader = preload("res://view/rocket_glow.gdshader")
	_glow_paint.render_priority = 1
	_glow.material_override = _glow_paint
	_glow.mesh = BoxMesh.new()
	_glow.scale = Vector3.ONE * 16.0
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for kind: String in IMPACT_COUNTS:
		_parts[kind] = []
		for i in IMPACT_COUNTS[kind]:
			_parts[kind].append(_new_impact(kind))
	_make_contact_sparks()
	_contact_sparks.hide()
	add_child(_debris)
	add_child(_spray)

func render_run(run, coach: Node3D, model: Dictionary, shoulder_color: Callable, showroom := false, night := 0.0, trailer: Node3D = null) -> void:
	visible = not showroom
	if showroom:
		return
	_props.set_night(night)
	_pack.global_transform = coach.global_transform
	_origin_z = run.road_z
	_shield.render_run(run, coach, model, reduced_motion)
	_pulses.render_run(run, _pack.transform, model, _props, reduced_motion)
	_smoke.render_run(run, _pack.transform, model, reduced_motion)
	if trailer:
		_pack.global_transform = trailer.global_transform
	_propulsion(run, model, night)
	_spray.render_run(run, shoulder_color)
	_drawn.clear()
	_contact_spark_count = 0
	_debris.count = 0
	for hit in run.impacts:
		if hit.type != "shield_used":
			_impact(run, hit, model.height)
	_contact_sparks.multimesh.visible_instance_count = _contact_spark_count
	_contact_sparks.visible = _contact_spark_count > 0
	_debris.multimesh.visible_instance_count = _debris.count
	_debris.visible = _debris.count > 0
	for kind: String in _parts:
		var pool: Array = _parts[kind]
		for i in range(_drawn.get(kind, 0), pool.size()):
			pool[i].hide()

func add_start_effect_previews(parent: Node3D) -> void:
	for pool: Array in _parts.values():
		var copy := (pool[0] as MeshInstance3D).duplicate() as MeshInstance3D
		parent.add_child(copy)
		copy.show()
	for source: MeshInstance3D in [_motor, _plume, _glow]:
		var copy := source.duplicate() as MeshInstance3D
		parent.add_child(copy)
		copy.show()
	parent.add_child(CoachShield.make_panel())
	# Une instance visible force le dessin sans toucher aux particules de la course.
	for source: MultiMeshInstance3D in [_sparks, _contact_sparks, _spray, _smoke, _debris, _pulses]:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = source.multimesh.use_colors
		batch.use_custom_data = source.multimesh.use_custom_data
		batch.mesh = source.multimesh.mesh
		batch.instance_count = 1
		batch.set_instance_transform(0, Transform3D.IDENTITY)
		var copy := MultiMeshInstance3D.new()
		copy.multimesh = batch
		copy.material_override = source.material_override
		copy.cast_shadow = source.cast_shadow
		parent.add_child(copy)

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
	var exhaust := _pack.transform.translated_local(Vector3(0, model.taillamp[1] * 0.52, tail + 0.04))
	_sparks.render_run(run, exhaust, model.taillamp[0] * 0.9, reduced_motion)

func _impact(run, hit: Dictionary, coach_height: float) -> void:
	var age: float = run.time - hit.start
	var p: float = age / hit.duration
	if p < 0.0 or p >= 1.0:
		return
	var moving := Run.is_pickup(hit.type)
	var z: float = run.road_z if moving else hit.z
	var x: float = run.road_x(z) + run.lane_x * run.LANE_WIDTH if moving else hit.x
	var yaw: float = run.world_heading if moving else hit.yaw
	_frame = Transform3D(Basis(Vector3.UP, -yaw), Vector3(x, 0, _origin_z - z))
	if hit.type in RoadDebris.MATERIALS:
		_debris.scatter(_frame, hit, age, reduced_motion)
		return
	match hit.type:
		"cone":
			var verge := maxf(2.2, run.road_half_width - hit.side * (hit.x - run.road_x(hit.z)) + 1.9)
			if reduced_motion:
				_part("cone", hit.side * p, 0.30 * sin(PI * p), p, 0, -hit.side * p, 0, Vector3.ONE, 1.0 - p)
				return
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
			_splash(p, false)
		"oil_spill":
			_splash(p, true)
		"stop_sign":
			var fall := smoothstep(0.0, 0.47, p)
			var skid := 1.0 - pow(1.0 - p, 3.0)
			_part("stop_sign", hit.side * skid * (0.6 if reduced_motion else 2.3), 0.52 * fall,
				minf(4.0, hit.speed * 0.20) * skid, hit.side * 0.5 * skid, 0, PI * 0.5 * fall,
				Vector3.ONE, 1.0 - smoothstep(0.58, 1.0, p))
		"hypnosis":
			# Faire tourner la spirale autour du cadran, au-dessus du socle.
			var turn: float = 0.0 if reduced_motion else hit.side * TAU * p
			var radius := 1.32 * (1.0 - p)
			var drift: float = 0.0 if reduced_motion else hit.side * 2.55 * smoothstep(0.0, 0.52, p)
			_part("hypnosis", drift + radius * sin(turn), 1.32 - radius * cos(turn), 0.0, 0, turn, 0,
				Vector3.ONE * (1.0 - p), 1.0 - smoothstep(0.55, 1.0, p))
		"trash_bin", "washing_machine", "broken_car", "broken_bus":
			_contact_burst(hit, age, 0.75, 0.85)
		"coop_bump":
			_contact_burst(hit, age, coach_height)
		"spell_sparks":
			_contact_burst(hit, age, 0.0)
		_:
			if moving:
				_pickup(p, hit.type in ["repair", "shield", "bumper", "shock_absorber"])

func _contact_burst(hit: Dictionary, age: float, coach_height: float, half_width := 0.0) -> void:
	var strength := clampf(hit.get("strength", hit.get("speed", 0.0) / 30.0), 0.0, 1.0)
	var count := roundi(lerpf(5.0, 13.0, strength))
	var spread := lerpf(3.0, 7.2, strength)
	if reduced_motion:
		count = mini(count, 5)
		spread *= 0.66
	var animation := _contact_sparks.multimesh
	# Le haut de la jointure reste visible à la caméra de poursuite.
	var origin := Vector3.UP * (float(hit.get("height", 0.0)) + coach_height * 0.90)
	for i in count:
		if _contact_spark_count == CONTACT_SPARK_CAPACITY:
			break
		var clock := age - 0.009 * (i % 3)
		var variation := fposmod((i + 1) * 0.61803398875, 1.0)
		var lifetime: float = hit.duration * (0.62 + 0.38 * variation)
		if clock < 0.0 or clock >= lifetime:
			continue
		var progress := clock / lifetime
		var angle := TAU * variation
		var lift := lerpf(5.2, 8.8, strength) * (0.73 + 0.48 * fposmod(i * 0.381966, 1.0))
		var launch := Vector3(cos(angle) * spread, lift, sin(angle) * spread * 0.86)
		var position := origin + launch * clock - Vector3.UP * 8.5 * clock * clock
		position.x += signf(launch.x) * half_width
		var motion := launch - Vector3.UP * 17.0 * clock
		var tail := motion.length() * lerpf(0.046, 0.080, strength) * (1.0 - 0.53 * progress)
		var width := lerpf(0.048, 0.076, strength) * (1.0 - 0.70 * progress)
		var basis := Basis.looking_at(motion.normalized()) * Basis.from_scale(Vector3(width, width, tail))
		var color := CONTACT_SPARK_HOT.lerp(CONTACT_SPARK_COOL, smoothstep(0.05, 0.90, progress))
		color.a = lerpf(0.68, 0.97, strength) * (1.0 - smoothstep(0.28, 1.0, progress))
		animation.set_instance_transform(_contact_spark_count, _frame * Transform3D(basis, position))
		animation.set_instance_color(_contact_spark_count, color)
		_contact_spark_count += 1


func _make_contact_sparks() -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = CONTACT_SPARK_CAPACITY
	multimesh.visible_instance_count = 0
	_contact_sparks = MultiMeshInstance3D.new()
	_contact_sparks.name = "CoopImpactSparks"
	_contact_sparks.multimesh = multimesh
	_contact_sparks.material_override = paint
	_contact_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_contact_sparks)

func _splash(p: float, oily: bool) -> void:
	var spread := 1.0 - (1.0 - p) * (1.0 - p)
	_part("oil_spill" if oily else "oil", 0, 0, 0, 0, 0, 0,
		Vector3(1 + 1.38 * spread, 1, 1 + 0.80 * spread), 1 - smoothstep(0.32, 1, p))
	if not oily:
		_part("waterRipple", 0, 0.048, 0, 0, 0, 0,
			Vector3(1.10 + 2.2 * spread, 1, 1.05 + 1.27 * spread), 0.72 * sin(PI * p))
	var droplet := "oilDrop" if oily else "waterDrop"
	for i in 6:
		var side := 1.0 if i % 2 else -1.0
		var row := floorf(i * 0.5)
		var t := minf(1, p / (0.63 + 0.09 * row))
		_part(droplet, side * (0.70 + (0.95 + 0.38 * row) * t), 0.11 + 3.7 * t * (1 - t),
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
	if kind == "oilDrop":
		paint.vertex_color_use_as_albedo = false
		paint.albedo_color = Color("#26202e")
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
