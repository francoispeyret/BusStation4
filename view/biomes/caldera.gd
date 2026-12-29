extends RefCounted
## Chaque rangée appartient au tronçon qui contient son centre. Les marches
## se poursuivent d’après le Z absolu, même lors d’un second tour de Caldeira.

const Terrain := preload("res://view/biomes/terrain.gd")
const Road := preload("res://arcade/road.gd")
const Paint := preload("res://view/biomes/faceted_mesh.gd")
const Steam := preload("res://view/biomes/steam.gd")
const ROCK := [Color("#414574"), Color("#504975"), Color("#333b69"), Color("#535684")]
const LICHEN := Color("#bac339")
static var _rocks: Array[Mesh] = []
static var _basalt: ShaderMaterial


static func populate(plot, center := INF) -> void:
	if _rocks.is_empty():
		_basalt = Paint.PAINT.duplicate()
		_basalt.set_shader_parameter("pigment_fill", 0.36)
		for i in 4:
			var paint := Paint.new()
			column(paint, Vector3.ZERO, 1.0, 1.0, i, false)
			_rocks.append(paint.mesh())
		var moss := Paint.new()
		cushion(moss, Vector3.ZERO, 1.0)
		_rocks.append(moss.mesh())
	var groups := [[], [], [], [], []]
	for local in range(0, plot.CHUNK, 4):
		if plot.budget_spent():
			await plot.placement_resumed
		var z: float = plot.start + local + 2.0
		if Terrain.biome_at(z, plot.run) != "caldera":
			continue
		var scale := Terrain.terrain_scale(z, Terrain.lap_at(z), "caldera", plot.run)
		if scale < 0.06:
			continue
		var axis := Road.road_x(z)
		var step := floori(z / 4.0)
		var gate: bool = plot.run.route.toll_clearway_at(z)
		# La face opposée au lac s’ouvre autour des orgues de la Salamandre.
		var gap := smoothstep(32.0, 68.0, absf(z - center))
		var fold := 0.5 + 0.5 * sin(z * 0.063 + 0.95 * cos(0.13 * z))
		for row in 6:
			var jitter: float = plot.Grid.sample(row, step, 636)
			var radius := 2.62 + 0.49 * jitter
			var offset := 15.4 + 4.0 * row + 0.9 * sin(z * 0.13) + 1.5 * jitter
			# Les gradins les plus proches restent sous la silhouette du cratère.
			var rise := 0.9 + 1.4 * row + fold * (1.3 + 1.05 * row) + 1.8 * jitter
			if row == 5:
				offset = -91.5 - 8.0 * sin(z * 0.038)
				radius *= 2.5
				rise = 1.65 + 4.5 * fold + 1.7 * jitter
			elif gap < 0.02 or (gate and offset < 22.0):
				continue
			else:
				rise *= gap
			var x: float = axis + offset + signf(offset) * plot.road_expansion
			var top := Vector3(x, rise * scale, -local - 2.0 + (row % 2) * 1.8)
			var basis := Basis(Vector3.UP, 0.16 * sin(0.07 * z)).scaled(Vector3(radius, top.y + 5.0, radius))
			groups[(row + step) % 4].append(Transform3D(basis, top))
			if jitter > 0.70 and scale > 0.5:
				groups[4].append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * radius * 0.81), top))
		if step % 12 == 5 and not gate and scale > 0.8:
			_vent(plot, axis, z)
		if step % 5 == 0 and not gate:
			for side: int in [-1, 1]:
				plot.add_model("road_reflector", local + 2.0, side * (plot.ROAD + 1.10), 1.0, atan(Road.road_slope(z)))
	var bank := Node3D.new()
	bank.name = "Orgues"
	plot.add_child(bank)
	for i in groups.size():
		if groups[i].is_empty():
			continue
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = _rocks[i]
		batch.instance_count = groups[i].size()
		var bounds := AABB()
		for j in batch.instance_count:
			var pose: Transform3D = groups[i][j]
			batch.set_instance_transform(j, pose)
			var extent := pose * batch.mesh.get_aabb()
			bounds = extent if j == 0 else bounds.merge(extent)
		batch.custom_aabb = Terrain.bent_bounds(bounds)
		var rock := MultiMeshInstance3D.new()
		rock.name = "Mousse" if i == 4 else "Basalte%d" % i
		rock.multimesh = batch
		rock.material_override = _basalt
		bank.add_child(rock)


static func _vent(plot, axis: float, z: float) -> void:
	var offset := Terrain.caldera_bank(z) + 1.0
	if posmod(floori(z / 48.0), 3) == 1:
		offset = 66.0 + 8.0 * sin(z * 0.038)
	var x: float = axis - offset - plot.road_expansion
	var origin := Vector3(x, plot.grid.height(x, z, false) + 0.29, plot.start - z)
	var rocks := Paint.new()
	for i in 6:
		var arm := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 6.0)
		var stone := origin + arm * (1.11 + 0.24 * sin(i)) - Vector3.UP * 0.26
		rocks.stone(stone, Vector3(1.82, 1.24, 1.73), ROCK[i % 4], i, Color("#cfb741"))
	plot.add_mesh(rocks.mesh(), "Soufre%d" % int(z - plot.start))
	var vapor := Steam.new(Steam.Kind.VENT, z)
	vapor.name = "Fumerolle%d" % int(z - plot.start)
	vapor.position = origin
	plot.add_child(vapor)


static func column(paint: Paint, top: Vector3, radius: float, height: float, variant: int, flat: bool) -> void:
	var rim := Paint.ring(top, Vector2.ONE * radius, 6)
	var base := Paint.ring(top - Vector3.UP * height, Vector2.ONE * radius * 1.06, 6)
	if not flat:
		for i in rim.size():
			rim[i].y -= height * 0.028 * (1.0 + sin(3.2 * variant + 1.94 * i))
	var stone: Color = ROCK[variant % 4]
	var shoulder := PackedVector3Array()
	for point in rim:
		shoulder.append(point.lerp(top, 0.10) + Vector3.UP * height * 0.013)
	paint.bands(base, rim, stone)
	paint.bands(rim, shoulder, stone.lerp(Color("#dd9476"), 0.46))
	paint.cap(shoulder, top + Vector3.UP * height * 0.013, stone.lerp(Color("#cd907e"), 0.34), true)


static func cushion(paint: Paint, top: Vector3, radius: float) -> void:
	for i in 4:
		var arm := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		var point := top + arm * radius * 0.42 - Vector3.UP * radius * 0.04
		paint.oval(point, Vector3(0.48, 0.19, 0.40) * radius, LICHEN.darkened(i * 0.08), 5, i)
