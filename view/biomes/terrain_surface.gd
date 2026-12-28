extends RefCounted
## Triangule le relief par rangées et découpe les rives au niveau de l’eau.

const Terrain := preload("res://view/biomes/terrain.gd")
const TerrainGrid := preload("res://view/biomes/terrain_grid.gd")
const Oil := preload("res://view/biomes/oil_pigment.gd")
const Road := preload("res://arcade/road.gd")
const BAND_WIDTH := float(TerrainGrid.STEP)
const VILLAGE_FIELD := Color("#aa8d57")
const VILLAGE_COURTYARD := Color("#b2a288")
const SHORE_WAVE_WIDTHS := {"mesa": 2.8, "desert": 2.5, "beach": 5.5}

var _surface: SurfaceTool
var _near: PackedVector3Array
var _water_heights: Dictionary[float, float] = {}
var _grid: TerrainGrid


func _init(grid: TerrainGrid, surface: SurfaceTool) -> void:
	_grid = grid
	_surface = surface
	_near = _grid.row(grid.start)


func append_row(local: int) -> void:
	var start := _grid.start
	var run = _grid.run
	var z := start + local
	var end := z + TerrainGrid.STEP
	var cut := _grid.cut_at(z)
	if cut < INF:
		_terrain_span(start, z, cut, run)
		_terrain_span(start, cut, end, run)
	else:
		_terrain_span(start, z, end, run)

func _terrain_span(start: int, from: float, to: float, run) -> void:
	# Une bande ne traverse pas de limite de biome. Ses triangles réutilisent
	# les mêmes sommets, donc les mêmes niveaux d’eau à une abscisse donnée.
	_water_heights.clear()
	var far := _grid.row(to)
	var biome := Terrain.biome_at(0.5 * (from + to), run)
	var seed := floori(from)
	for i in range(TerrainGrid.bands.size() - 1):
		var a := _near[i]
		var b := _near[i + 1]
		var c := far[i + 1]
		var d := far[i]
		var fleck := TerrainGrid.sample(i, seed, 701)
		if TerrainGrid.reverse_diagonal(i, seed):
			_terrain_face(a, d, b, start, biome, fleck, run)
			_terrain_face(b, d, c, start, biome, 1.0 - fleck, run)
		else:
			_terrain_face(a, c, b, start, biome, fleck, run)
			_terrain_face(a, d, c, start, biome, 1.0 - fleck, run)
	_near = far

func _terrain_face(a: Vector3, b: Vector3, c: Vector3, start: int, biome: String, fleck: float, run) -> void:
	var center := _terrain_coordinates((a + b + c) / 3.0, start, run)
	var normal := (c - a).cross(b - a).normalized()
	var wet := biome == "bridge"
	var shore := Vector3.ZERO
	if biome in Terrain.SHORE_BIOMES:
		var da := _water_depth(a, start, biome)
		var db := _water_depth(b, start, biome)
		var dc := _water_depth(c, start, biome)
		wet = da > 0.0
		var b_wet := db > 0.0
		var c_wet := dc > 0.0
		if wet != b_wet or wet != c_wet:
			# Placer seul le sommet de l'autre rive en premier, sans inverser la face.
			if wet == b_wet:
				_split_shore(c, a, b, Vector3(dc, da, db), center, biome, normal, fleck)
			elif wet == c_wet:
				_split_shore(b, c, a, Vector3(db, dc, da), center, biome, normal, fleck)
			else:
				_split_shore(a, b, c, Vector3(da, db, dc), center, biome, normal, fleck)
			return
		if wet:
			shore = Vector3(_shore_distance(a, biome), _shore_distance(b, biome), _shore_distance(c, biome))
	var color := Terrain.surface(biome, center.x, center.y, normal, fleck, wet, _grid.shoreline)
	if biome == "village":
		var side := 1 if center.x > 0 else -1
		var plan := _grid.village
		var field := plan.field_band(side)
		var offset := absf(center.x) - Road.DRIVABLE_HALF_WIDTH
		var local := center.y - start
		if offset > field.x and offset < field.y and not plan.in_path(side, local, 1.7):
			color = VILLAGE_FIELD.lerp(color, 0.24 + 0.19 * fleck)
		elif plan.farmyard(side) and offset > 3.8 and offset < field.x and local > 35.4 and local < 68.5:
			color = VILLAGE_COURTYARD.lerp(color, 0.16 + 0.23 * fleck)
	_ground_triangle(a, b, c, normal, color, biome, center.x, shore)

func _split_shore(a: Vector3, b: Vector3, c: Vector3, depths: Vector3,
		center: Vector2, biome: String, normal: Vector3, fleck: float) -> void:
	var ab := a.lerp(b, depths.x / (depths.x - depths.y))
	var ac := a.lerp(c, depths.x / (depths.x - depths.z))
	var wet := depths.x > 0.0
	var inner := Terrain.surface(biome, center.x, center.y, normal, fleck, wet, _grid.shoreline)
	var outer := Terrain.surface(biome, center.x, center.y, normal, fleck, not wet, _grid.shoreline)
	# Les intersections découpées portent la distance zéro, sur le contour visible.
	var inner_shore := Vector3.ZERO
	var outer_shore := Vector3.ZERO
	if wet:
		inner_shore.x = _shore_distance(a, biome)
	else:
		outer_shore.y = _shore_distance(b, biome)
		outer_shore.z = _shore_distance(c, biome)
	_ground_triangle(a, ab, ac, normal, inner, biome, center.x, inner_shore)
	_ground_triangle(ab, b, c, normal, outer, biome, center.x, outer_shore)
	_ground_triangle(ab, c, ac, normal, outer, biome, center.x, Vector3(0.0, outer_shore.z, 0.0))

func _ground_triangle(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color,
		biome: String, center_offset: float, shore: Vector3) -> void:
	_surface.set_uv(Vector2.ZERO)
	if color.a < 0.4:
		_surface.set_normal(Vector3.UP)
		_surface.set_uv2(Vector2.ZERO)
		_surface.set_color(color)
		var start := _grid.start
		var wave_width: float = SHORE_WAVE_WIDTHS.get(biome, 0.0)
		var points := [a, b, c]
		for i in 3:
			var point: Vector3 = points[i]
			_surface.set_uv(Vector2(shore[i], wave_width))
			point.y = _water_height(biome, start - point.z)
			_surface.add_vertex(point)
		return
	_surface.set_normal(normal)
	if biome not in Terrain.SOFT_SHOULDERS or absf(center_offset) >= _grid.run.drivable_half_width + BAND_WIDTH:
		Oil.add_face(_surface, a, b, c, color)
		return
	# UV2 cadre le pinceau. UV mesure le dégradé transversal de la bordure.
	var kind := 12.0 if biome == "snow" else 11.0
	var colors := Oil.face_colors(a, b, c, color)
	var brush := Oil.face_uvs(a, b, c)
	var points := [a, b, c]
	for i in 3:
		var point: Vector3 = points[i]
		var z := _grid.start - point.z
		var fraction := Terrain.shoulder_fraction(point.x - Road.road_x(z), _grid.run, _grid.median_rows.get(z, 0.0))
		_surface.set_uv(Vector2(fraction, kind))
		_surface.set_uv2(brush[i])
		_surface.set_color(colors[i])
		_surface.add_vertex(point)

static func _terrain_coordinates(point: Vector3, start: int, run) -> Vector2:
	var z := start - point.z
	return Vector2(Terrain.base_offset(point.x - Road.road_x(z), run), z)

func _water_height(biome: String, z: float) -> float:
	if not _water_heights.has(z):
		_water_heights[z] = _grid.water_height(biome, z)
	return _water_heights[z]

func _water_depth(point: Vector3, start: int, biome: String) -> float:
	return _water_height(biome, start - point.z) - point.y

func _shore_distance(point: Vector3, biome: String) -> float:
	var coords := _terrain_coordinates(point, _grid.start, _grid.run)
	return maxf(0.0, Terrain.shore_distance(biome, coords.x, coords.y, _grid.shoreline))
