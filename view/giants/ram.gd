extends Node3D
## Le bélier de la campagne regarde vers +X. Les quatre sabots reposent à Y = 0.

const Paint := preload("res://view/biomes/faceted_mesh.gd")
const FLEECE := Color("#fff0d9")
const HONEY := Color("#ffad31")
const SKIN := Color("#79605c")
const INK := Color("#201720")
const NECK := Vector3(8.0, 18.0, 0.0)
const LIPS := Vector3(21.5, 18.89, 0.0)
# Sections de la tête, de la nuque au nez : X, centre Y, rayon vertical, demi-largeur.
const PROFILE := [
	Vector4(6, 20, 3.2, 3.6), Vector4(10, 20.4, 5.1, 4.65),
	Vector4(13, 20.4, 4.8, 4.2), Vector4(15, 20.35, 4.3, 3.85),
	Vector4(17, 20.1, 3.6, 3.32), Vector4(19, 19.8, 2.95, 2.75),
	Vector4(20.8, 19.6, 2.1, 2.23), Vector4(21.7, 19.6, 1.4, 1.53),
	Vector4(22.0, 19.65, 0.8, 0.6),
]

static var _paint: ShaderMaterial
static var _gold: ShaderMaterial
static var _legs_mesh: Mesh
static var _body_mesh: Mesh
static var _head_mesh: Mesh
static var _breeze_mesh: Mesh
var _body: MeshInstance3D
var _neck := Node3D.new()
var _breeze: MeshInstance3D


func _init() -> void:
	if not _paint:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://view/giants/ram.gdshader")
		_paint.set_shader_parameter(&"oil_brush", preload("res://view/biomes/oil_strokes.png"))
		_gold = _paint.duplicate()
		_gold.set_shader_parameter(&"golden_wind", true)
		_legs_mesh = _legs()
		_body_mesh = _fleece()
		_head_mesh = _head()
		_breeze_mesh = _breath()
	add_child(_part("Sabots", _legs_mesh))
	_body = _part("Toison", _body_mesh)
	add_child(_body)
	_neck.name = "Cou"
	add_child(_neck)
	_neck.position = NECK
	var head := _part("Tête", _head_mesh)
	_neck.add_child(head)
	head.position = -NECK
	_breeze = _part("Souffle", _breeze_mesh)
	_breeze.material_override = _gold
	_breeze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_neck.add_child(_breeze)
	sample(0.0, false)


func sample(seconds: float, reduced_motion: bool) -> void:
	var phase := fposmod(seconds / 7.5, 1.0)
	var lift := -cos(TAU * phase)
	var amount := 0.25 if reduced_motion else 1.0
	_body.scale = Vector3(1.0, 1.0 + 0.018 * amount * lift, 1.0 + 0.036 * amount * lift)
	_neck.position.y = NECK.y + 0.25 * amount * lift
	_neck.rotation.z = amount * (0.095 * lift + 0.024 * sin(TAU * phase * 2.0))
	# Les brins de lumière s'échappent des lèvres quand la tête est au plus haut.
	var exhale := smoothstep(0.25, 0.52, phase) * (1.0 - smoothstep(0.67, 0.92, phase))
	_breeze.visible = not reduced_motion and exhale > 0.01
	_breeze.position = LIPS - NECK + Vector3.RIGHT * 10.0 * smoothstep(0.64, 0.92, phase)
	_breeze.scale = Vector3.ONE * maxf(0.01, exhale)


static func _part(label: String, mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.material_override = _paint
	part.extra_cull_margin = 48.0
	return part


static func _legs() -> Mesh:
	var m := Paint.new()
	for foot: Vector3 in [Vector3(-14, 0, 4.4), Vector3(6, 0, 4.4), Vector3(-11, 0, -4.4), Vector3(10, 0, -4.4)]:
		var ankle := foot + Vector3(-0.2, 1.7, 0)
		var knee := foot + Vector3(-0.8 if foot.x < 0 else 0.44, 4.5, 0)
		var hip := foot + Vector3(1.2 if foot.x < 0 else -0.5, 10.6, 0)
		var joint := Paint.ring(knee, Vector2(1.53, 1.53), 9)
		m.bands(Paint.ring(ankle, Vector2(1.7, 1.7), 9), joint, SKIN.darkened(0.13))
		m.bands(joint, Paint.ring(hip, Vector2(2.55, 2.55), 9), SKIN.darkened(0.19))
		m.oval(ankle, Vector3(1.85, 1.6, 1.87), SKIN.darkened(0.22), 9)
		for side: int in [-1, 1]:
			var toe := foot + Vector3(0.43, -0.35, side * 0.91)
			var sole := Paint.ring(toe, Vector2(2.22, 1.03), 8)
			var top := Paint.ring(toe + Vector3(-0.36, 1.93, 0), Vector2(1.5, 0.81), 8)
			m.bands(sole, top, Color("#453841"))
			m.cap(top, ankle, SKIN.darkened(0.35), true)
	return m.mesh()


static func _fleece() -> Mesh:
	var m := Paint.new()
	# Les mèches basses sont plus chaudes à l'ombre du ventre.
	m.oval(Vector3(-3.3, 13.5, 0), Vector3(16.6, 7.7, 8.5), FLEECE.darkened(0.08), 12)
	for puff: Vector4 in [Vector4(-17, 11, 0, 5.2), Vector4(-13, 16, 0, 6),
			Vector4(-7, 19, 0, 5.9), Vector4(0, 21, 0, 5.6),
			Vector4(6, 22.2, 0, 5.5), Vector4(10, 14, 0, 6.7),
			Vector4(-7, 9.7, 0, 5.3), Vector4(-15.5, 9.8, 0, 5.5), Vector4(2.5, 9.7, 0, 5.1)]:
		_tuft(m, puff)
	for side: int in [-1, 1]:
		for puff: Vector4 in [Vector4(-16.1, 10, 3.5, 5.1), Vector4(-12, 14.5, 4.1, 5.4),
				Vector4(-6, 17.8, 4.4, 5), Vector4(0.5, 19.7, 4.6, 5.4),
				Vector4(-11.5, 8.7, 5, 4.65), Vector4(-6.5, 10.3, 5.1, 5.2),
				Vector4(-3, 14, 5.5, 5.5), Vector4(1, 10.1, 4.9, 4.8),
				Vector4(6.6, 11.6, 4.5, 5.6), Vector4(10.3, 15.5, 3.4, 5.5)]:
			puff.z *= side
			_tuft(m, puff)
		_curl(m, Vector3(-12.2, 8.0, side * 7.5), 3.9, 2.2)
		_curl(m, Vector3(-7.3, 15.1, side * 8.0), 4.7, 0.6)
		_curl(m, Vector3(1.5, 10.5, side * 8.1), 4.35, 2.0)
		_curl(m, Vector3(10.8, 14, side * 6.0), 4.3, -0.8)
	return m.mesh()


static func _tuft(m: Paint, puff: Vector4) -> void:
	var pigment := Color("#f5dcc0").lerp(FLEECE, smoothstep(6.0, 20.0, puff.y))
	var center := Vector3(puff.x, puff.y, puff.z)
	var radii := Vector2(1.1, 0.93) * puff.w
	var last := PackedVector3Array()
	for i in range(-2, 3):
		var angle := i * PI / 6.0
		var row := center + Vector3.UP * sin(angle) * puff.w
		var ring := Paint.ring(row, radii * cos(angle), 9, puff.x - i * PI / 9.0)
		if last.is_empty():
			m.cap(ring, center - Vector3.UP * puff.w, pigment, false)
		else:
			m.bands(last, ring, pigment)
		last = ring
	m.cap(last, center + Vector3.UP * puff.w, pigment, true)


static func _curl(m: Paint, center: Vector3, size: float, angle: float) -> void:
	var points := PackedVector3Array()
	var widths := PackedFloat32Array()
	for i in 12:
		var t := float(i) / 11.0
		var theta := angle + t * TAU * 0.86
		var radius := size * lerpf(0.64, 0.10, t)
		points.append(center + Vector3(cos(theta) * radius, sin(theta) * radius, signf(center.z) * size * 0.60 * t))
		widths.append(size * (0.59 - 0.53 * t * t))
	_sweep(m, points, widths, Color("#ffead3"), 7)


static func _head() -> Mesh:
	var m := Paint.new()
	var last := PackedVector3Array()
	for profile: Vector4 in PROFILE:
		var ring := PackedVector3Array()
		for i in 16:
			var angle := TAU * i / 16.0
			ring.append(Vector3(profile.x, profile.y + cos(angle) * profile.z, -sin(angle) * profile.w))
		if not last.is_empty():
			m.bands(last, ring, SKIN)
		last = ring
	m.cap(last, Vector3(22.07, 19.65, 0), SKIN, true)
	m.oval(Vector3(21.59, 20.24, 0), Vector3(0.72, 0.69, 1.55), INK, 10)
	m.tube(Vector3(22.14, 20.07, 0), Vector3(22.01, 18.80, 0), 0.13, 0.09, INK)
	for side: int in [-1, 1]:
		# Lèvres, œil fermé, sourcil et narine épousent le profil du museau.
		_feature(m, side, Vector2(17.7, 22.0), Vector2(19.25, 18.84), -0.60, 0.14, INK)
		_feature(m, side, Vector2(13.9, 16.65), Vector2(21.26, 21.23), 0.48, 0.18, INK)
		_feature(m, side, Vector2(13.4, 15.38), Vector2(22.52, 22.7), 0.28, 0.20, SKIN.darkened(0.58))
		_feature(m, side, Vector2(20.48, 21.67), Vector2(20.65, 20.25), 0.08, 0.24, INK)
		_horn(m, side)
		m.oval(Vector3(10.35, 20.85, side * 5.1), Vector3(2.1, 0.98, 1.75), SKIN, 8)
		m.oval(Vector3(10.75, 20.78, side * 6.05), Vector3(1.4, 0.56, 1.15), Color("#b06b61"), 8)
	for puff: Vector4 in [Vector4(9.4, 25.0, 0, 2.6), Vector4(12, 24.7, 0, 1.8),
			Vector4(10.6, 24.6, 1.7, 1.74), Vector4(10.6, 24.6, -1.7, 1.74)]:
		_tuft(m, puff)
	return m.mesh()


static func _feature(m: Paint, side: int, x: Vector2, y: Vector2, arch: float, width: float, ink: Color) -> void:
	var points := PackedVector3Array()
	var widths := PackedFloat32Array()
	var section := 1
	for i in 9:
		var t := i / 8.0
		var px := lerpf(x.x, x.y, t)
		var py := lerpf(y.x, y.y, t) + arch * sin(PI * t)
		while px > PROFILE[section].x:
			section += 1
		var a: Vector4 = PROFILE[section - 1]
		var b: Vector4 = PROFILE[section]
		var profile := a.lerp(b, inverse_lerp(a.x, b.x, px))
		var z := profile.w * sqrt(maxf(0, 1.0 - pow((py - profile.y) / profile.z, 2)))
		points.append(Vector3(px, py, z * side))
		widths.append(width * (0.26 + 0.74 * sin(PI * t)))
	_sweep(m, points, widths, ink, 6)


static func _horn(m: Paint, side: int) -> void:
	var points := PackedVector3Array()
	var widths := PackedFloat32Array()
	points.append(Vector3(10.55, 22.45, side * 2.55))
	widths.append(2.85)
	for i in 33:
		var t := i / 32.0
		var theta := 0.30 + TAU * 1.59 * t
		var radius := lerpf(7.05, 0.48, t) - 0.17 * sin(PI * t)
		var depth := 3.35 + 4.9 * smoothstep(0.0, 0.42, t) + 1.4 * t
		points.append(Vector3(5.18 + cos(theta) * radius, 22.1 + sin(theta) * radius, side * depth))
		widths.append(2.94 * (1.0 - pow(t, 1.22)) + 0.24)
	_sweep(m, points, widths, HONEY, 9)


# Relier les anneaux perpendiculaires à la tangente, sans coutures aux coudes.
static func _sweep(m: Paint, points: PackedVector3Array, widths: PackedFloat32Array, pigment: Color, sides: int) -> void:
	var last := PackedVector3Array()
	for i in points.size():
		var tangent := points[maxi(i - 1, 0)].direction_to(points[mini(i + 1, points.size() - 1)])
		var across := Vector3.BACK.cross(tangent).normalized()
		var outward := tangent.cross(across)
		var ring := PackedVector3Array()
		for j in sides:
			var theta := TAU * j / sides
			ring.append(points[i] + widths[i] * (cos(theta) * outward + sin(theta) * across))
		if i == 0:
			m.cap(ring, points[i], pigment, false)
		else:
			m.bands(last, ring, pigment)
		last = ring
	m.cap(last, points[-1], pigment, true)


static func _breath() -> Mesh:
	var m := Paint.new()
	var points := PackedVector3Array()
	var widths := PackedFloat32Array()
	for i in 19:
		var t := float(i) / 18.0
		var point := Vector3(12.0 * t, 3.0 * sin(t * PI * 0.85) - 0.36, 0.4 * sin(t * TAU))
		points.append(point)
		widths.append(0.015 + 0.073 * sin(PI * t))
		if i > 2 and i < 17:
			var plume := 1.0 if i % 2 else -1.0
			var tip := point + Vector3(-1.04, plume * 0.48 * sin(t * PI), 0.27)
			m.leaf(point, tip, 0.145, Color("#ffdc7f"))
			if i % 3 == 0:
				m.oval(tip + Vector3(0, plume * 0.34, 0), Vector3(0.22, 0.08, 0.11), HONEY, 4)
	_sweep(m, points, widths, Color("#fffcdc"), 4)
	return m.mesh()
