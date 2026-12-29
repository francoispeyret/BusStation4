extends Node3D
## Décors fixes dans le repère du géant, sans la courbure de la route.

const Habitat := preload("res://view/ultra/habitat.gd")
const Shape := Habitat.Shape
const Scenery := Habitat.Scenery
const FX := preload("res://view/projectile_fx.gd")
const GOLD := Color("#ffd451")
const CORAL := Color("#ff527b")
const JADE := Color("#47ffcd")
var fx := FX.new()
var _habitat := Habitat.new(self)
var paint := _habitat.paint


func mount(giant: Node3D) -> void:
	add_child(giant)
	add_child(fx)
	# Ne pas modifier les matériaux partagés avec le parcours et le hangar.
	for node: MeshInstance3D in giant.find_children("*", "MeshInstance3D", true, false):
		if node.material_override is ShaderMaterial:
			node.material_override = node.material_override.duplicate()
			node.material_override.set_shader_parameter(&"curvature", 0.0)
			continue
		for i in node.mesh.get_surface_count():
			var source := node.get_active_material(i) as ShaderMaterial
			if source == null:
				continue
			if source == Shape.PAINT:
				node.set_surface_override_material(i, paint)
			else:
				var copy := source.duplicate() as ShaderMaterial
				copy.set_shader_parameter(&"curvature", 0.0)
				node.set_surface_override_material(i, copy)


func place(mesh: Mesh, point: Vector3, size := 1.0, yaw := 0.0) -> MeshInstance3D:
	return _habitat.place(mesh, point, size, yaw)


func mesas() -> void:
	# La rive opposée se prolonge jusque derrière la caméra lors du travelling.
	for i in range(-5, 6):
		var angle := i * 0.36
		var point := Vector3(sin(angle), 0.0, -cos(angle)) * (83 + 13 * cos(i * 3.4))
		place(Scenery.mesh_for("sandstoneButte%d" % (abs(i) % 3)), point, 1.6 + 0.85 * sin(i * 15.0), angle)
		place(Scenery.mesh_for("mesa_hoodoo"), point * 0.63, 2.2 + sin(i * 7.7), angle)
