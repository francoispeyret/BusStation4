extends RefCounted
## Décors des plans fixes. Les maillages du parcours restent en lecture seule.
## En neige et dans les dunes, le relief reste plat sous les pattes du géant.

const Scenery := preload("res://view/biomes/scenery_plot.gd")
const Shape := preload("res://view/biomes/faceted_mesh.gd")

var _set: Node3D
var paint := StandardMaterial3D.new()


func _init(parent: Node3D, snow = null) -> void:
	_set = parent
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = 1.0
	if snow == null:
		return
	var ground := Shape.new()
	var tint := Color("#dce8ff") if snow else Color("#ffb05b")
	var ridge := Color("#8399c8") if snow else Color("#dd7443")
	var rng := RandomNumberGenerator.new()
	rng.seed = 789
	var row := PackedVector3Array()
	for z in range(-19, 9):
		var next := PackedVector3Array()
		for x in range(-20, 21):
			var p := Vector3(x * 6 + rng.randf_range(-2, 2), 0, z * 6 + rng.randf_range(-2, 2))
			var hills := 0.6 + 0.26 * cos(p.x * 0.08 + p.z * 0.12) + 0.14 * sin(p.z * 0.19)
			p.y = hills * smoothstep(32, 96, p.length()) * (29.0 if snow else 19.0)
			next.append(p)
			var i := x + 20
			if i > 0 and not row.is_empty():
				var color := tint.lerp(ridge, 0.68 * smoothstep(25.0, 110.0, p.length()))
				ground.quad(row[i - 1], row[i], p, next[i - 1], color)
		row = next
	place(ground.mesh(), Vector3.ZERO)


func place(mesh: Mesh, point: Vector3, size := 1.0, yaw := 0.0) -> MeshInstance3D:
	var prop := MeshInstance3D.new()
	prop.mesh = mesh
	prop.material_override = paint
	prop.transform = Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), point)
	_set.add_child(prop)
	return prop


func prop(key: String, x: float, z: float, size := 1.0, yaw := 0.0) -> MeshInstance3D:
	return place(Scenery.mesh_for(key), Vector3(x, -0.07, z), size, yaw)


static func fur(rig: Skeleton3D, snow: bool) -> ShaderMaterial:
	var body: MeshInstance3D = rig.get_node("Body")
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://view/ultra/fur.gdshader")
	skin.set_shader_parameter(&"coat", body.mesh.surface_get_material(0).albedo_texture)
	skin.set_shader_parameter(&"snow", snow)
	body.material_override = skin
	return skin
