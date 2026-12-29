extends Node3D
## Le plant, la trompe et la pluie utilisent tous le repère du GLB.
## Les gouttes conservent la position des narines à l’instant du lâcher.

const Body := preload("res://assets/giants/elephant.glb")
const Shape := preload("res://view/biomes/faceted_mesh.gd")
const PLANT := Vector3(25.15, 0.05, 2.42)
const FALL := 1.18
const SPLASH := 0.49
const STREAMS := 8
const STEPS := 32
const TRUNK := ["Head", "TrunkBase", "TrunkMid", "TrunkTip", "WaterOrigin"]
static var _skin: ShaderMaterial
static var _sapling: Mesh
static var _spectrum: Mesh
static var _bead: SphereMesh
var _rig: Skeleton3D
var _chain: Array[int] = []
var _chest: int
var _left: int
var _right: int
var _tail: int
var _drops := MultiMesh.new()
var _rainbow := MeshInstance3D.new()


func _init() -> void:
	var model := Body.instantiate()
	add_child(model)
	_rig = model.get_node("Rig/Skeleton3D")
	_chest = _rig.find_bone("Chest")
	_left = _rig.find_bone("EarLeft")
	_right = _rig.find_bone("EarRight")
	_tail = _rig.find_bone("Tail")
	for bone: String in TRUNK:
		_chain.append(_rig.find_bone(bone))
	var body := _rig.get_node("Body") as MeshInstance3D
	if not _skin:
		var coat := body.get_active_material(0) as StandardMaterial3D
		_skin = ShaderMaterial.new()
		_skin.shader = preload("res://view/giants/cat.gdshader")
		_skin.set_shader_parameter(&"albedo_texture", coat.albedo_texture)
		_skin.set_shader_parameter(&"edge_color", Color("#ff8b4e", 0.40))
		_sapling = _make_sapling()
		_spectrum = _make_spectrum()
		_bead = SphereMesh.new()
		_bead.radial_segments = 5
		_bead.rings = 2
		var water := ShaderMaterial.new()
		water.shader = preload("res://view/giants/turtle_water.gdshader")
		_bead.material = water
	body.material_override = _skin
	body.extra_cull_margin = 48.0
	var tree := MeshInstance3D.new()
	tree.name = "JeuneBaobab"
	tree.mesh = _sapling
	tree.position = PLANT
	tree.extra_cull_margin = 48.0
	add_child(tree)
	_drops.transform_format = MultiMesh.TRANSFORM_3D
	_drops.mesh = _bead
	_drops.use_colors = true
	_drops.instance_count = STEPS * STREAMS
	var shower := MultiMeshInstance3D.new()
	shower.name = "Averse"
	shower.multimesh = _drops
	shower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shower.extra_cull_margin = 48.0
	add_child(shower)
	_rainbow.mesh = _spectrum
	_rainbow.name = "ArcEnCiel"
	_rainbow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rainbow.extra_cull_margin = 48.0
	add_child(_rainbow)
	sample(0.0, false)


func sample(seconds: float, reduced_motion: bool) -> void:
	var t := 0.0 if reduced_motion else seconds
	var breath := sin(t * 1.34)
	_rig.set_bone_pose_scale(_chest, Vector3(1.0, 1.0 + 0.023 * breath, 1.0 + 0.019 * breath))
	var flap := sin(t * 2.93) * (0.084 + 0.048 * cos(t * 1.85))
	_rig.set_bone_pose_rotation(_left, Quaternion(Vector3.UP, flap))
	_rig.set_bone_pose_rotation(_right, Quaternion(Vector3.UP, -flap * 0.82))
	_rig.set_bone_pose_rotation(_tail, Quaternion(Vector3.RIGHT, 0.25 * sin(t * 1.97)))
	var origin := _spout_at(t, true)
	_rainbow.position = origin.origin + Vector3(0.25, -2.35, -0.5)
	_shower(t)


# Composer les mêmes poses locales que le squelette pour retrouver une
# émission passée sans modifier la pose courante ni conserver de particules.
func _spout_at(t: float, apply := false) -> Transform3D:
	var angles := Vector4(0.019 * sin(t * 1.34), 0.049 * sin(t * 1.63),
		-0.058 * sin(t * 1.63 - 0.31), 0.084 * sin(t * 1.63 - 0.81))
	var pose := Transform3D.IDENTITY
	for i in 4:
		var bone := _chain[i]
		var local := _rig.get_bone_rest(bone)
		var turn := Quaternion(Vector3.BACK, angles[i])
		if i == 1:
			turn *= Quaternion(Vector3.UP, 0.031 * sin(t * 1.42))
		if apply:
			_rig.set_bone_pose_rotation(bone, turn)
		local.basis = Basis(turn)
		pose = pose * local
	return pose * _rig.get_bone_rest(_chain[4])


static func _flight(source: Vector3, impact: Vector3, age: float) -> Vector3:
	var p := source.lerp(impact, age / FALL)
	p.y += 4.905 * age * (FALL - age)
	return p


func _shower(t: float) -> void:
	var period := FALL + SPLASH
	for i in STEPS:
		var age := fposmod(t + period * i / STEPS, period)
		var source := _spout_at(t - age)
		for j in STREAMS:
			var number := i * STREAMS + j
			var angle := 2.39996 * number
			var direction := Vector3(cos(angle), 0.0, sin(angle))
			var origin := source * (direction * 0.22 + Vector3.BACK * (0.38 if j % 2 else -0.38))
			var impact := PLANT + direction * (0.84 + 1.26 * fposmod(j * 0.618 + i * 0.26, 1.0))
			var point: Vector3
			var diameter := 0.086 + 0.079 * fposmod(number * 0.382, 1.0)
			var stretch := 1.0
			if age < FALL:
				point = _flight(origin, impact, age)
				stretch = 1.83 + 0.76 * sin(angle) + 2.7 * (1.0 - smoothstep(0.0, 0.62, age))
			else:
				var bounce := (age - FALL) / SPLASH
				point = impact + direction * bounce * 1.12
				point.y += 4.905 * SPLASH * SPLASH * bounce * (1.0 - bounce)
				diameter *= 1.0 - bounce
			var size := Vector3(1.0, stretch, 1.0) * diameter
			_drops.set_instance_transform(number, Transform3D(Basis.from_scale(size), point))
			_drops.set_instance_color(number, Color(0.69, 0.90, 1.0, 0.84))


static func _make_sapling() -> ArrayMesh:
	var m := Shape.new()
	var bark := Color("#af5233")
	var ground := Shape.ring(Vector3.ZERO, Vector2(3.5, 2.8), 13)
	for i in ground.size():
		ground[i] *= 1.0 + 0.13 * sin(1.75 * i)
	m.cap(ground, Vector3.UP * 0.05, Color("#703939"), true)
	for i in 11:
		m.stone(ground[i], Vector3(0.62, 0.27, 0.41), Color("#b75836"), 1.75 * i)
	var foot := Shape.ring(Vector3.DOWN * 0.14, Vector2(0.74, 0.79), 8)
	var belly := Shape.ring(Vector3.UP * 1.16, Vector2(0.85, 0.78), 8, 0.22)
	var fork := Vector3.UP * 3.08
	var neck := Shape.ring(fork, Vector2.ONE * 0.28, 8)
	m.bands(foot, belly, bark)
	m.bands(belly, neck, bark.lightened(0.08))
	m.cap(neck, fork + Vector3.UP * 0.09, bark, true)
	for side: int in [-1, 1]:
		var hand := fork + Vector3(1.18 * side, 1.28 + side * 0.25, -0.27 * side)
		m.tube(fork, hand, 0.23, 0.098, bark)
		for j in 3:
			var angle := 2.1 * j + side * 0.55
			var tip := hand + Vector3(cos(angle), 0.62 + 0.5 * sin(j * 2.2), sin(angle) * 0.74) * 1.48
			m.leaf(hand, tip, 0.50, Color("#b8c625").darkened(j * 0.08), Vector2(0.0, 0.11))
	return m.mesh()


static func _make_spectrum() -> Mesh:
	var mist := ShaderMaterial.new()
	mist.shader = preload("res://view/giants/elephant_mist.gdshader")
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLES)
	strip.set_material(mist)
	for i in 24:
		for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
			var t := (i + corner.y) / 24.0
			var angle := 0.25 + 1.15 * t
			var ray := Vector3(sin(angle), cos(angle), 0.0)
			strip.set_uv(Vector2(corner.x, t))
			strip.add_vertex(Vector3(-2.0, -7.0, 0.0) + ray * (8.11 - 1.25 * corner.x))
	return strip.commit()
