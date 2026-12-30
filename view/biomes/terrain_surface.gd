extends RefCounted
## Triangule le relief par rangées et découpe les rives au niveau de l’eau.

const Terrain := preload("res://view/biomes/terrain.gd")
const TerrainGrid := preload("res://view/biomes/terrain_grid.gd")
const Oil := preload("res://view/biomes/oil_pigment.gd")
const Road := preload("res://arcade/road.gd")
const BAND_WIDTH := float(TerrainGrid.STEP)
const VILLAGE_FIELD := Color("#aa8d57")
const VILLAGE_COURTYARD := Color("#b2a288")
# UV2 est libre uniquement sur les faces d’eau. L’indice zéro garde les
# réglages historiques du matériau de route, même dans une section mixte.
const WATER_PROFILES := {
	"harbor": Terrain.Water.HARBOR, "salines": Terrain.Water.BRINE,
	"geode": Terrain.Water.GEODE, "caldera": Terrain.Water.CALDERA,
}
const SHORE_WAVE_WIDTHS := {"harbor": 3.75, "salines": 1.3, "geode": 2.3, "caldera": 1.6, "flowers": 1.2, "mesa": 2.8, "desert": 2.5, "beach": 5.5, "bridge": 5.5}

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
	if _grid.generator:
		_grid.generator.append_span(_surface, TerrainGrid.Native.BIOMES.find(biome), from, to, _near, far,
				_grid.median_rows.get(from, 0.0), _grid.median_rows.get(to, 0.0), not _grid.median_rows.is_empty())
		_near = far
		return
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
	if _grid.has_shore(biome):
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
	var color := _color(biome, center, normal, fleck, wet)
	if biome == "village":
		var side := 1 if center.x > 0 else -1
		var plan := _grid.village
		var field := plan.field_band(side)
		var offset := absf(center.x) - Road.DRIVABLE_HALF_WIDTH
		var local := center.y - start
		var weight := _grid.transition.relief(center.y) if _grid.transition else 1.0
		if offset > field.x and offset < field.y and not plan.in_path(side, local, 1.7):
			color = color.lerp(VILLAGE_FIELD, weight * (0.76 - 0.19 * fleck))
		elif plan.farmyard(side) and offset > 3.8 and offset < field.x and local > 35.4 and local < 68.5:
			color = color.lerp(VILLAGE_COURTYARD, weight * (0.84 - 0.23 * fleck))
	_ground_triangle(a, b, c, normal, color, biome, center, shore)

func _color(biome: String, center: Vector2, normal: Vector3, fleck: float, wet: bool) -> Color:
	if wet:
		return Terrain.surface(biome, center.x, center.y, normal, fleck, true, _grid.shoreline)
	return Terrain.ground_color(biome, center.x, center.y, _grid.transition, normal, fleck, _grid.shoreline)

func _split_shore(a: Vector3, b: Vector3, c: Vector3, depths: Vector3,
		center: Vector2, biome: String, normal: Vector3, fleck: float) -> void:
	var ab := a.lerp(b, depths.x / (depths.x - depths.y))
	var ac := a.lerp(c, depths.x / (depths.x - depths.z))
	if _grid.transition:
		# La rive et l'eau doivent partager le même sommet, même en pente.
		ab.y = _water_height(biome, _grid.start - ab.z)
		ac.y = _water_height(biome, _grid.start - ac.z)
	var wet := depths.x > 0.0
	var inner := _color(biome, center, normal, fleck, wet)
	var outer := _color(biome, center, normal, fleck, not wet)
	# Les intersections découpées portent la distance zéro, sur le contour visible.
	var inner_shore := Vector3.ZERO
	var outer_shore := Vector3.ZERO
	if wet:
		inner_shore.x = _shore_distance(a, biome)
	else:
		outer_shore.y = _shore_distance(b, biome)
		outer_shore.z = _shore_distance(c, biome)
	_ground_triangle(a, ab, ac, normal, inner, biome, center, inner_shore)
	_ground_triangle(ab, b, c, normal, outer, biome, center, outer_shore)
	_ground_triangle(ab, c, ac, normal, outer, biome, center, Vector3(0.0, outer_shore.z, 0.0))

func _ground_triangle(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color,
		biome: String, center: Vector2, shore: Vector3) -> void:
	_surface.set_uv(Vector2.ZERO)
	if color.a < 0.4:
		_surface.set_normal(Vector3.UP)
		var sea := biome == "salines" and absf(center.x) >= Terrain.Salines.BANKS[-1]
		_surface.set_uv2(Vector2(Terrain.Water.SALT_SEA if sea else WATER_PROFILES.get(biome, Terrain.Water.COAST), 0.0))
		_surface.set_color(color)
		var start := _grid.start
		var wave_width: float = SHORE_WAVE_WIDTHS[biome] if _grid.has_shore(biome) else 0.0
		var points := [a, b, c]
		for i in 3:
			var point: Vector3 = points[i]
			_surface.set_uv(Vector2(shore[i], wave_width))
			point.y = _water_height(biome, start - point.z)
			_surface.add_vertex(point)
		return
	_surface.set_normal(normal)
	var edge: float = _grid.run.drivable_half_width if _grid.median_rows.is_empty() else Terrain.Median.DRIVABLE_EDGE
	if biome not in Terrain.SOFT_SHOULDERS or absf(center.x) >= edge + BAND_WIDTH:
		Oil.add_face(_surface, a, b, c, color)
		return
	# UV2 cadre le pinceau. UV mesure le dégradé transversal de la bordure.
	var snow := _grid.transition.snow_cover(center.x, center.y) if _grid.transition else float(biome == "snow")
	var colors := Oil.face_colors(a, b, c, color)
	var brush := Oil.face_uvs(a, b, c)
	var points := [a, b, c]
	for i in 3:
		var point: Vector3 = points[i]
		var z := _grid.start - point.z
		var fraction := Terrain.shoulder_fraction(point.x - Road.road_x(z), _grid.run, _grid.median_rows.get(z, 0.0))
		_surface.set_uv(Vector2(fraction, 11.0 + snow))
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
	return maxf(0.0, _grid.shore_distance(biome, coords.x, coords.y))
