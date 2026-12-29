extends RefCounted
## Les formations restent sur les rives. Le relief roulable et ses raccords
## conservent leur propre maillage.

const Grid = preload("res://view/biomes/terrain_grid.gd")
const Road = preload("res://arcade/road.gd")
const Terrain = preload("res://view/biomes/terrain.gd")
const Oil = preload("res://view/biomes/oil_pigment.gd")
const PAINT := preload("res://view/biomes/course_paint.tres")
const SIDES := 10
# La couleur du rebord se lit de loin, même sur la face qui reste à l’ombre.
const RIMS := {
	"hills": Color("#a5c363"), "flowers": Color("#a8c976"), "village": Color("#c1bd72"), "forest": Color("#69a58a"),
	"mesa": Color("#ffb164"), "desert": Color("#ffce88"), "beach": Color("#9fc65d"),
	"bridge": Color("#8cc462"), "snow": Color("#edf8fd"),
}
const PAINT_DIRECTION := Vector3(-0.49, 0.61, 0.62)

# Ombre, pied, roche, lumière, crête.
const PIGMENTS := {
	"canyon": [Color("#642b4e"), Color("#ab4e4b"), Color("#cf6348"), Color("#f88a53"), Color("#ffc179")],
	"geode": [Color("#262349"), Color("#473464"), Color("#4c5388"), Color("#8479ae"), Color("#b5a2da")],
	"hills": [Color("#293c65"), Color("#287a65"), Color("#52756d"), Color("#a6bb71"), Color("#ca9da2")],
	"flowers": [Color("#354969"), Color("#488760"), Color("#628b73"), Color("#bed36f"), Color("#eca394")],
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
	"hills": Vector4(73.0, 26.0, 33.0, 28.0),
	"flowers": Vector4(84.0, 25.0, 32.0, 28.0),
	"village": Vector4(113.0, 19.0, 25.0, 25.0),
	"forest": Vector4(76.0, 49.0, 24.0, 25.0),
	"mesa": Vector4(97.0, 49.0, 25.0, 23.0),
	"desert": Vector4(84.0, 18.0, 31.0, 26.0),
	"beach": Vector4(65.0, 34.0, 22.0, 21.0),
	"bridge": Vector4(100.0, 20.0, 22.0, 20.0),
	"snow": Vector4(81.0, 64.0, 28.0, 24.0),
}
const RIDGE_TAPER := {"village": 0.52, "mesa": 0.12, "desert": 0.52, "beach": 0.26, "bridge": 0.47}

static func append_bank(surface: SurfaceTool, grid: Grid, length: int, biome: String, extents: Array[AABB]) -> void:
	if biome in ["canyon", "geode"]:
		var cut := grid.transition
		if cut and cut.after == biome and cut.marker >= grid.start and cut.marker < grid.start + length:
			_entrance(surface, grid, cut.marker, biome)
		return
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
	if biome == "beach" or biome == "bridge":
		# Quelques écueils asymétriques laissent la mer ouverte entre les caps.
		if posmod(section, 3) == 0:
			return
		var height := rng.randf_range(8.0, 25.0)
		_append_peak(surface, grid, length, biome, rng, pigments, 0.84, extents,
			Vector2(-side * (offset + 7.0), length * 0.63 - sway), Vector3(12.0, height, 10.0))
		_append_peak(surface, grid, length, biome, rng, pigments, 0.65, extents,
			Vector2(-side * (offset + 13.0), length * 0.44 - sway), Vector3(7.5, height * 0.52, 7.0))
	else:
		_append_peak(surface, grid, length, biome, rng, pigments, taper, extents,
			Vector2(-side * (offset + 7.0), length * 0.72 - sway), Vector3(bank.z * 0.85, bank.y * 0.66, bank.w * 0.72))
	if biome == "snow":
		# Une arête décalée, à contre-pente du sommet principal.
		var crest := 0.68 + 0.22 * sin(section * 1.71)
		_append_peak(surface, grid, length, biome, rng, pigments, 1.0, extents,
			Vector2(side * (offset - 12.0), length * 0.79 - sway), Vector3(16.0, bank.y * crest, 13.0))

## La section de la borne porte les deux crêtes entières. Les contreforts
## s’étagent derrière la borne et rejoignent la paroi à mesure qu’elle s’ouvre.
static func _entrance(surface: SurfaceTool, grid: Grid, marker: float, biome: String) -> void:
	var cave := biome == "geode"
	var pigments: Array = PIGMENTS[biome]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([marker, biome])
	var extra: float = grid.run.road_half_width - Road.ROAD_HALF_WIDTH
	for side: int in [-1, 1]:
		var previous := PackedVector3Array()
		# La salle souterraine s’élargit surtout à gauche, du côté du lac.
		var mouth := 17.0
		var inner := 30.0
		if cave:
			mouth = 47.0 if side < 0 else 28.0
			inner = 91.0 if side < 0 else 39.0
		for offset: float in [0, 9, 18, 30, 42, 57, 72, 92, 113, 142, 175, 205]:
			var height := rng.randf_range(44.0, 72.0) if cave else rng.randf_range(32.0, 56.0)
			height *= lerpf(0.35, 1.0, smoothstep(0.0, 21.0, offset))
			var crest := rng.randf_range(23.0, 39.0)
			var spur := rng.randf_range(0.0, 6.0)
			var ridge := PackedVector3Array()
			for profile: Vector2 in [Vector2(0, 0), Vector2(0.29, 0.39), Vector2(0.43, 0.55),
					Vector2(0.47, 0.59), Vector2(0.77, 0.87), Vector2(1, 1), Vector2(1.7, 0)]:
				var depth := lerpf(spur, crest, profile.x)
				var edge := lerpf(mouth, inner, smoothstep(0.0, Terrain.TRANSITION, depth))
				var lateral := edge + extra + offset + rng.randf_range(-2.0, 2.0)
				var x := Road.road_x(marker + depth) + side * lateral
				var y := height * profile.y if profile.y > 0 else -5.0
				ridge.append(Vector3(x, y, -depth))
			if not previous.is_empty():
				var a := previous if side > 0 else ridge
				var b := ridge if side > 0 else previous
				var origin := Vector3.BACK * (grid.start - marker)
				for i in ridge.size() - 1:
					var tint: Color = pigments[3] if i == 2 else Color.TRANSPARENT
					_face(surface, origin, height, pigments, rng, a[i], a[i + 1], b[i + 1], tint)
					_face(surface, origin, height, pigments, rng, a[i], b[i + 1], b[i], tint)
			previous = ridge

## La lèvre intérieure suit exactement la voûte. La roche extérieure, éclairée
## comme les sommets, s’évase en profondeur jusque dans les deux contreforts.
static func append_arch(surface: SurfaceTool, rim: PackedVector3Array) -> void:
	var pivot := rim[7] - Vector3.UP * rim[7].y
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(pivot)
	var previous := PackedVector3Array()
	for point in rim:
		var ray := point - pivot
		var ring := PackedVector3Array([ray,
			ray * rng.randf_range(1.15, 1.29) + Vector3.FORWARD * rng.randf_range(1.0, 4.0),
			ray * Vector3(1.69, 1.41, 1) + Vector3.FORWARD * rng.randf_range(4.0, 9.0),
			ray * Vector3(2.64, rng.randf_range(1.64, 2.15), 1) + Vector3.FORWARD * rng.randf_range(14.0, 22.0)])
		if not previous.is_empty():
			for i in ring.size() - 1:
				_face(surface, pivot, 62.0, PIGMENTS.geode, rng, previous[i], previous[i + 1], ring[i + 1], Color.TRANSPARENT)
				_face(surface, pivot, 62.0, PIGMENTS.geode, rng, previous[i], ring[i + 1], ring[i], Color.TRANSPARENT)
		previous = ring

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
	var marine := biome in ["beach", "bridge"]
	var shelf := (marine and taper < 0.5) or biome == "mesa"
	var glacier := biome == "snow"
	var rolling := biome in ["hills", "flowers", "desert"]
	var crown: Color = RIMS[biome]
	var rings: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(),
		PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	var tip := slant * 1.32 + Vector3.UP * dimensions.y
	var envelope := AABB(foot + tip, Vector3.ZERO)
	for i in SIDES:
		var angle := spin + i * TAU / SIDES + rng.randf_range(-0.13, 0.13)
		var span := Vector3(cos(angle), 0.0, sin(angle)) * dimensions * rng.randf_range(0.78, 1.13)
		var step := 0.42 + 0.10 * sin(3.0 * angle) + rng.randf_range(-0.08, 0.08)
		var ridge := rng.randf_range(0.62, 0.84) if not shelf else rng.randf_range(0.72, 0.83)
		var ledge := span * lerpf(0.83, 0.57, taper) + slant * 0.45 + Vector3.UP * dimensions.y * step
		var brow := span * lerpf(0.66, 0.28, taper) + slant + Vector3.UP * dimensions.y * ridge
		if glacier:
			# Les pans de neige suivent des couloirs inclinés, sous la ligne de crête.
			ridge = 0.58 + 0.18 * cos(angle * 2.0) + 0.075 * sin(angle * 5.0)
			brow = span * (0.82 - 0.78 * ridge) + slant * ridge + Vector3.UP * dimensions.y * ridge
		elif rolling:
			brow = span * 0.45 + slant * 0.67 + Vector3.UP * dimensions.y * (0.76 + 0.06 * cos(angle))
		var lip := brow + span * (0.068 if shelf else -0.024) + Vector3.UP * dimensions.y * 0.061
		rings[0].append(span + Vector3.UP * buried)
		rings[1].append(ledge)
		rings[2].append(brow)
		rings[3].append(lip)
		rings[4].append(lip.lerp(tip, 0.38) + Vector3.UP * dimensions.y * (0.038 if shelf else 0.0))
		for ring in rings:
			ring[i].z = clampf(ring[i].z, -reach, reach)
			envelope = envelope.expand(foot + ring[i])
	extents.append(envelope)
	for layer in range(1, rings.size()):
		var low := rings[layer - 1]
		var high := rings[layer]
		var tint := Color.TRANSPARENT
		if glacier and layer >= 3:
			tint = Color("#b4cbe3") if layer == 3 else crown
		elif rolling:
			tint = pigments[3] if biome == "desert" else pigments[1]
		elif layer == 3 and shelf:
			tint = pigments[3]
		elif layer == 4:
			tint = crown
		for i in SIDES:
			var j := (i + 1) % SIDES
			_face(surface, foot, dimensions.y, pigments, rng, low[i], low[j], high[j], tint)
			_face(surface, foot, dimensions.y, pigments, rng, low[i], high[j], high[i], tint)
	if rolling:
		crown = pigments[3] if biome == "desert" else pigments[1]
	var top := rings[-1]
	for i in SIDES:
		_face(surface, foot, dimensions.y, pigments, rng, top[i], top[(i + 1) % SIDES], tip, crown.lightened(0.14))

static func _face(surface: SurfaceTool, foot: Vector3, height: float, pigments: Array, rng: RandomNumberGenerator,
		a: Vector3, b: Vector3, c: Vector3, tint := Color.TRANSPARENT) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var light := smoothstep(-0.58, 0.94, normal.dot(PAINT_DIRECTION) + rng.randf_range(-0.24, 0.24))
	var elevation := (a.y + b.y + c.y) / (3.0 * height)
	var ground: Color = pigments[1]
	var rock := ground.lerp(pigments[2], smoothstep(0.11, 0.69, elevation))
	var accent: Color = pigments[3]
	accent = accent.lerp(pigments[4], smoothstep(0.58, 0.85, elevation + rng.randf_range(-0.09, 0.08)))
	var shade: Color = pigments[0]
	var color := shade.lerp(rock, smoothstep(0.0, 0.51, light)).lerp(accent, 0.86 * smoothstep(0.46, 1.0, light))
	if tint.a > 0.0:
		color = color.lerp(tint.darkened(0.28 * (1.0 - light)), 0.80)
	surface.set_normal(normal)
	Oil.add_face(surface, foot + a, foot + b, foot + c, color)
