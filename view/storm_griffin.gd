extends Node3D
## Le griffon regarde vers +Z. Le marteau donne le point de départ des éclairs.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const IVORY := Color("#fff1c8")
const INK := Color("#22204b")
const BRONZE := Color("#bd5723")
const GOLD := Color("#ffb22e")
const BLUE := Color("#2d71ba")
const ICE := Color("#7dfffc")
const HEAD := Vector3(1.05, 2.67, 0.12)

static var _parts: Dictionary[String, Mesh] = {}
var _wings: Array[MeshInstance3D] = []
var _hammer: MeshInstance3D


func _init() -> void:
	if _parts.is_empty():
		_parts.body = _body()
		_parts.hammer = _weapon()
		_parts.wing = _wing()
	_attach("body", Vector3.ZERO)
	_hammer = _attach("hammer", Vector3(0.52, 2.22, 0.13))
	for side: int in [-1, 1]:
		var wing := _attach("wing", Vector3(side * 0.77, 0.39, 0.04))
		_wings.append(wing)


func _attach(part: String, origin: Vector3) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = _parts[part]
	piece.position = origin
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(piece)
	return piece


func sample(t: float, swing: float) -> Vector3:
	var lift := 0.10 + 0.38 * sin(t * TAU * 1.35)
	for i in 2:
		var side := 2 * i - 1
		_wings[i].basis = Basis(Vector3.BACK, lift * side) * Basis.from_scale(Vector3(side, 1, 1))
	_hammer.rotation = Vector3(1.16, 0, -0.56) * swing
	return _hammer.global_transform * HEAD


static func _paint(shape: Shape) -> Mesh:
	var mesh := shape.mesh()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.surface_set_material(0, paint)
	return mesh


static func _body() -> Mesh:
	var g := Shape.new()
	# Arrière-train de lion et longue queue en panache.
	g.oval(Vector3(0, 0, -0.65), Vector3(1.01, 0.96, 2.14), BRONZE, 9)
	g.tube(Vector3(0, 0, -2.13), Vector3(-1.6, 0, -3.2), 0.23, 0.16, GOLD)
	g.tube(Vector3(-1.6, 0, -3.2), Vector3(-2.2, 1.2, -3.8), 0.16, 0.13, GOLD)
	g.oval(Vector3(-2.2, 1.39, -3.87), Vector3(0.32, 0.56, 0.36), BRONZE)
	g.oval(Vector3(0, 0.16, 0.84), Vector3(1.13, 1.15, 1.19), INK, 9)
	for s: float in [-1, 1]:
		g.oval(Vector3(0.77 * s, -0.33, -1.55), Vector3(0.68, 0.81, 0.92), GOLD)
		g.tube(Vector3(0.91 * s, -0.58, -1.8), Vector3(1.07 * s, -1.32, -2.55), 0.4, 0.28, BRONZE)
		g.oval(Vector3(1.07 * s, -1.41, -2.44), Vector3(0.39, 0.28, 0.61), GOLD)
		g.tube(Vector3(0.6 * s, -0.38, 0.9), Vector3(0.96 * s, -1.26, 1.66), 0.42, 0.19, GOLD)
		g.oval(Vector3(0.96 * s, -1.31, 1.69), Vector3(0.41, 0.25, 0.49), GOLD)
		for j in range(-1, 2):
			var root := Vector3(0.96 * s + 0.23 * j, -1.32, 1.87)
			g.tube(root, root + Vector3(0.11 * j, -0.36, 0.39), 0.14, 0.015, INK)
		# Collerette blanche et sourcils saillants de l’aigle.
		for j in 4:
			var start := Vector3(s * (0.25 + 0.17 * j), 0.74, 1.75 - j * 0.21)
			g.tube(start, start + Vector3(s * (0.07 + 0.11 * j), -1.32 + j * 0.17, 0.12),
				0.42, 0.01, IVORY.darkened(0.06 * j))
	g.oval(Vector3(0, 0.8, 1.74), Vector3(1.03, 1.00, 0.93), IVORY, 10)
	for s: float in [-1, 1]:
		g.tube(Vector3(s * 0.62, 1.38, 1.53), Vector3(s * 1.10, 2.16, 0.94), 0.33, 0.02, GOLD)
		g.oval(Vector3(s * 0.56, 0.9, 2.43), Vector3(0.20, 0.24, 0.13), INK)
		g.oval(Vector3(s * 0.52, 0.94, 2.53), Vector3(0.085, 0.105, 0.055), ICE)
		g.tube(Vector3(s * 0.25, 1.03, 2.56), Vector3(s * 0.97, 1.37, 2.18), 0.15, 0.06, BRONZE)
	g.tube(Vector3(0, 0.78, 2.38), Vector3(0, 0.5, 3.25), 0.53, 0.29, GOLD, 6)
	g.tube(Vector3(0, 0.5, 3.25), Vector3(0, -0.02, 3.27), 0.30, 0.025, Color("#f27d1d"))
	g.oval(Vector3(0, -0.26, 1.99), Vector3(0.37, 0.37, 0.16), GOLD)
	g.oval(Vector3(0, -0.26, 2.09), Vector3(0.24, 0.24, 0.16), ICE)
	# Le nain chevauche la selle. Le bras droit fait partie du marteau.
	g.oval(Vector3(0, 1.74, -0.19), Vector3(0.91, 1.28, 0.72), BLUE)
	g.oval(Vector3(0, 3.09, -0.10), Vector3(0.83, 0.82, 0.73), Color("#e88d54"))
	g.oval(Vector3(0, 3.63, -0.19), Vector3(0.99, 0.76, 0.91), INK, 10)
	g.tube(Vector3(0, 3.46, -0.19), Vector3(0, 3.68, -0.19), 1.02, 1.02, GOLD, 10)
	g.oval(Vector3(0, 3.72, 0.74), Vector3(0.22, 0.37, 0.15), ICE)
	for s: float in [-1, 1]:
		g.oval(Vector3(0.98 * s, 0.85, -0.04), Vector3(0.38, 0.66, 0.53), INK)
		g.oval(Vector3(0.78 * s, 2.43, -0.12), Vector3(0.54, 0.42, 0.58), GOLD)
		g.tube(Vector3(s * 0.82, 3.70, -0.13), Vector3(s * 1.44, 3.88, -0.14), 0.33, 0.19, IVORY)
		g.tube(Vector3(s * 1.44, 3.88, -0.14), Vector3(s * 1.47, 4.46, -0.22), 0.19, 0.01, IVORY)
		g.oval(Vector3(s * 0.34, 3.23, 0.58), Vector3(0.15, 0.15, 0.13), INK)
		g.oval(Vector3(s * 0.34, 3.24, 0.68), Vector3(0.08, 0.075, 0.06), ICE)
		g.oval(Vector3(s * 0.36, 2.70, 0.41), Vector3(0.47, 0.56, 0.47), BRONZE)
		g.tube(Vector3(s * 0.48, 2.88, 0.78), Vector3(s * 0.27, 1.97, 0.86), 0.34, 0.018, Color("#ff6a25"))
		g.tube(Vector3(s * 0.09, 2.89, 0.86), Vector3(s * 0.87, 2.57, 0.88), 0.21, 0.07, BRONZE)
	g.oval(Vector3(0, 2.96, 0.73), Vector3(0.28, 0.24, 0.24), Color("#ffab69"))
	g.tube(Vector3(-0.74, 2.41, 0), Vector3(-0.55, 1.43, 0.83), 0.28, 0.23, GOLD)
	return _paint(g)


static func _weapon() -> Mesh:
	var g := Shape.new()
	g.tube(Vector3.ZERO, Vector3(0.96, 0.82, 0.1), 0.25, 0.3, BLUE)
	g.tube(Vector3(0.97, 0.3, 0.12), HEAD, 0.12, 0.15, GOLD)
	g.oval(Vector3(0.98, 0.95, 0.12), Vector3(0.35, 0.35, 0.35), BRONZE)
	g.box(HEAD, Vector3(1.76, 0.95, 0.91), INK)
	for s: float in [-1, 1]:
		g.box(HEAD + Vector3.RIGHT * s * 0.75, Vector3(0.2, 1.06, 1.01), GOLD)
		g.box(HEAD + Vector3.RIGHT * s * 0.91, Vector3(0.12, 0.86, 0.86), ICE)
	g.oval(HEAD + Vector3.BACK * 0.48, Vector3(0.38, 0.39, 0.16), ICE)
	return _paint(g)


static func _wing() -> Mesh:
	var g := Shape.new()
	# Les rémiges s’étagent en éventail le long du bord d’attaque.
	g.tube(Vector3.ZERO, Vector3(3.2, 1.7, -0.44), 0.69, 0.36, GOLD)
	for row in 3:
		for i in 9:
			var k := i / 8.0
			var root := Vector3(0.14 + 3.4 * k, 1.72 * k + row * 0.07, -0.44 * k + 0.28 * row)
			var span := Vector3(1.13 + 3.69 * k, 3.07 * k * k - 1.24, -4.23 + k * 1.9)
			var tip := root + span * (1.0 - 0.24 * row)
			var tint: Color = [INK.lerp(BLUE, k), BLUE.lerp(ICE, k), IVORY.lerp(GOLD, k)][row]
			var edge := Vector3(0.47, 0.28, 0.23) * (1.0 - 0.12 * row)
			var palm := root.lerp(tip, 0.45)
			var vane := palm + Vector3(0.0, 0.17, 0.20)
			g.quad(root, palm - edge, tip, vane, tint)
			g.quad(root, vane, tip, palm + edge, tint.darkened(0.20))
			if row == 0:
				g.tube(vane, tip, 0.05, 0.014, ICE)
	return _paint(g)
