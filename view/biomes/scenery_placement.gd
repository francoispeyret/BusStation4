extends RefCounted
## Une emprise s'apprécie dans la section avant d'y instancier le décor.

const Terrain := preload("res://view/biomes/terrain.gd")
const Grid := preload("res://view/biomes/terrain_grid.gd")
const Road := preload("res://arcade/road.gd")
const Toll := preload("res://arcade/toll.gd")
const Shape := preload("res://view/biomes/faceted_mesh.gd")

const CELL := 8.0
const INSET := 0.045
const FOOTING := {
	"hills": Color("#77856b"), "flowers": Color("#a49274"), "village": Color("#ac9b88"), "forest": Color("#638575"),
	"mesa": Color("#ad6a56"), "desert": Color("#bc8b67"), "beach": Color("#b39a85"),
	"city": Color("#a29ca1"), "snow": Color("#90aab9"),
}

enum Support { GROUND, FOUNDATION, WATER, AIR, DECK, FLOWER_BED }

class Site:
	var pose: Transform3D
	var elevation: float

var ground: Grid
var length_: int
var footing := Shape.new()
var footing_count := 0
var _occupied: Dictionary[Vector2i, Array] = {}

func _init(grid: Grid, length: int) -> void:
	ground = grid
	length_ = length

func place(kind: String, biome: String, bounds: AABB, local: float, offset: float, basis: Basis,
		support: Support, lift: float, excursion: Vector3, turns: bool, root_radius: float, flex: float) -> Site:
	var z := ground.start + local
	var x := Grid.center_at(z) + offset
	var center := Vector3(x, 0.0, -local)
	var rest := Transform3D(basis, center) * bounds
	var swept := rest
	if turns:
		var radius := _radius(basis, bounds)
		swept = AABB(Vector3(x - radius, rest.position.y, -local - radius), Vector3(2.0 * radius, rest.size.y, 2.0 * radius))
	var moving := not excursion.is_zero_approx()
	var relative := Vector2(swept.position.x - x, swept.end.x - x)
	if moving:
		var local_drift := excursion.x + 0.309 * 0.5 * swept.size.z + 0.105
		relative += Vector2(-local_drift, local_drift) + Vector2.ONE * offset
		# L'emprise entre objets reste mesurée sur les axes du monde.
		var drift := Vector3(excursion.x + 0.309 * excursion.z + 0.105, excursion.y + 0.10, excursion.z + 0.105)
		swept.position -= drift
		swept.size += 2.0 * drift
	if flex > 0.0:
		var reach := Vector3(flex, 0.0, flex)
		swept.position -= reach
		swept.size += 2.0 * reach
	if not _valid_extent(kind, biome, swept, support, relative, moving):
		return null
	# Les fondations sondent leur emprise et le tablier fixe sa propre hauteur.
	var terrain_y := 0.0
	if support != Support.DECK and support != Support.FOUNDATION:
		terrain_y = ground.height(x, z, support != Support.WATER)
	var elevation := lift
	var planted_y := terrain_y + elevation
	var footing_bottom := terrain_y
	match support:
		Support.FLOWER_BED:
			# Incliner la base des bouquets sur les facettes, en gardant les tiges verticales.
			# Le cisaillement ne modifie pas l’emprise horizontale réservée.
			var dx := (ground.height(x + 1.7, z) - ground.height(x - 1.7, z)) / 3.4
			var dz := (ground.height(x, z - 1.7) - ground.height(x, z + 1.7)) / 3.4
			if maxf(absf(dx), absf(dz)) > 0.30:
				return null
			basis.x.y = dx * basis.x.x + dz * basis.x.z
			basis.z.y = dx * basis.z.x + dz * basis.z.z
			swept = Transform3D(basis, center) * bounds
			swept = swept.grow(flex)
			planted_y -= 0.04
		Support.GROUND:
			var radius := root_radius if root_radius > 0 else clampf(0.39 * minf(rest.size.x, rest.size.z), 0.08, 0.98)
			var footing_heights := ground.height_range(_xz(rest) if bounds.size.y < 0.48 and excursion.is_zero_approx()
				else Rect2(Vector2(x - radius, -local - radius), Vector2.ONE * (2.0 * radius)))
			if footing_heights.y - footing_heights.x > maxf(0.24, 0.68 * rest.size.y):
				return null
			# Les petites racines et les pierres pénètrent légèrement dans leur support.
			var embed := minf(0.20, terrain_y - footing_heights.x + 0.038) if excursion.is_zero_approx() else 0.022
			elevation -= maxf(0.0, bounds.position.y) * basis.y.length() + embed
			planted_y = terrain_y + elevation
		Support.FOUNDATION:
			var contact := ground.height_range(_xz(rest))
			if contact.y - contact.x > 0.98:
				return null
			planted_y = contact.y + 0.018 - bounds.position.y * basis.y.length()
			footing_bottom = contact.x - 0.12
	var occupied := swept
	occupied.position.y += planted_y
	if support == Support.FOUNDATION:
		occupied.size.y += maxf(0.0, occupied.position.y - footing_bottom)
		occupied.position.y = minf(occupied.position.y, footing_bottom)
	if not _reserve(occupied.grow(INSET)):
		return null
	var result := Site.new()
	result.pose = Transform3D(basis, Vector3(x, planted_y, -local))
	result.elevation = elevation
	if support == Support.FOUNDATION:
		_append_footing(result.pose, bounds, biome)
	return result

func _valid_extent(kind: String, biome: String, swept: AABB, support: Support, relative: Vector2, moving: bool) -> bool:
	var first := ground.start - swept.end.z
	var last := ground.start - swept.position.z
	# Les sections sont indépendantes et peuvent arriver dans n'importe quel ordre.
	if first < ground.start + INSET or last > ground.start + length_ - INSET:
		return false
	if Terrain.biome_at(first, ground.run) != biome or Terrain.biome_at(last, ground.run) != biome:
		return false
	var boss = ground.run.boss_for_scenery()
	var wet := ground.has_shore(biome)
	for z in [first, 0.5 * (first + last), last]:
		var road_x := Grid.center_at(z)
		var near := relative.x if moving else swept.position.x - road_x
		var far := relative.y if moving else swept.end.x - road_x
		var lateral := 0.0 if near < 0.0 and far > 0.0 else minf(absf(near), absf(far))
		if support != Support.DECK and lateral < ground.run.drivable_half_width + 0.13:
			return false
		if kind != "bridge_pier" and lateral < ground.run.drivable_half_width + 7.0:
			var gate_z: float = ground.run.toll_z_at(z)
			if first < gate_z + Toll.FORK_TO and last > gate_z + Toll.FORK_FROM:
				return false
		var lap: int = Terrain.lap_at(z)
		var stop := Road.stop_z(lap)
		if biome in ["city", "village"]:
			var platform_edge: float = ground.run.stop_lane * Road.LANE_WIDTH + 5.4
			if signf(near + far) == ground.run.stop_side(lap) and lateral < platform_edge \
					and first < stop + 7.5 and last > stop - 7.5:
				return false
		elif lateral < ground.run.drivable_half_width + 20.0 and first < stop + 22.0 and last > stop - 22.0:
			return false
		# Conserver la visibilité de la borne et l'emprise de ses deux montants.
		var sign_x: float = ground.run.drivable_half_width + 2.85
		if far > sign_x - 2.9 and near < sign_x + 2.9:
			var next := Road.z_for_lap(lap + 1)
			if (next - last < 5.2 and next - first > -3.0) or (lap > 1 and first - Road.z_for_lap(lap) < 4.2):
				return false
		if boss != null and boss.replaces_scenery(kind, 0.5 * (near + far), z):
			return false
		if support == Support.WATER and biome == "bridge" and lateral < ground.run.road_half_width + 5.7:
			return false
		if wet and support != Support.AIR and support != Support.DECK:
			for sample_offset in [near, far, 0.5 * (near + far)]:
				var distance := ground.shore_distance(biome, Terrain.base_offset(sample_offset, ground.run), z)
				if (distance < 0.57 if support == Support.WATER else distance > -0.57):
					return false
				if absf(distance) < 3.2 and ground.is_wet(biome, sample_offset + road_x, z) != (support == Support.WATER):
					return false
	return true

func reserve_landform(bounds: AABB) -> void:
	_cover(bounds)

func reserve_ground_strip(kind: String, biome: String, parts: Array[AABB]) -> bool:
	# Les tranches contiguës décrivent une seule emprise qui suit la route.
	for part in parts:
		if not _valid_extent(kind, biome, part, Support.GROUND, Vector2.ZERO, false) or not is_clear(part.grow(INSET)):
			return false
	for part in parts:
		_cover(part.grow(INSET))
	return true

func _reserve(bounds: AABB) -> bool:
	if not is_clear(bounds):
		return false
	_cover(bounds)
	return true

func is_clear(bounds: AABB) -> bool:
	var zone := _xz(bounds)
	var low := Vector2i((zone.position / CELL).floor())
	var high := Vector2i((zone.end / CELL).floor())
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			var cell := Vector2i(x, z)
			if not _occupied.has(cell):
				continue
			for other: AABB in _occupied[cell]:
				if bounds.intersects(other):
					return false
	return true

func _cover(bounds: AABB) -> void:
	var rect := _xz(bounds)
	var low := Vector2i((rect.position / CELL).floor())
	var high := Vector2i((rect.end / CELL).floor())
	for x in range(low.x, high.x + 1):
		for z in range(low.y, high.y + 1):
			var cell := Vector2i(x, z)
			if not _occupied.has(cell):
				_occupied[cell] = []
			_occupied[cell].append(bounds)

func _append_footing(pose: Transform3D, bounds: AABB, biome: String) -> void:
	var rect := _xz(bounds)
	var top: PackedVector3Array = []
	for corner: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
		top.append(pose * Vector3(corner.x, bounds.position.y + 0.014, corner.y))
	var color: Color = FOOTING[biome]
	footing.quad(top[0], top[1], top[2], top[3], color)
	for i in 4:
		var a := top[i]
		var b := top[(i + 1) % 4]
		var segments := maxi(1, ceili(a.distance_to(b) / 2.0))
		for j in segments:
			var left := a.lerp(b, float(j) / segments)
			var right := a.lerp(b, float(j + 1) / segments)
			var foot_l := Vector3(left.x, ground.height(left.x, ground.start - left.z) - 0.16, left.z)
			var foot_r := Vector3(right.x, ground.height(right.x, ground.start - right.z) - 0.16, right.z)
			footing.quad(foot_l, foot_r, right, left, color)
	footing_count += 1

static func _radius(basis: Basis, bounds: AABB) -> float:
	return Vector2(maxf(absf(bounds.position.x), absf(bounds.end.x)), maxf(absf(bounds.position.z), absf(bounds.end.z))).length() * basis.x.length()

static func _xz(bounds: AABB) -> Rect2:
	return Rect2(Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.size.x, bounds.size.z))
