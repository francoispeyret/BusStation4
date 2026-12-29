extends Node3D
## Le cri et l'envol sont articulés autour de l'épaule, de la nuque et du bec.
## Les trois aigles des bois reprennent les rémiges des projectiles de Gwen.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const Habitat := preload("res://view/ultra/habitat.gd")
const Gwen := preload("res://view/gwen_model.gd")
const FIRE := Color("#ff1539")
const INK := Color("#201328")
const GOLD := Color("#ffb338")

var head := Node3D.new()
var _talons: MeshInstance3D
var _jaw: MeshInstance3D
var _wings: Array[MeshInstance3D] = []
var _eyes := StandardMaterial3D.new()


func _init() -> void:
	var model := Habitat.new(self)
	var body := Shape.new()
	var claws := Shape.new()
	body.oval(Vector3.ZERO, Vector3(0.35, 0.32, 0.64), INK, 10)
	body.oval(Vector3(0, -0.13, -0.21), Vector3(0.30, 0.24, 0.38), Color("#aa0b30"), 9)
	for i in range(-2, 3):
		body.leaf(Vector3(0, 0, 0.3), Vector3(i * 0.18, 0, 1.07 - absf(i) * 0.05), 0.15, FIRE if i == 0 else INK)
	for side: int in [-1, 1]:
		var foot := Vector3(side * 0.16, -0.35, 0.17)
		claws.tube(Vector3(side * 0.14, -0.16, 0.05), foot, 0.067, 0.045, GOLD)
		for j in range(-1, 2):
			claws.tube(foot, foot + Vector3(j * 0.064, -0.12, -0.026), 0.035, 0.012, GOLD)
		var wing := Shape.new()
		Gwen._eagle_wing(wing, side)
		for i in 5:
			var start := Vector3(side * (0.32 + i * 0.21), 0.02, -0.09)
			wing.leaf(start, start + Vector3(side * 0.31, -0.14, 0.55), 0.18, FIRE)
		var part := model.place(wing.mesh(), Vector3(0.14 * side, 0, -0.14))
		part.material_override = model.paint.duplicate()
		part.material_override.albedo_color = Color("#7d3760")
		_wings.append(part)
	_talons = model.place(claws.mesh(), Vector3.ZERO)
	model.place(body.mesh(), Vector3.ZERO)
	add_child(head)
	head.position = Vector3(0, 0.13, -0.43)
	var face := Habitat.new(head)
	var crest := Shape.new()
	crest.oval(Vector3.ZERO, Vector3(0.28, 0.26, 0.31), Color("#2a2037"), 10)
	crest.tube(Vector3(0, 0.00, -0.18), Vector3(0, -0.05, -0.44), 0.125, 0.064, GOLD, 6)
	crest.tube(Vector3(0, -0.05, -0.44), Vector3(0, -0.17, -0.46), 0.066, 0.01, GOLD)
	var eyes := Shape.new()
	for side: int in [-1, 1]:
		crest.tube(Vector3(side * 0.09, 0.09, -0.255), Vector3(side * 0.27, 0.22, 0.13),
			0.04, 0.016, FIRE, 5)
		eyes.oval(Vector3(side * 0.156, 0.044, -0.232), Vector3(0.049, 0.045, 0.048), FIRE, 7)
	face.place(crest.mesh(), Vector3.ZERO)
	_eyes.albedo_color = Color("#300317")
	_eyes.emission_enabled = true
	_eyes.emission = FIRE
	face.place(eyes.mesh(), Vector3.ZERO).material_override = _eyes
	var lower := Shape.new()
	lower.tube(Vector3.ZERO, Vector3(0, -0.06, -0.25), 0.10, 0.04, Color("#f76f24"))
	_jaw = face.place(lower.mesh(), Vector3(0, -0.08, -0.16))


func pose(t: float, age: float, index: int) -> void:
	var flight := smoothstep(0.0, 0.26, age)
	_talons.rotation.x = -0.75 * flight
	var cry := smoothstep(1.86, 2.17, t) * (1.0 - smoothstep(2.36, 2.58, t))
	_eyes.emission_energy_multiplier = 4.4 * smoothstep(0.42, 0.63, t)
	head.rotation.x = (-0.85 + 0.72 * cry) * (1.0 - flight)
	head.rotation.y = (0.24 * (index - 1) + 0.14 * sin(t * 3.1 + index)) * (1.0 - flight)
	_jaw.rotation.x = -1.14 * cry
	var spread := smoothstep(1.73, 2.19, t - 0.035 * index)
	var flap := lerpf(1.18, 0.67 * cos(age * 20.0), smoothstep(0.0, 0.15, age))
	for i in _wings.size():
		var side := -1 if i == 0 else 1
		var wing := _wings[i]
		wing.rotation.y = -1.53 * side * (1.0 - spread)
		wing.scale.z = 0.55 + 0.45 * spread
		wing.rotation.z = side * lerpf(0.0, flap, spread)
		wing.scale.x = 0.40 + 0.55 * spread


static func sentinel(color: Color) -> Mesh:
	var shape := Shape.new()
	Gwen._eagle_body(shape)
	for side: int in [-1, 1]:
		shape.oval(Vector3(0.24 * side, 0, 0), Vector3(0.17, 0.3, 0.64), color, 8)
		shape.leaf(Vector3(0.36 * side, 0, -0.1), Vector3(0.31 * side, 0, 0.77), 0.11, color.lightened(0.24))
		shape.tube(Vector3(0.13 * side, -0.25, 0.1), Vector3(0.15 * side, -0.35, 0.2), 0.08, 0.04, GOLD)
	return shape.mesh()
