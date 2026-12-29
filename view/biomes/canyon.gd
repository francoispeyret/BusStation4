extends RefCounted
## Chaque coupe dépend du Z de la route. Les deux tronçons d’une couture
## retrouvent ainsi les mêmes strates, y compris au fond d’une gorge latérale.

const Road := preload("res://arcade/road.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const Oil := preload("res://view/biomes/oil_pigment.gd")
const Toll := preload("res://arcade/toll.gd")
const Median := preload("res://arcade/median.gd")
const Creek := preload("res://view/biomes/canyon_creek.gd")

# Altitude relative et retrait en mètres. Aux doubles altitudes, la roche
# forme une corniche assez large pour accueillir les animaux.
const LEVELS := [0.0, 0.10, 0.21, 0.26, 0.35, 0.38, 0.38, 0.43, 0.52, 0.55, 0.55,
	0.62, 0.67, 0.70, 0.70, 0.77, 0.90, 0.94, 1.0, 1.0, 0.0]
const INSETS := [0.0, 1.40, 1.77, 1.56, 1.89, 1.58, 4.12, 4.25, 4.41, 4.04, 6.43,
	6.66, 6.61, 6.28, 8.86, 9.02, 9.61, 9.43, 9.66, 19.0, 24.0]
const STRATA := [
	Color("#c77557"), Color("#a55452"), Color("#cd775d"), Color("#944359"), Color("#dd855a"),
	Color("#ffbc79"), Color("#8b4154"), Color("#c45946"), Color("#db714d"), Color("#ffb76a"),
	Color("#ac4a4b"), Color("#dc7250"), Color("#fb995c"), Color("#ffc479"), Color("#a14652"),
	Color("#ca5e47"), Color("#fa8c55"), Color("#ed7550"), Color("#ffae68"), Color("#b14c46"),
]
const SHELVES := [5, 9, 13]
const RIM := 18
const BRIDGE_HEIGHT := 23.8
const BRIDGE_RIM := 24.5


static func populate(plot, center := INF) -> void:
	var creek := Creek.new(plot)
	creek.append_to(plot)
	_landmarks(plot, creek)
	for side: int in [-1, 1]:
		var near := PackedVector3Array()
		for local in range(0, plot.CHUNK, plot.Grid.STEP):
			if plot.budget_spent():
				await plot.placement_resumed
			var z: int = plot.start + local
			var end: int = local + plot.Grid.STEP
			# Les dernières coupes s’enfoncent dans le sol avant la borne.
			if Terrain.biome_at(z + 0.5 * plot.Grid.STEP, plot.run) != "canyon":
				continue
			if near.is_empty():
				near = _section(plot, local, side, center, creek)
			var far := _section(plot, end, side, center, creek)
			for i in STRATA.size():
				var a := near[i] if side > 0 else far[i]
				var b := far[i] if side > 0 else near[i]
				var c := far[i + 1] if side > 0 else near[i + 1]
				var d := near[i + 1] if side > 0 else far[i + 1]
				_face(plot.relief, a, b, c, STRATA[i])
				_face(plot.relief, a, c, d, STRATA[i])
			_populate_face(plot, side, near, far, local, creek)
			near = far
	if plot.index % 3 == 0 and absf(plot.start + 36 - center) > 80.0:
		plot.add_model("condor", 36.0, 19.0, 1.3, 0.0, plot.Placement.Support.AIR, "soar", 32.0)


static func width_at(z: float, side: int) -> float:
	var folds := 1.55 * sin(0.073 * z + 1.36 * side) + 0.77 * sin(0.177 * z - side)
	return 7.5 + folds + 0.18 * cos(z * 0.51)


static func _mouth_z(lap: int) -> float:
	return Road.z_for_lap(lap) + (235.0 if lap % 3 else 746.0) + 35.0 * sin(lap * 1.91)


static func _bridge_z(lap: int, chunk: int) -> float:
	# Le pont et la gorge occupent des moitiés de tour opposées, hors de l’alcôve.
	var target := Road.z_for_lap(lap) + (680.0 if lap % 3 else 310.0)
	return (floorf(target / chunk) + 0.5) * chunk


static func _landmarks(plot, creek: Creek) -> void:
	var lap := Terrain.lap_at(plot.start + plot.CHUNK * 0.5)
	var bridge := _bridge_z(lap, plot.CHUNK)
	if bridge == plot.start + plot.CHUNK * 0.5:
		plot.add_model("canyon_bridge", bridge - plot.start, 0.0, 1.0, 0.0,
			plot.Placement.Support.DECK, "", BRIDGE_HEIGHT)
	# Le piton s’isole dans la gorge secondaire. Garder son socle entier
	# dans une seule parcelle, au-delà de la berge si le ruisseau la rejoint.
	var spire := _mouth_z(lap) + 4.0
	if spire >= plot.start and spire < plot.start + plot.CHUNK:
		var local := clampf(spire - plot.start, 5.0, plot.CHUNK - 5.0)
		var side := 1 if lap % 2 == 0 else -1
		var offset: float = plot.ROAD + 6.75
		if side == creek.side and creek.clearance(plot.start + roundi(local)) > 0.0:
			offset += 6.0
		plot.add_model("canyon_spire", local, side * offset)


static func branch(z: float, side: int, lap: int) -> float:
	# La paroi tourne vers l’extérieur puis longe un canyon secondaire étroit.
	# La bouche est évasée, la gorge se perd derrière un coude au loin.
	if (lap % 2 == 0) != (side > 0):
		return 0.0
	var d := z - _mouth_z(lap)
	var mouth := 1.0 - smoothstep(13.0, 37.0, absf(d))
	var throat := 1.0 - smoothstep(3.0, 17.0, absf(d - 4.0))
	return 12.0 * mouth + 72.0 * throat


static func _section(plot, local: int, side: int, center: float, creek: Creek) -> PackedVector3Array:
	var z: int = plot.start + local
	var lap := Terrain.lap_at(z)
	var fade := Terrain.terrain_scale(z, lap, "canyon", plot.run)
	if Terrain.biome_at(z, plot.run) != "canyon":
		fade = 0.0
	var edge := Median.road_edge(plot.run, Median.factor(plot.run, z))
	var fork := Toll.fork(z - plot.run.toll_z_at(z))
	var width := width_at(z, side)
	# Préserver les guichets, le quai et le panneau, même entre deux coupes.
	width = maxf(width, 10.0 * (1.0 - smoothstep(9.0, 24.0, absf(z - Road.stop_z(lap)))))
	if side > 0:
		var marker := minf(z - Road.z_for_lap(lap), Road.z_for_lap(lap + 1) - z)
		width = maxf(width, 10.0 * (1.0 - smoothstep(7.0, 20.0, marker)))
	if side == creek.side:
		width = maxf(width, creek.clearance(z))
	var axis := Road.road_x(z)
	var offset := edge + width + 6.5 * fork + branch(z, side, lap)
	# Deux coupes consécutives partagent l’altitude de leurs appuis.
	var shelf_z := floorf(z / 8.0) * 8.0 + 2.0
	var height := 20.0 + 3.3 * sin(shelf_z * 0.052 + side) + 2.8 * cos(shelf_z * 0.113 - side)
	var bowl := 1.0 - smoothstep(32.0, 94.0, absf(z - center))
	if bowl > 0.0:
		var outer := 25.0
		if side < 0:
			# Le fond de l’alcôve reste derrière les ailes, même en virage.
			outer = 60.0 + axis - Road.road_x(center) + plot.road_expansion
		offset = lerpf(offset, outer, bowl)
		height = lerpf(height, 27.1, bowl)
	var section := PackedVector3Array()
	var slope := 0.92 + 0.30 * sin(z * 0.097 + side) + 0.18 * cos(z * 0.18 - side)
	var erosion := 0.57 * sin(0.36 * z + side) + 0.42 * cos(0.15 * z - side)
	# Les trois coupes portant les culées forment deux replats à la même
	# altitude, y compris en virage et quand la chaussée se dédouble.
	var bridge := _bridge_z(lap, plot.CHUNK)
	var seat := 1.0 - smoothstep(4.0, 24.0, absf(z - bridge))
	if seat > 0.0:
		var span := BRIDGE_RIM + side * (Road.road_x(bridge) - axis)
		slope = lerpf(slope, (span - offset) / INSETS[RIM], seat)
		height = lerpf(height, BRIDGE_HEIGHT + 0.16, seat)
	for i in LEVELS.size():
		var level: float = LEVELS[i]
		var y := height * level
		var distance: float = INSETS[i] * slope
		if level > 0.0:
			# Les bancs durs avancent au-dessus des couches plus friables.
			var jitter: float = plot.Grid.sample(i, z, side) - 0.5
			var detail := erosion + 0.74 * jitter + 0.48 * sin(z * 0.28 + level * 9.0)
			distance = maxf(0.0, distance + detail * (1.0 - seat))
			if i not in SHELVES and i - 1 not in SHELVES and i != RIM and i != RIM + 1:
				y += 0.45 * jitter
		section.append(Vector3(axis + side * (offset + distance), fade * y - 0.16, -local))
	return section


static func _face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, pigment: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var shade := smoothstep(-0.75, 0.88, normal.z * 0.82 + normal.y * 0.65)
	var color := pigment.lerp(Color("#542b57"), 0.27 * (1.0 - shade))
	surface.set_normal(normal)
	Oil.add_face(surface, a, b, c, color)


static func _populate_face(plot, side: int, near: PackedVector3Array, far: PackedVector3Array,
		local: int, creek: Creek) -> void:
	if minf(near[RIM].y, far[RIM].y) < 9.0:
		return
	var z: int = plot.start + local + 2
	var foot := (near[0] + far[0]) * 0.5
	var offset: float = side * (foot.x - plot.Grid.center_at(z)) - plot.road_expansion
	var rng = plot.rng
	var dry := side != creek.side or creek.clearance(z) == 0.0
	if dry and offset > plot.ROAD + 2.8 and plot.Grid.sample(side, z, 462) < 0.065:
		var size_: float = 0.78 + 0.45 * plot.Grid.sample(side, z, 463)
		plot.add_model("canyon_thorn", local + 2, side * (plot.ROAD + 1.65), size_, z * 0.72)
	if not dry:
		# La rive extérieure reste habitée dans la grande alcôve.
		var edge: float = Median.road_edge(plot.run, Median.factor(plot.run, z)) + Road.LANE_WIDTH - plot.road_expansion
		var bank: float = edge + 5.5 + rng.next() * 0.64
		if rng.next() < 0.18 and offset > bank + 1.5:
			plot.add_model("cactus%d" % rng.variant(), local + 2, side * bank, 0.69, rng.next() * TAU)
		elif offset > edge + 5.5 and rng.next() < 0.53:
			plot.add_model("canyon_grass", local + 2, side * minf(offset - 0.28, bank), 0.95, rng.next() * TAU)
		if offset > bank + 2.8 and rng.next() < 0.4:
			plot.add_model("canyon_scree", local + 2, side * (bank + 2.2), 0.66, side * PI * 0.5)
	if dry and rng.next() < 0.40:
		var scale_: float = clampf((offset - plot.ROAD - 0.4) * 0.47, 0.42, 1.35)
		plot.add_model("canyon_scree", local + 2, side * (offset - 0.84 * scale_), scale_,
			side * PI * 0.5 + rng.next() * 0.38 - 0.19)
	if dry and rng.next() < 0.62:
		plot.add_model("canyon_grass", local + 1, side * (offset - rng.next() * 2.3 - 0.45),
			0.54 + 0.63 * rng.next(), rng.next() * TAU)
	if absf(near[RIM].x - far[RIM].x) > 3.6 or not is_equal_approx(near[RIM].y, far[RIM].y):
		return
	var rim: float = rng.next()
	var key := "canyon_grass"
	if rim < 0.11:
		key = "canyon_vulture"
	elif rim < 0.24:
		key = "canyon_tree_vulture"
	elif rim < 0.50:
		key = "canyon_tree"
	elif rim < 0.83:
		key = "cactus%d" % rng.variant()
	_perch(plot, side, near, far, RIM, key)
	if rng.next() < 0.55:
		var ledge: int = SHELVES[rng.variant()]
		var kind: float = rng.next()
		key = "canyon_grass"
		if kind < 0.18:
			key = "canyon_goat"
		elif kind < 0.34:
			key = "canyon_nest"
		elif kind < 0.55:
			key = "canyon_tree"
		_perch(plot, side, near, far, ledge, key)


static func _perch(plot, side: int, a: PackedVector3Array, b: PackedVector3Array, i: int, key: String) -> void:
	var point := (a[i] + b[i]) * 0.5
	var span := 0.5 * absf(a[i + 1].x + b[i + 1].x - 2.0 * point.x)
	if span < 1.85 and key in ["canyon_goat", "canyon_nest"]:
		key = "canyon_grass"
	if span < 0.85:
		return
	point.x += side * minf(span * 0.50, 1.05)
	var offset: float = point.x - plot.Grid.center_at(plot.start - point.z) - side * plot.road_expansion
	var yaw: float = plot.rng.next() * TAU
	var size_: float = 0.84 + 0.38 * plot.rng.next()
	if key in ["canyon_goat", "canyon_vulture"]:
		yaw = 0.54 if side < 0 else PI - 0.54
	elif key.begins_with("canyon_tree"):
		yaw = side * 0.94
		size_ *= 0.78
	# Le support est la corniche, pas le sol de la route en contrebas.
	plot.add_model(key, -point.z, offset, size_, yaw, plot.Placement.Support.DECK, "", point.y - 0.045)
