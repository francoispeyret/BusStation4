extends Node3D
## Décor de la boule avant le dévoilement de l'objet de route.

const RAY_SHADER := preload("res://view/jackie_disco_ray.gdshader")
const RAY_COLORS := [Color("#ff439f"), Color("#ffb22f"), Color("#42eaff"),
	Color("#ac60ff"), Color("#6cf450"), Color("#ff6246")]
const REVEAL_SECONDS := 0.34
const RADIUS := 0.62
const FACET_ROWS := 8
const FACET_COLUMNS := 14
const RAY_COUNT := 15
const SILVER := [Color("#dbe6f8"), Color("#758bb5"), Color("#fff1c8"),
	Color("#eef2ff"), Color("#8ec9e9"), Color("#455779"), Color("#c2b9ec")]

static var _ball_mesh: ArrayMesh
static var _ray_mesh: ArrayMesh

var _ball := MeshInstance3D.new()
var _rays := MeshInstance3D.new()
var _ray_paint := ShaderMaterial.new()


func _init() -> void:
	name = "Boule à facettes"
	if _ball_mesh == null:
		_ball_mesh = _make_ball()
		_ray_mesh = _make_rays()
	_ball.mesh = _ball_mesh
	_rays.mesh = _ray_mesh
	_rays.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ray_paint.shader = RAY_SHADER
	_rays.material_override = _ray_paint
	add_child(_ball)
	add_child(_rays)


func animate(dropped_age: float, reveal_age: float, hotdog: bool, reduced_motion: bool) -> void:
	var phase := 0.0 if reduced_motion else dropped_age
	var height := 1.03
	if not reduced_motion:
		height += 0.84 * (1.0 - smoothstep(0.0, 0.23, dropped_age)) + 0.13 * sin(phase * 5.0)
	var turn := Vector3(0.10 + 0.22 * sin(phase * 0.88), 0.78 + phase * 1.48, -0.21)
	_ball.rotation = turn
	_ball.position.y = height
	_rays.position.y = height
	_rays.rotation = Vector3(turn.x, -0.38 + turn.y, turn.z)
	_ball.visible = reveal_age < 0.0
	if _ball.visible:
		_ball.scale = Vector3.ONE * (0.72 + 0.28 * smoothstep(0.0, 0.15, dropped_age))
		_rays.scale = _ball.scale
		_ray_paint.set_shader_parameter("strength", 0.87)
		_ray_paint.set_shader_parameter("reveal", 0.0)
	else:
		var progress := clampf(reveal_age / REVEAL_SECONDS, 0.0, 1.0)
		var opening := smoothstep(0.0, 0.76, progress)
		_rays.scale = Vector3.ONE * (1.0 + (0.22 if reduced_motion else 0.60) * opening)
		_ray_paint.set_shader_parameter("strength", 1.0 - smoothstep(0.0, 0.92, progress))
		_ray_paint.set_shader_parameter("reveal", 0.71 * (1.0 - progress))
		_ray_paint.set_shader_parameter("reward_color", Color("#ffbd50") if hotdog else Color("#df73ff"))


func center() -> Vector3:
	return _ball.position


static func _make_ball() -> ArrayMesh:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.metallic = 0.32
	paint.roughness = 0.21
	paint.emission_enabled = true
	paint.emission = Color("#9ab2ee")
	paint.emission_energy_multiplier = 0.23
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(paint)
	for row in FACET_ROWS:
		for column in FACET_COLUMNS:
			var points := PackedVector3Array([_point(row, column), _point(row, column + 1),
				_point(row + 1, column + 1), _point(row + 1, column)])
			if row == 0:
				points.remove_at(1)
			elif row == FACET_ROWS - 1:
				points.remove_at(3)
			var index := row * FACET_COLUMNS + column
			var tile: Color = SILVER[(row * 3 + column * 5) % SILVER.size()]
			if (row + column * 3) % 5 == 0:
				var reflection: Color = RAY_COLORS[(index + row) % RAY_COLORS.size()]
				tile = tile.lerp(reflection, 0.59)
			_add_facet(surface, points, tile)
	surface.index()
	return surface.commit()


static func _point(row: int, column: int) -> Vector3:
	var angle := TAU * float(column) / FACET_COLUMNS
	var tilt := PI * (float(row) / FACET_ROWS - 0.5)
	return RADIUS * Vector3(cos(angle) * cos(tilt), sin(tilt), sin(angle) * cos(tilt))


static func _add_facet(surface: SurfaceTool, points: PackedVector3Array, tint: Color) -> void:
	var center := Vector3.ZERO
	for point in points:
		center += point
	center /= points.size()
	var normal := center.normalized()
	surface.set_normal(normal)
	surface.set_color(Color("#25334e"))
	_face(surface, points)
	for i in points.size():
		points[i] = points[i].lerp(center, 0.13) + normal * 0.006
	surface.set_color(tint)
	_face(surface, points)


static func _face(surface: SurfaceTool, points: PackedVector3Array) -> void:
	for i in range(1, points.size() - 1):
		surface.add_vertex(points[0])
		surface.add_vertex(points[i])
		surface.add_vertex(points[i + 1])


static func _make_rays() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ray in RAY_COUNT:
		var angle := ray * 2.39996323
		var y := -0.86 + 1.79 * (ray + 0.5) / RAY_COUNT
		var xz := sqrt(1.0 - y * y)
		var direction := Vector3(cos(angle) * xz, y, sin(angle) * xz)
		var length := 3.80 + 1.30 * fposmod(0.618 * (ray + 1), 1.0)
		var start := direction * (RADIUS - 0.05)
		var finish := direction * length
		var side := direction.cross(Vector3.UP).normalized()
		surface.set_color(RAY_COLORS[ray % RAY_COLORS.size()])
		for plane in 3:
			var span := side.rotated(direction, PI * plane / 3.0)
			var a := start - span * 0.026
			var b := start + span * 0.026
			var c := finish + span * 0.21
			var d := finish - span * 0.21
			var vertices := PackedVector3Array([a, b, c, a, c, d])
			var coords := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1),
				Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)])
			for i in vertices.size():
				surface.set_uv(coords[i])
				surface.add_vertex(vertices[i])
	return surface.commit()
