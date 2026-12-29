extends RefCounted
## Petites formes peintes, assemblées en un seul maillage par modèle.

const Oil := preload("res://view/biomes/oil_pigment.gd")
const PAINT := preload("res://view/biomes/course_paint.tres")
const WIND_UV := 6.0
const LIGHT := Vector3(-0.49, 0.61, 0.62)

enum Lens { LAMP, REFLECTOR, WINDOW }
static var _unit_lens := BoxMesh.new().get_mesh_arrays()
var _surface := SurfaceTool.new()
var _wind_reach := 0.0
var _basins: Array[Dictionary] = []
# Canal du feu tricolore sur les faces de ses lentilles (rouge, orange, vert).
var signal_channel := -1
var _lamps: SurfaceTool
static var _lamp_paint: ShaderMaterial

func _init() -> void:
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_material(PAINT)

func mesh() -> ArrayMesh:
	var result := _surface.commit()
	if _lamps:
		_lamps.index()
		_lamps.commit(result)
	if _wind_reach > 0.0:
		result.set_meta(&"wind_reach", _wind_reach)
	if not _basins.is_empty():
		result.set_meta(&"basins", _basins)
	return result

# Le mobilier est en cache. Sa nappe rejoint le matériau du tronçon
# seulement après placement, avec la même transformation que la pierre.
func basin(center: Vector3, rim: PackedVector3Array, tint: Color) -> void:
	_basins.append({"center": center, "rim": rim, "tint": tint})

func round_basin(y: float, radius: float, sides: int, tint: Color) -> void:
	var center := Vector3.UP * y
	basin(center, ring(center, Vector2.ONE * radius, sides), tint)

func face(a: Vector3, b: Vector3, c: Vector3, pigment: Color, wind := Vector3.ZERO) -> void:
	_wind_reach = maxf(_wind_reach, maxf(wind.x, maxf(wind.y, wind.z)))
	var normal := (c - a).cross(b - a).normalized()
	var color := pigment.lightened(maxf(0.0, normal.dot(LIGHT)) * 0.12)
	color = color.darkened(maxf(0.0, -normal.dot(LIGHT)) * 0.17)
	_surface.set_normal(normal)
	var colors := Oil.face_colors(a, b, c, color, 0.76)
	var brush := Oil.face_uvs(a, b, c)
	var points := [a, b, c]
	for i in 3:
		var uv := Vector2(wind[i], WIND_UV) if wind != Vector3.ZERO else Vector2.ZERO
		_surface.set_uv(Vector2(signal_channel, 7.0) if signal_channel >= 0 else uv)
		_surface.set_color(colors[i])
		_surface.set_uv2(brush[i])
		_surface.add_vertex(points[i])

# Toutes les verrines d'un modèle partagent une surface et conservent leur fonction en UV.
func lamp_box(center: Vector3, size: Vector3, color: Color, type := Lens.LAMP) -> void:
	var arrays := _unit_lens
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var surface := _lamp_surface()
	surface.set_color(color)
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i in arrays[Mesh.ARRAY_INDEX]:
		var uv := Vector2(0, 8) if type == Lens.REFLECTOR else Vector2.ZERO
		if type == Lens.WINDOW:
			uv = Vector2(uvs[i].x, 17.0 - uvs[i].y)
		surface.set_uv(uv)
		surface.set_normal(normals[i])
		surface.add_vertex(center + points[i] * size)

func _lamp_surface() -> SurfaceTool:
	if not _lamps:
		if not _lamp_paint:
			_lamp_paint = PAINT.duplicate()
			_lamp_paint.set_shader_parameter(&"luminous", true)
		_lamps = SurfaceTool.new()
		_lamps.begin(Mesh.PRIMITIVE_TRIANGLES)
		_lamps.set_material(_lamp_paint)
	return _lamps

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	face(a, b, c, color)
	face(a, c, d, color)

func box(center: Vector3, size: Vector3, color: Color, yaw := 0.0) -> void:
	var half := size * 0.5
	var bottom := PackedVector3Array()
	var top := PackedVector3Array()
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p := center + Vector3(corner.x * half.x, 0.0, corner.y * half.z).rotated(Vector3.UP, yaw)
		bottom.append(p - Vector3.UP * half.y)
		top.append(p + Vector3.UP * half.y)
	bands(bottom, top, color)
	quad(top[0], top[1], top[2], top[3], color)
	quad(bottom[3], bottom[2], bottom[1], bottom[0], color)

func tube(from: Vector3, to: Vector3, base: float, tip: float, color: Color, sides := 5, flex := Vector2.ZERO) -> void:
	var axis := (to - from).normalized()
	var tangent := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.84 else Vector3.UP).normalized()
	var across := tangent.cross(axis)
	var bottom := PackedVector3Array()
	var top := PackedVector3Array()
	for i in sides:
		var angle := TAU * i / sides
		var direction := tangent * cos(angle) + across * sin(angle)
		bottom.append(from + direction * base)
		top.append(to + direction * tip)
	bands(bottom, top, color, flex)
	cap(bottom, from, color, false, flex.x)
	cap(top, to, color, true, flex.y)

func oval(center: Vector3, radii: Vector3, color: Color, sides := 6, phase := 0.0) -> void:
	var width := Vector2(radii.x, radii.z)
	var lower := ring(center - Vector3.UP * (0.62 * radii.y), width * 0.74, sides, phase)
	var waist := ring(center, width, sides, phase + 0.21)
	var upper := ring(center + Vector3.UP * (0.62 * radii.y), width * 0.75, sides, phase)
	cap(lower, center - Vector3.UP * radii.y, color.darkened(0.13), false)
	bands(lower, waist, color.darkened(0.06))
	bands(waist, upper, color)
	cap(upper, center + Vector3.UP * radii.y, color.lightened(0.12), true)

func stone(center: Vector3, size: Vector3, color: Color, phase := 0.0, cap_color := Color.TRANSPARENT) -> void:
	var lower := ring(center, Vector2(size.x, size.z) * 0.42, 5, phase)
	var waist := ring(center + Vector3.UP * size.y * 0.32, Vector2(size.x, size.z) * 0.52, 5, phase + 0.15)
	var upper := ring(center + Vector3(size.x * 0.09, size.y * 0.82, -0.07 * size.z), Vector2(size.x, size.z) * 0.34, 5, phase + 0.36)
	bands(lower, waist, color.darkened(0.14))
	bands(waist, upper, color)
	cap(upper, center + Vector3.UP * size.y, cap_color if cap_color.a > 0 else color.lightened(0.11), true)
	cap(lower, center, color, false)

func leaf(root: Vector3, tip: Vector3, width: float, color: Color, flex := Vector2.ZERO) -> void:
	var side := (tip - root).cross(Vector3.UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var center := root.lerp(tip, 0.49)
	var ridge := center + Vector3.UP * width * 0.33
	var half_flex := lerpf(flex.x, flex.y, 0.49)
	for sign_: float in [-1, 1]:
		var edge := center + side * width * sign_
		var pigment := color.lightened(0.09) if sign_ < 0 else color.darkened(0.10)
		face(root, edge, ridge, pigment, Vector3(flex.x, half_flex, half_flex))
		face(ridge, edge, tip, pigment, Vector3(half_flex, half_flex, flex.y))

static func ring(center: Vector3, radii: Vector2, sides: int, phase := 0.0) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in sides:
		var angle := phase + TAU * i / sides
		points.append(center + Vector3(cos(angle) * radii.x, 0.0, sin(angle) * radii.y))
	return points

func bands(lower: PackedVector3Array, upper: PackedVector3Array, color: Color, flex := Vector2.ZERO) -> void:
	for i in lower.size():
		var j := (i + 1) % lower.size()
		face(lower[i], lower[j], upper[j], color, Vector3(flex.x, flex.x, flex.y))
		face(lower[i], upper[j], upper[i], color, Vector3(flex.x, flex.y, flex.y))

func cap(rim: PackedVector3Array, center: Vector3, color: Color, up: bool, flex := 0.0) -> void:
	for i in rim.size():
		var j := (i + 1) % rim.size()
		face(center, rim[i if up else j], rim[j if up else i], color, Vector3.ONE * flex)
