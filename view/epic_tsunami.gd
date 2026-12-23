extends MeshInstance3D
## Deux rouleaux continus fendent la chaussée de part et d’autre de la baleine.

const Road := preload("res://arcade/road.gd")
const EpicSpell := preload("res://arcade/epic_spell.gd")
const BossActor := preload("res://view/boss_actor.gd")
const Fx := preload("res://view/projectile_fx.gd")
const AQUA := Color("#4cffff")
const FOAM := Color("#e0ffff")
static var _sheet: PlaneMesh
static var _drops: MultiMesh
var _water := ShaderMaterial.new()
var _spray := MultiMeshInstance3D.new()
var _foam := ShaderMaterial.new()


func _init() -> void:
	name = "Tsunami"
	if not _sheet:
		_sheet = PlaneMesh.new()
		_sheet.subdivide_width = 95
		_sheet.subdivide_depth = 95
	mesh = _sheet
	_water.shader = preload("res://view/epic_tsunami.gdshader")
	_water.set_shader_parameter("bubbles", preload("res://view/cloud_noise.tres"))
	material_override = _water
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-20, -40, -13), Vector3(40, 55, 42))
	# Une même grappe d'embruns pour chaque joueur, entraînée par sa propre horloge.
	if not _drops:
		var bead := SphereMesh.new()
		bead.radial_segments = 5
		bead.rings = 2
		_drops = MultiMesh.new()
		_drops.transform_format = MultiMesh.TRANSFORM_3D
		_drops.mesh = bead
		_drops.use_custom_data = true
		_drops.instance_count = 864
		_drops.custom_aabb = custom_aabb
		var rng := RandomNumberGenerator.new()
		rng.seed = 245
		for i in _drops.instance_count:
			_drops.set_instance_transform(i, Transform3D.IDENTITY)
			_drops.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	_foam.shader = preload("res://view/epic_tsunami_spray.gdshader")
	_spray.multimesh = _drops
	_spray.material_override = _foam
	_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_spray)


func slide(whale, state: Dictionary, road_z: float, camera: Camera3D, reduced: bool, power: float, fx: Fx) -> void:
	# Une fusée peut épuiser les 150 m avant les trois secondes du sort.
	var remaining: float = state.origin + EpicSpell.WHALE_METRES - Road.metres_at_z(state.z)
	whale.visible = remaining > 0.03
	if not whale.visible:
		return
	power = maxf(0.001, minf(power, smoothstep(0.0, 14.0, remaining)))
	var t: float = 0.0 if reduced else state.age
	# La queue reste dégagée du pare-brise au départ et sous fusée.
	var gap: float = state.z - road_z
	var front: float = state.z + 6.0 * (1.0 - smoothstep(9.0, 25.0, gap))
	var base := BossActor.road_pose(road_z, 0.0, front - road_z, 0.0, camera)
	# La tête du modèle est en +X. L'appui sous le thorax est six unités
	# sous le pivot. Seul l'arrière du corps ondule, sans cabrer la baleine.
	var size := 0.257 * power
	var turn := Basis(Vector3.UP, PI * 0.5 - 0.30 + 0.11 * sin(3.0 * t))
	whale.transform = base * Transform3D(turn.scaled(Vector3.ONE * size), Vector3.UP * 5.94 * size)
	whale.turn("Spine", Vector3.BACK, -0.09 + 0.03 * sin(5.2 * t))
	whale.turn("Peduncle", Vector3.BACK, -0.11 + 0.06 * sin(5.2 * t - 0.8))
	whale.turn("Flukes", Vector3.BACK, -0.19 + 0.12 * sin(5.2 * t - 1.5))
	for side: float in [-1, 1]:
		whale.turn("NearFin" if side > 0 else "FarFin", Vector3.RIGHT, side * (-0.34 + 0.046 * sin(5.2 * t)))
		whale.turn("NearTip" if side > 0 else "FarTip", Vector3.RIGHT, -side * 0.14)
	# Courber chaque sommet d’eau sur l’horizon, indépendamment du corps rigide.
	global_transform = Transform3D(Basis(Vector3.UP, -atan(Road.road_slope(front))),
		Vector3(Road.road_x(front), 0.0, road_z - front))
	_water.set_shader_parameter("age", t)
	_water.set_shader_parameter("power", power)
	_water.set_shader_parameter("amplitude", 0.58 if reduced else 1.0)
	_spray.visible = not reduced
	_foam.set_shader_parameter("age", t)
	_foam.set_shader_parameter("power", power)
	for side: float in [-1, 1]:
		fx._stamp(Fx.Form.HALO, base * (Vector3(side * 5.2, 1.2, 0) * power), 3.6 * power, AQUA, power * 0.24)
		if reduced:
			continue
		for i in 12:
			var phase := fposmod(t * 1.24 + i * 0.618, 1.0)
			var sparkle := sin(phase * PI) * power
			var point := base * (Vector3(side * (6.2 + sin(5.4 * i) + 2.4 * phase),
				7.0 + 1.4 * sin(phase * PI + 2.2 * i), phase * 7.4) * power)
			fx._stamp(Fx.Form.HALO, point, 1.8 * sparkle, AQUA, 0.32 * sparkle)
			fx._stamp(Fx.Form.STAR, point, 0.62 * sparkle, FOAM, 0.98 * sparkle)
		for i in 48:
			var p := fposmod(t * 1.85 + i * 0.618, 1.0)
			var radius := 2.6 + 6.4 * p + 1.2 * sin(i * 3.9)
			var height := 0.25 + 4.0 * p * (1.0 - p) * (1.35 + sin(i * 3.5))
			var point := base * (Vector3(side * radius, height, 17.0 * p - 4.0 + 1.9 * sin(i)) * power)
			var tint := FOAM if i % 3 == 0 else AQUA
			fx._ribbon(point, point + base.basis * Vector3(side * 0.35, (0.5 - p) * 0.8, 1.3),
				0.082, tint, power * (1.0 - p))
			if i % 3 == 0:
				fx._stamp(Fx.Form.STAR, point, 0.31, tint, power * (1.0 - p))
