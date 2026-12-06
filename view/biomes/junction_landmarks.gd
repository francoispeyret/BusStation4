extends RefCounted

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const Dark := preload("res://view/biomes/junction_dark.gd")
const Bright := preload("res://view/biomes/junction_bright.gd")


static func build(grid, center: Vector3, side: int) -> Node3D:
	return Dark.build(grid, center) if side > 0 else Bright.build(grid, center)


static func arrow_tip(side: int, color: Color) -> Mesh:
	var body := Shape.new()
	var tip := Vector3(0.57 * side, 0, 0)
	var bottom := Vector3(0, -0.39, 0)
	var top := Vector3(0, 0.39, 0)
	if side < 0:
		body.face(tip, top, bottom, color)
	else:
		body.face(tip, bottom, top, color)
	return body.mesh()
