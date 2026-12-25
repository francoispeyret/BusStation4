extends Node3D
## Le panneau reste fixé à la borne physique. Son numéro suit le tour
## logique, qui peut changer après une victoire contre un boss.

const Terrain := preload("res://view/biomes/terrain.gd")
const TerrainGrid := preload("res://view/biomes/terrain_grid.gd")
const Oil := preload("res://view/biomes/oil_pigment.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")

var _marker := 0
var _number := 0
var _number_label: MeshInstance3D
static var _paint: ShaderMaterial
static var _cube := BoxMesh.new().get_mesh_arrays()


func _init(lap: int, grid: TerrainGrid, origin: Vector3) -> void:
	position = origin
	var theme: String = grid.run.biome_for_lap(lap)
	name = "Tour%d" % lap
	if not _paint:
		_paint = PaintedMesh.COURSE_PAINT.duplicate()
		# La position du panneau complet suit déjà la courbure dans animate().
		_paint.set_shader_parameter("curvature", 0.0)
	# Peindre tout le support en mémoire avant l’envoi au GPU. Relire le
	# maillage de chaque pièce juste après son envoi bloquait la préparation.
	var frame := SurfaceTool.new()
	frame.begin(Mesh.PRIMITIVE_TRIANGLES)
	frame.set_material(_paint)
	var absolute_z := grid.start - origin.z
	if theme == "bridge":
		_box(frame, Vector3(-0.23, -0.21, 0), Vector3(4.25, 0.42, 3.0), "#a6a5a1")
		var base := grid.height(origin.x + 1.31, absolute_z, false) - 0.30
		_box(frame, Vector3(1.31, (base - 0.39) * 0.5, 0), Vector3(0.68, maxf(0.02, -0.39 - base), 1.05), "#929b9d")
	for x: float in [-1.52, 1.52]:
		var foot := -0.06 if theme == "bridge" else grid.height(origin.x + x, absolute_z + 0.07) - 0.075
		_box(frame, Vector3(x, (3.91 + foot) * 0.5, -0.07), Vector3(0.13, 3.91 - foot, 0.15), "#8a9b99")
	_box(frame, Vector3(0, 2.62, 0), Vector3(4.8, 1.68, 0.15), "#b54c43")
	_box(frame, Vector3(0, 4, 0), Vector3(3.64, 0.91, 0.14), "#465455")
	_box(frame, Vector3(0, 2.62, 0.08), Vector3(4.57, 1.44, 0.02), "#fff5d7")
	_box(frame, Vector3(0, 4, 0.08), Vector3(3.50, 0.79, 0.02), "#f5cc64")
	var support := MeshInstance3D.new()
	support.mesh = frame.commit()
	add_child(support)
	_text(Terrain.NAMES[theme].to_upper(), 2.62, 0.013 if theme == "city" else 0.018)
	_marker = lap
	_number = grid.run.lap_for_road_marker(lap)
	_number_label = _text("TOUR %d" % _number, 4.0, 0.013)


func refresh(run) -> void:
	var number: int = run.lap_for_road_marker(_marker)
	if number != _number:
		_number_label.free()
		_number = number
		_number_label = _text("TOUR %d" % number, 4.0, 0.013)


static func _box(frame: SurfaceTool, pos: Vector3, size_: Vector3, hex: String) -> void:
	var points: PackedVector3Array = _cube[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = _cube[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = _cube[Mesh.ARRAY_INDEX]
	var color := Color(hex)
	for i in range(0, indices.size(), 3):
		var a := points[indices[i]] * size_
		var b := points[indices[i + 1]] * size_
		var c := points[indices[i + 2]] * size_
		# La touche de peinture dépend des coordonnées locales de la pièce.
		var colors := Oil.face_colors(a, b, c, color, 0.7)
		var brush := Oil.face_uvs(a, b, c)
		frame.set_normal(normals[indices[i]])
		for j in 3:
			frame.set_color(colors[j])
			frame.set_uv2(brush[j])
			frame.add_vertex(pos + points[indices[i + j]] * size_)

## Les lettres vectorielles gardent leur contour sans pipeline de texte transparent.
func _text(title: String, y: float, pixels: float) -> MeshInstance3D:
	var label := TextMesh.new()
	label.depth = 0.0
	label.curve_step = 2.0
	label.text = title
	label.font = preload("res://assets/archivo-black.woff2")
	label.font_size = 44
	var width := label.font.get_string_size(title, HORIZONTAL_ALIGNMENT_CENTER, -1, label.font_size).x
	label.pixel_size = minf(pixels, (3.3 if y > 3 else 4.31) / width)
	var arrays := label.get_mesh_arrays()
	arrays[Mesh.ARRAY_TEX_UV] = null
	arrays[Mesh.ARRAY_TANGENT] = null
	var colors := PackedColorArray()
	colors.resize(arrays[Mesh.ARRAY_VERTEX].size())
	colors.fill(Color("#293c42"))
	arrays[Mesh.ARRAY_COLOR] = colors
	var part := ArrayMesh.new()
	part.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	part.surface_set_material(0, _paint)
	var node := MeshInstance3D.new()
	node.mesh = part
	node.position = Vector3(0, y, 0.105)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node
