extends MeshInstance3D

const Road := preload("res://arcade/road.gd")
const Biomes := preload("res://view/biomes/terrain.gd")
const TerrainGrid := preload("res://view/biomes/terrain_grid.gd")
const HALF_WIDTH := 0.125

var _strips := ImmediateMesh.new()


func _ready() -> void:
	name = "TireTracks"
	mesh = _strips
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mud := StandardMaterial3D.new()
	mud.albedo_color = Color("#654326c7")
	mud.roughness = 1.0
	mud.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mud.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = mud


func render_run(run, camera: Camera3D) -> void:
	_strips.clear_surfaces()
	var marks: Array[PackedVector2Array] = run.tire_tracks.marks
	var partner = run.teammate()
	if partner != null:
		marks = marks + partner.tire_tracks.marks
	if marks.is_empty():
		return
	_strips.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for mark in marks:
		var start_edge := (mark[1] - mark[0]).normalized() * HALF_WIDTH
		var end_edge := (mark[3] - mark[2]).normalized() * HALF_WIDTH
		for wheel in 2:
			var a := _ground_point(run, camera, mark[wheel] - start_edge)
			var b := _ground_point(run, camera, mark[wheel] + start_edge)
			var c := _ground_point(run, camera, mark[wheel + 2] + end_edge)
			var d := _ground_point(run, camera, mark[wheel + 2] - end_edge)
			for vertex: Vector3 in [a, b, c, a, c, d]:
				_strips.surface_set_normal(Vector3.UP)
				_strips.surface_add_vertex(vertex)
	_strips.surface_end()


static func _ground_point(run, camera: Camera3D, point: Vector2) -> Vector3:
	var z: float = point.y
	var offset := point.x - Road.road_x(z)
	var ground := TerrainGrid.road_height(offset, z, run)
	var vertex := Vector3(point.x, ground + 0.024, run.road_z - z)
	vertex.y += Biomes.ground_bend(vertex, camera)
	return vertex
