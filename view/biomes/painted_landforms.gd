extends RefCounted
## Les formations restent sur les rives. Le relief roulable et ses raccords
## conservent leur propre maillage.

const Grid = preload("res://view/biomes/terrain_grid.gd")
const Road = preload("res://arcade/road.gd")
const Terrain = preload("res://view/biomes/terrain.gd")
const Oil = preload("res://view/biomes/oil_pigment.gd")
const PAINT := preload("res://view/biomes/course_paint.tres")
const SIDES := 7
const PAINT_DIRECTION := Vector3(-0.49, 0.61, 0.62)

# Ombre, pied, roche, lumière, crête.
const PIGMENTS := {
	"hills": [Color("#293c65"), Color("#287a65"), Color("#52756d"), Color("#a6bb71"), Color("#ca9da2")],
	"village": [Color("#494063"), Color("#63836e"), Color("#8b7381"), Color("#d1a26d"), Color("#e8b897")],
	"forest": [Color("#233453"), Color("#1c6560"), Color("#355b6f"), Color("#75a294"), Color("#8c91b4")],
	"mesa": [Color("#532f59"), Color("#a45362"), Color("#bf635d"), Color("#f4af70"), Color("#ffd78b")],
	"desert": [Color("#69475f"), Color("#b97764"), Color("#ce8e60"), Color("#efbc7c"), Color("#f7d699")],
	"beach": [Color("#393757"), Color("#36736c"), Color("#a36670"), Color("#dda786"), Color("#f8cb8f")],
	"bridge": [Color("#263752"), Color("#1e6e72"), Color("#307e79"), Color("#6bb283"), Color("#a0c979")],
	"snow": [Color("#2f3765"), Color("#335a81"), Color("#507ba0"), Color("#9ed0d2"), Color("#e2efe2")],
}

# Distance à la route, hauteur moyenne, rayon latéral et rayon longitudinal.
const BANKS := {
	"hills": Vector4(73.0, 42.0, 24.0, 26.0),
	"village": Vector4(113.0, 19.0, 25.0, 25.0),
	"forest": Vector4(76.0, 49.0, 24.0, 25.0),
	"mesa": Vector4(97.0, 49.0, 25.0, 23.0),
	"desert": Vector4(84.0, 29.0, 27.0, 23.0),
	"beach": Vector4(65.0, 34.0, 22.0, 21.0),
	"bridge": Vector4(100.0, 28.0, 22.0, 20.0),
	"snow": Vector4(73.0, 56.0, 24.0, 24.0),
}
const RIDGE_TAPER := {"village": 0.52, "mesa": 0.12, "desert": 0.52, "beach": 0.26, "bridge": 0.47}

static func append_bank(surface: SurfaceTool, grid: Grid, length: int, biome: String, extents: Array[AABB]) -> void:
	if not BANKS.has(biome):
		return
	var section := floori(float(grid.start) / length)
	if biome in ["village", "desert"] and posmod(section, 3) == 1:
		return
	var bank: Vector4 = BANKS[biome]
	var side := -1.0 if posmod(section, 4) < 2 else 1.0
	if biome == "beach":
		side = -1.0
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([section, biome])
	var sway := rng.randf_range(-6.0, 6.0)
	var offset := bank.x + rng.randf_range(-6.0, 8.0)
	var taper: float = RIDGE_TAPER.get(biome, 0.88)
	var pigments: Array = PIGMENTS[biome]
	var peak_scale := rng.randf_range(0.79, 1.11)
	_append_peak(surface, grid, length, biome, rng, pigments, taper, extents, Vector2(side * offset, length * 0.53 + sway),
		Vector3(bank.z, bank.y * peak_scale, bank.w))
	_append_peak(surface, grid, length, biome, rng, pigments, taper, extents,
		Vector2(side * (offset + 2.0), length * 0.22 + sway), Vector3(bank.z * 0.61, bank.y * 0.49, bank.w * 0.67))
	var across := biome != "bridge" or posmod(section, 2) == 0
	if across:
		var width := 0.64 if biome == "beach" else 0.85
		_append_peak(surface, grid, length, biome, rng, pigments, taper, extents,
			Vector2(-side * (offset + 7.0), length * 0.72 - sway), Vector3(bank.z * width, bank.y * 0.66, bank.w * 0.72))

static func _append_peak(surface: SurfaceTool, grid: Grid, length: int, biome: String, rng: RandomNumberGenerator,
		pigments: Array, taper: float, extents: Array[AABB], site: Vector2, dimensions: Vector3) -> void:
	# Une formation reste entière, jusque sous le niveau le plus bas du sol ou de l'eau.
	var reach := dimensions.z * 1.15
	site.y = clampf(site.y, reach + 0.1, length - reach - 0.1)
	var z := grid.start + site.y
	if Terrain.biome_at(z - reach, grid.run) != biome or Terrain.biome_at(z + reach, grid.run) != biome:
		return
	var offset: float = site.x + signf(site.x) * (grid.run.road_half_width - Road.ROAD_HALF_WIDTH)
	var x := Grid.center_at(z) + offset
	var foot := Vector3(x, grid.height(x, z, false), -site.y)
	var buried := (-6.0 if biome == "bridge" else -4.0) - foot.y
	var spin := rng.randf_range(0.0, TAU)
	var slant := Vector3(rng.randf_range(-0.39, 0.39), 0.0, rng.randf_range(-0.32, 0.32)) * dimensions
	var bottom := PackedVector3Array()
	var ledge := PackedVector3Array()
	var crest := PackedVector3Array()
	for i in SIDES:
		var angle := spin + i * TAU / SIDES + rng.randf_range(-0.12, 0.12)
		var span := Vector3(cos(angle), 0.0, sin(angle)) * dimensions * rng.randf_range(0.82, 1.13)
		bottom.append(span + Vector3.UP * buried)
		ledge.append(span * lerpf(0.85, 0.57, taper) + slant * 0.45 + Vector3.UP * dimensions.y * rng.randf_range(0.30, 0.56))
		crest.append(span * lerpf(0.71, 0.24, taper) + slant + Vector3.UP * dimensions.y * rng.randf_range(0.62, 0.86))
	var tip := slant * 1.32 + Vector3.UP * dimensions.y
	var envelope := AABB(foot + tip, Vector3.ZERO)
	for rim: PackedVector3Array in [bottom, ledge, crest]:
		for point in rim:
			envelope = envelope.expand(foot + point)
	extents.append(envelope)
	for i in SIDES:
		var j := (i + 1) % SIDES
		_face(surface, foot, dimensions.y, pigments, rng, bottom[i], bottom[j], ledge[j])
		_face(surface, foot, dimensions.y, pigments, rng, bottom[i], ledge[j], ledge[i])
		_face(surface, foot, dimensions.y, pigments, rng, ledge[i], ledge[j], crest[i])
		_face(surface, foot, dimensions.y, pigments, rng, ledge[j], crest[j], crest[i])
		_face(surface, foot, dimensions.y, pigments, rng, crest[i], crest[j], tip)

static func _face(surface: SurfaceTool, foot: Vector3, height: float, pigments: Array, rng: RandomNumberGenerator,
		a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var light := smoothstep(-0.58, 0.94, normal.dot(PAINT_DIRECTION) + rng.randf_range(-0.24, 0.24))
	var elevation := (a.y + b.y + c.y) / (3.0 * height)
	var ground: Color = pigments[1]
	var rock := ground.lerp(pigments[2], smoothstep(0.11, 0.69, elevation))
	var accent: Color = pigments[3]
	accent = accent.lerp(pigments[4], smoothstep(0.58, 0.85, elevation + rng.randf_range(-0.09, 0.08)))
	var shade: Color = pigments[0]
	var color := shade.lerp(rock, smoothstep(0.0, 0.51, light)).lerp(accent, 0.86 * smoothstep(0.46, 1.0, light))
	surface.set_normal(normal)
	Oil.add_face(surface, foot + a, foot + b, foot + c, color)
