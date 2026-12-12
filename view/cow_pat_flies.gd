extends Node3D
## Mouches au-dessus de la bouse, animées par l’horloge de la course.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const COUNT := 5
static var _model: Mesh


func _init() -> void:
	name = "CowPatFlies"
	if _model == null:
		var shape := Shape.new()
		shape.oval(Vector3.ZERO, Vector3(0.068, 0.059, 0.103), Color("#241f1d"))
		shape.oval(Vector3(0, 0.015, -0.084), Vector3(0.046, 0.043, 0.045), Color("#513b32"))
		for side: float in [-1.0, 1.0]:
			shape.oval(Vector3(side * 0.092, 0.040, 0.028), Vector3(0.109, 0.022, 0.059), Color("#dce4da"))
		_model = shape.mesh()
	for i in COUNT:
		var fly := MeshInstance3D.new()
		fly.mesh = _model
		fly.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(fly)
	render_swarm(0.0, 0, false)


func render_swarm(time: float, id: int, reduced_motion: bool) -> void:
	var clock := 0.0 if reduced_motion else time
	for i in COUNT:
		var fly := get_child(i) as Node3D
		var angle := TAU * float(i) / COUNT + 0.53 * (id % 17) + clock * (2.1 + 0.37 * i)
		var radius := 0.53 + 0.18 * (i % 3) + 0.16 * sin(1.7 * angle)
		fly.position = Vector3(radius * cos(angle), 0.56 + 0.18 * (i % 3) + 0.11 * sin(2.4 * angle),
			radius * sin(angle))
		fly.rotation = Vector3(0.0, PI - angle, 0.35 * sin(6.0 * angle))
