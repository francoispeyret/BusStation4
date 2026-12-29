extends Node3D
## Le bêlement de Moutmout se propage en disques dentés au-dessus du pré.

const Ram := preload("res://view/giants/ram.gd")
const Habitat := preload("res://view/ultra/habitat.gd")
const Shape := preload("res://view/biomes/faceted_mesh.gd")
const Scenery := preload("res://view/biomes/scenery_models.gd")
const Trees := preload("res://view/biomes/painted_conifers.gd")
const EYE := Vector3(17.71, 21.56, 2.84)

var _ram := Ram.new()
var _eye: MeshInstance3D
var _mouth: MeshInstance3D
var _sails: MeshInstance3D
var _waves: Array[MeshInstance3D] = []


func setup() -> void:
	add_child(_ram)
	_ram._breeze.hide()
	# Les paupières et la bouche suivent le même pivot que la tête du modèle.
	var pivot := _ram._rig.get_bone_rest(_ram._head).origin
	Habitat.fur(_ram._rig, false)
	var face := Habitat.new(_ram._neck)
	_eye = face.place(_alert_eye(), EYE - pivot)
	_eye.rotation.y = 0.43
	var lips := Shape.new()
	lips.oval(Vector3.ZERO, Vector3(0.49, 0.92, 1.35), Color("#43202a"), 12)
	lips.oval(Vector3(0.29, -0.43, 0), Vector3(0.20, 0.26, 0.80), Color("#ef7773"), 10)
	_mouth = face.place(lips.mesh(), Vector3(21.38, 18.91, 0) - pivot)
	var teeth := _wave_mesh()
	var meadow := Habitat.new(self)
	for i in 4:
		var wave := meadow.place(teeth, Vector3.ZERO)
		wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wave.material_override = _ram._breeze.material_override
		_waves.append(wave)
	_meadow(meadow)


func sample(camera: Camera3D, t: float) -> void:
	var alert := smoothstep(0.42, 0.55, t) * (1.0 - smoothstep(3.54, 3.76, t))
	var rise := smoothstep(1.30, 1.96, t) * (1.0 - smoothstep(3.02, 3.91, t))
	var call := smoothstep(1.61, 1.81, t) * (1.0 - smoothstep(2.98, 3.18, t))
	var tilt := -0.095 + 0.042 * alert + 0.54 * rise + call * 0.017 * sin(35.0 * t)
	var pivot := _ram._rig.get_bone_rest(_ram._head).origin
	_ram._neck.rotation.z = tilt
	_ram._neck.position = pivot + Vector3.UP * (0.55 * rise - 0.25)
	_ram._rig.set_bone_pose(_ram._head, _ram._neck.transform)
	_ram._rig.set_bone_pose_scale(_ram._fleece, Vector3(1, 0.978 + 0.045 * rise, 0.964 + 0.067 * rise))
	_eye.visible = alert > 0.01
	_eye.scale.y = maxf(0.01, alert)
	_mouth.visible = call > 0.01
	_mouth.scale.y = maxf(0.01, call * (0.87 + 0.13 * cos(35.0 * t)))
	_sails.rotation.z = 0.5 - 0.41 * t - 1.55 * smoothstep(2.27, 4.65, t)
	for i in _waves.size():
		var wave := _waves[i]
		var phase := (t - 1.70 - i * 0.34) / 0.91
		wave.visible = phase >= 0.0 and phase < 1.0
		if wave.visible:
			var angle := Basis(Vector3.BACK, tilt * 0.49)
			var lips := _ram._neck.transform * (_mouth.position + Vector3.RIGHT * 0.6)
			wave.position = lips + angle.x * phase * 19.0
			wave.basis = angle * Basis(Vector3.UP, -0.45) * Basis(Vector3.RIGHT, phase * 1.4)
			wave.scale = Vector3.ONE * (0.55 + 7.3 * phase)
			wave.transparency = smoothstep(0.62, 1, phase)
	if t < 1.02:
		var focus := _ram._neck.transform * _eye.position
		camera.position = focus + Vector3(7.5 - 1.25 * t, 0.52, 8.7 - t)
		camera.fov = 34.0 - 8.0 * smoothstep(0.06, 1.0, t)
		camera.look_at(focus + Vector3(0.32, 0, 0))
	else:
		camera.position = Vector3(44.0 - t * 1.9, 17.0 - 0.8 * t, 33.0 + 1.52 * t)
		camera.fov = 37.0 + 5.0 * rise
		camera.look_at(Vector3(21, 18.0 + 1.8 * rise, 0))


static func _alert_eye() -> Mesh:
	var shape := Shape.new()
	var edge := PackedVector3Array()
	# Les anneaux épousent la ligne de la paupière, jusqu’à la pupille horizontale.
	var colors := [Color("#351e29"), Color("#ffefdb"), Color("#a44529"), Color("#f69427")]
	var iris := [Vector3(0.89, 0.55, -0.12), Vector3(0.79, 0.44, 0.10),
		Vector3(0.53, 0.42, 0.17), Vector3(0.45, 0.38, 0.19), Vector3(0.39, 0.145, 0.23)]
	for i in iris.size():
		var ring := PackedVector3Array()
		for j in 20:
			var a := TAU * j / 20
			ring.append(iris[i] * Vector3(cos(a), sin(a), 1.0))
		if i > 0:
			shape.bands(edge, ring, colors[i - 1])
		edge = ring
	shape.cap(edge, Vector3(0, 0, 0.28), Color("#221728"), false)
	shape.oval(Vector3(0.22, 0.15, 0.24), Vector3.ONE * 0.10, Color.WHITE, 8)
	return shape.mesh()


static func _wave_mesh() -> Mesh:
	var shape := Shape.new()
	for i in 28:
		var a := Vector3.UP.rotated(Vector3.RIGHT, TAU * i / 28.0)
		var b := Vector3.UP.rotated(Vector3.RIGHT, TAU * (i + 1) / 28.0)
		shape.quad(a, b, b * 0.932, a * 0.932, Color("#ffe387"))
		shape.face(a, b, b * 1.14, Ram.HONEY)
		shape.quad(a * 0.86, b * 0.86, b * 0.84, a * 0.84, Color("#fff9dd"))
	return shape.mesh()


func _meadow(meadow: Habitat) -> void:
	var field := Shape.new()
	field.oval(Vector3(0, -7, 0), Vector3(150, 7.1, 150), Color("#a5c44a"), 16)
	field.oval(Vector3(15, -5, -12), Vector3(14, 7.5, 9), Color("#93c53f"), 12)
	field.oval(Vector3(32, -8, -23), Vector3(24, 12, 21), Color("#cbd852"), 12)
	for i in 8:
		var summit := Vector3(-83 + 22 * i, -11, -74 + 10 * cos(i))
		field.oval(summit, Vector3(34, 24 + 9 * sin(i * 2.1), 39), Color("#69a48c"), 10)
	meadow.place(field.mesh(), Vector3.ZERO)
	var mill := meadow.place(Scenery.make("windmill"), Vector3(32, 4, -23))
	mill.scale = Vector3.ONE * 1.68
	mill.rotation.y = 0.30
	_sails = Habitat.new(mill).place(Scenery.make("mill_sails"), Scenery.HUB)
	var flowers := Scenery.make("meadow_bloom")
	for i in 13:
		var base := Vector3(6 + i * 1.45, 2.2 - absf(i - 6) * 0.31, -12 + 1.2 * cos(i))
		meadow.place(flowers, base, 1.3 + 0.4 * cos(i * 3.2), i * 2.4)
	var oak := Trees.make("hills", 0)
	for i in 9:
		var base := Vector3(25 + i * 2.3, 3.4 - absf(i - 3) * 0.63, -21 + sin(i) * 4.0)
		meadow.place(oak, base).scale = Vector3.ONE * (3.3 + 1.4 * cos(i * 2.7))
