extends Node3D
## Le Papillon prend appui sur le talus. Les deux paires d’ailes se
## referment sur le dos autour des axes parallèles au thorax.

const Body := preload("res://assets/giants/butterfly.glb")
const Paint := preload("res://view/biomes/faceted_mesh.gd")
const PERIOD := 5.2
const SLOPE := 0.82
const TOE := 3.6
const THORAX := Transform3D(Basis(Vector3.RIGHT, -0.91), Vector3(0, 7.35, 0))

static var _spur: Mesh
static var _scales: Array[ShaderMaterial] = []
var _rig: Skeleton3D
var _left: int
var _right: int


func _init() -> void:
	if not _spur:
		_spur = _build_spur()
	var spur := MeshInstance3D.new()
	spur.name = "Éperon"
	spur.mesh = _spur
	spur.extra_cull_margin = 48.0
	add_child(spur)
	var model := Body.instantiate() as Node3D
	model.transform = THORAX
	add_child(model)
	_rig = model.get_node("Rig/Skeleton3D")
	_left = _rig.find_bone("WingLeft")
	_right = _rig.find_bone("WingRight")
	var skin := _rig.get_node("Body") as MeshInstance3D
	skin.extra_cull_margin = 48.0
	for i in skin.mesh.get_surface_count():
		if i >= _scales.size():
			var source := skin.get_active_material(i) as StandardMaterial3D
			var scales := ShaderMaterial.new()
			scales.shader = preload("res://view/giants/butterfly.gdshader")
			scales.set_shader_parameter(&"albedo_texture", source.albedo_texture)
			scales.set_shader_parameter(&"underside", source.resource_name == "Revers")
			_scales.append(scales)
		skin.set_surface_override_material(i, _scales[i])
	sample(0.0, true)


func sample(seconds: float, reduced_motion: bool) -> void:
	var phase := 0.0 if reduced_motion else TAU * fposmod(seconds, PERIOD) / PERIOD
	var folded := smoothstep(0.06, 0.95, 0.5 - 0.5 * cos(phase))
	var angle := lerpf(0.16, 1.50, folded)
	_rig.set_bone_pose_rotation(_left, Quaternion(Vector3.UP, angle))
	_rig.set_bone_pose_rotation(_right, Quaternion(Vector3.UP, -angle))


static func _build_spur() -> Mesh:
	# La face sous les tarses garde sa pente. Les arêtes s’écartent et
	# s’abaissent de part et d’autre jusqu’aux éboulis du pied de falaise.
	var paint := Paint.new()
	var lower := PackedVector3Array()
	var colors := [Color("#ac5161"), Color("#c9625b"), Color("#ea875e"), Color("#bb5251"),
		Color("#e97750"), Color("#ffb566"), Color("#b45b64"), Color("#ed8e66")]
	var levels := [-0.8, 1.2, 3.7, 4.3, 7.1, 10.6, 11.4, 15.8, 18.9, 21.3]
	for i in levels.size():
		var y: float = levels[i]
		var z := TOE - y / SLOPE - 0.27 * maxf(0.0, y - 10.0)
		var r := 19.0 - y * 0.63 + 1.21 * sin(1.7 * i)
		var upper := PackedVector3Array([
			Vector3(3.2, y, z), Vector3(-3.2, y, z),
			Vector3(-0.49 * r, 0.97 * y, z - 1.9 + cos(i)),
			Vector3(-0.84 * r, 0.67 * y, z - 5.2 + sin(i)),
			Vector3(-r, 0.78 * y, z - 11.0 + 1.8 * cos(i)),
			Vector3(-1.16 * r, 0.94 * y, -34.0), Vector3(0.74 * r, y, -36.0),
			Vector3(r, 0.73 * y, z - 8.0), Vector3(0.65 * r, 0.91 * y, z - 3.1 + sin(i)),
		])
		if i > 0:
			paint.bands(lower, upper, colors[(i - 1) % colors.size()])
		lower = upper
	paint.cap(lower, Vector3(0, 21.9, -29.2), Color("#ffb564"), true)
	var debris := RandomNumberGenerator.new()
	debris.seed = 711
	for pile: Vector3 in [Vector3(-11, 0, 1), Vector3(-17, 0, -3), Vector3(-19, 0, -14), Vector3(13, 0, 1)]:
		for i in 12:
			var size := 3.8 / (1.0 + i * 0.8)
			var offset := Vector3(debris.randf_range(-3.1, 3.1), -0.22 * size, debris.randf_range(-3.4, 3.4))
			var block := Vector3(1.61, debris.randf_range(0.77, 1.21), 1.16) * size
			paint.stone(pile + offset, block, colors[debris.randi_range(0, 7)], i, Color("#ffaf65"))
	return paint.mesh()
