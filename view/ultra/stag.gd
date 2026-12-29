extends Node3D
## Les sentinelles des bois se réveillent. Le vol est échantillonné dans le
## repère de la caméra finale pour que les trois rubans se croisent en plein cadre.

const Stag := preload("res://view/giants/stag.gd")
const Habitat := preload("res://view/ultra/habitat.gd")
const Eagle := preload("res://view/ultra/eagle.gd")
const FX := preload("res://view/projectile_fx.gd")
const FACING := Vector3(0.8, 0, 0.6)
const RIGHT := Vector3(0.6, 0, -0.8)
const ROOST := [Vector3(4.82, 30.07, 15.18), Vector3(6.54, 30.83, 13.99), Vector3(7.81, 30.27, 12.43)]
const TAKEOFF := [2.62, 2.50, 2.71]
const BRANCHES := [
	Vector3(11.38, 25.41, 2.03), Vector3(9.01, 28.09, 5.2), Vector3(6.1, 25.3, 9.0),
	Vector3(4.6, 25.6, 10.4), Vector3(-4.46, 31.01, 17.0), Vector3(2.96, 34.05, 21.0),
	Vector3(15.09, 24.76, -3.1), Vector3(18.53, 27.08, -5.0), Vector3(22.36, 28.11, -7.2),
	Vector3(24.5, 25.8, -13.1), Vector3(26.91, 30.70, -10.0), Vector3(28.56, 29.55, -13.0),
	Vector3(29.18, 28.11, -15.0), Vector3(27.65, 25.84, -19.0),
]

var _stag := Stag.new()
var _sentinels := Node3D.new()
var _flock: Array[Eagle] = []
var _fx := FX.new()
var _ribbons := ImmediateMesh.new()


func setup() -> void:
	add_child(_stag)
	add_child(_fx)
	var trails := MeshInstance3D.new()
	trails.mesh = _ribbons
	trails.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://view/ultra/eagle_trail.gdshader")
	trails.material_override = ink
	add_child(trails)
	Habitat.fur(_stag._rig, false)
	_stag._trees.hide()
	add_child(_sentinels)
	var perches := Habitat.new(_sentinels)
	var colors := [Eagle.sentinel(Color("#8f5029")), Eagle.sentinel(Color("#158bff")),
		Eagle.sentinel(Color("#ff451a"))]
	for i in BRANCHES.size():
		var bird := perches.place(colors[i % colors.size()], BRANCHES[i] + Vector3.UP * 0.50, 1.63)
		bird.rotation = Vector3(0.65, -2.22 + 0.66 * sin(i * 3.91), 0)
	for i in ROOST.size():
		var bird := Eagle.new()
		add_child(bird)
		_flock.append(bird)
	_forest(Habitat.new(self))


func sample(camera: Camera3D, t: float) -> void:
	# Le Cerf relève le museau après le dernier départ. Les sentinelles
	# restées sur place suivent les bois comme les sapins de la course.
	_stag.sample(1.0 + 3.2 * smoothstep(2.71, 3.95, t), false)
	_stag._lights.hide()
	_sentinels.transform = _stag._trees.transform
	_frame(camera, t)
	_ribbons.clear_surfaces()
	_fx.begin_frame()
	for i in _flock.size():
		var bird := _flock[i]
		var age: float = t - TAKEOFF[i]
		var rotation := Basis.looking_at(FACING) * Basis(Vector3.RIGHT, 0.93)
		if age > 0.0:
			var heading := _flight(i, age).direction_to(_flight(i, age + 0.01))
			var bank := (i - 1) * 0.59 * sin(age * TAU)
			var glide := Basis.looking_at(heading) * Basis(Vector3.BACK, bank)
			rotation = rotation.slerp(glide, smoothstep(0.0, 0.23, age))
			_trail(i, age, camera.position)
		bird.transform = Transform3D(rotation.scaled(Vector3.ONE * 2.02), _flight(i, age))
		bird.pose(t, age, i)
		for side: int in [-1, 1]:
			var eye := bird.transform * bird.head.transform * Vector3(side * 0.15, 0.04, -0.26)
			_fx._stamp(FX.Form.HALO, eye, 0.46, Eagle.FIRE, 0.68 * smoothstep(0.42, 0.68, t))
	# Lucioles de la clairière, pilotées ici par l’horloge du plan.
	for i in 42:
		var point := Vector3(14 + 14 * sin(i), 2 + i * 0.41 + 0.7 * cos(t + i), 8 + 15 * cos(i * 5.3))
		var glow := smoothstep(0.0, 0.9, sin(t * 2.8 + i * 1.4))
		_fx._stamp(FX.Form.STAR, point, 0.42, Color("#ffd978"), glow * 0.87)
	_fx.end_frame()


static func _flight(i: int, age: float) -> Vector3:
	var root: Vector3 = ROOST[i] + Vector3.UP * 0.80
	if age <= 0.0:
		return root
	# Le meneur passe au-dessus de l'objectif, les flancs permutent
	# à deux altitudes différentes. Les courbes restent devant la caméra.
	var lane := float(i - 1)
	var end: Vector3 = ROOST[1] + RIGHT * (9.0 - lane * 34.0) + FACING * 33.0
	end.y += 14.0 if i == 1 else (-10.0 - 4.0 * lane)
	var up := root + Vector3.UP * (5.0 - 3.0 * lane) + FACING * 7.5 + RIGHT * (6.0 + lane * 9.0)
	var dive := root + RIGHT * (16.0 + lane * 3.0) + FACING * 24.0 + Vector3.UP * (-8.0 + 5.0 * lane)
	if i == 1:
		dive += RIGHT * 5.0 + Vector3.DOWN * 8.0
	return root.bezier_interpolate(up, dive, end, age / 1.24)


func _trail(i: int, age: float, eye: Vector3) -> void:
	# Bords communs à deux segments successifs, même dans les virages serrés.
	_ribbons.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var previous := Vector3.ZERO
	for j in 34:
		var dt := j * minf(age, 0.38) / 33.0
		var point := _flight(i, age - dt)
		var tangent := _flight(i, age - dt + 0.01) - point
		var across := tangent.cross(eye - point).normalized()
		if previous.dot(across) < 0.0:
			across = -across
		previous = across
		var fade := sqrt(maxf(0.0, 1.0 - dt / 0.38)) * smoothstep(0.0, 0.10, age - dt)
		var width := (1.36 + 0.15 * sin((age - dt) * 55)) * fade
		for side in 2:
			_ribbons.surface_set_uv(Vector2(side, fade))
			_ribbons.surface_add_vertex(point + across * width * (2 * side - 1))
	_ribbons.surface_end()


static func _frame(camera: Camera3D, t: float) -> void:
	var center: Vector3 = ROOST[1] + Vector3.UP * 1.0
	if t < 1.08:
		camera.position = center + FACING * (11.7 - 2.5 * t) + RIGHT * (0.06 - 1.76 * t)
		camera.fov = 28.0
		camera.look_at(center)
	elif t < 1.85:
		camera.position = Vector3(57.0 - 4.0 * t, 14.0, 30.0 + 6.5 * t)
		camera.fov = 44.0
		camera.look_at(Vector3(10, 19, 3))
	elif t < 2.69:
		camera.position = center + FACING * 11.0 + RIGHT * (12.0 - 2.6 * t) + Vector3.UP * 1.1
		camera.fov = 32.0
		camera.look_at(center + Vector3.UP * 0.74)
	else:
		var pan := smoothstep(2.69, 3.93, t)
		var reveal := smoothstep(3.21, 4.12, t)
		camera.position = center + FACING * (35.0 + reveal * 6.0) + RIGHT * 10.0 + Vector3.DOWN * 5.0
		camera.fov = 43.0
		camera.look_at(center + RIGHT * (7.5 + 2.5 * pan) - Vector3.UP * (3.0 + pan + reveal * 8.0))
		camera.rotate_object_local(Vector3.BACK, 0.06 - 0.11 * pan)


func _forest(grove: Habitat) -> void:
	var ground := Habitat.Shape.new()
	ground.oval(Vector3(0, -8, 0), Vector3(160, 8, 160), Color("#649338"), 14)
	grove.place(ground.mesh(), Vector3.ZERO)
	for row in 3:
		var forest := MultiMesh.new()
		forest.transform_format = MultiMesh.TRANSFORM_3D
		forest.mesh = Stag.Conifers.make("forest", row)
		forest.instance_count = 36
		for i in forest.instance_count:
			var angle := -1.6 + i * 0.097
			var distance := 32.0 + row * 22 + 5.0 * sin(i * 2.4)
			var point := -FACING.rotated(Vector3.UP, angle) * distance
			var height := 12.0 + 5.7 * row + 8.0 * sin(i * 1.74 + row)
			var axes := Basis(Vector3.UP, i * 2.6).scaled(Vector3.ONE * height)
			forest.set_instance_transform(i, Transform3D(axes, point - Vector3.UP))
		var trees := MultiMeshInstance3D.new()
		trees.multimesh = forest
		trees.material_override = grove.paint
		add_child(trees)
	var ferns := Habitat.Scenery.mesh_for("fern_bank")
	for i in 23:
		var point := RIGHT * (i - 11) * 2.13 + FACING * (17.0 + 1.8 * cos(i))
		grove.place(ferns, point - Vector3.UP * 0.48, 1.63 + 0.45 * sin(i), i * 3.62)
