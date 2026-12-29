extends RefCounted
## Les digues suivent les mêmes rangées de 4 m que la chaussée. Chaque
## couleur appartient à un bassin entier, y compris à cheval sur deux lots.

const Road := preload("res://arcade/road.gd")
const Paint := preload("res://view/biomes/faceted_mesh.gd")
const CELL := 36.0
const BANKS := [12.0, 36.0, 56.0, 88.0, 120.0]
const BRINES := [Color("#ee6997"), Color("#ff9dbe"), Color("#b681d8"),
	Color("#68cdc4"), Color("#ea86b4"), Color("#4bc0ce"), Color("#f781a2")]
const SALT := Color("#fff1df")
const LAVENDER := Color("#c2a8d7")
const TIMBER := Color("#87533f")
const OAK := Color("#d18b53")
const BLUE := Color("#355699")
const INK := Color("#29326a")
static var _hut: Mesh
static var _cones: Mesh
static var _rakes: Mesh
static var _island: Mesh
static var _flow: Mesh
static var _foam: Mesh


static func in_pond(x: float, z: float, center: float) -> bool:
	return x > 0.0 and x < BANKS[3] and absf((floorf(z / CELL) + 0.5) * CELL - center) < 70.0


static func color_at(x: float, z: float, site) -> Color:
	if absf(x) >= BANKS[-1]:
		return Color("#2263ad")
	if site and in_pond(x, z, site.center):
		return Color("#44bfca")
	var row := floori(z / CELL)
	var band := 0
	while absf(x) >= BANKS[band + 1]:
		band += 1
	return BRINES[posmod(3 * band + 2 * row + (1 if x > 0.0 else 0), BRINES.size())]


static func populate(plot, center := INF) -> void:
	var bank := Paint.new()
	var segments := 0
	for local in range(0, plot.CHUNK, 4):
		if plot.budget_spent():
			await plot.placement_resumed
		var z: float = plot.start + local
		if plot.Terrain.biome_at(z + 2.0, plot.run) != "salines":
			continue
		var link = plot.grid.transition
		if link and absf(z + 2.0 - link.marker) < 13.0:
			continue
		var axis := Road.road_x(z)
		var next := Road.road_x(z + 4.0)
		var step := floori(z / CELL)
		var gate: bool = plot.run.route.toll_clearway_at(z)
		var cross_bank := is_zero_approx(fposmod(z, CELL))
		var full: bool = not link or absf(z - link.marker) > plot.Terrain.TRANSITION + 15.0
		for side: int in [-1, 1]:
			var merge := in_pond(side * 20.0, z + 2.0, center)
			var before := in_pond(side * 20.0, z - 2.0, center)
			# Les trois premières limites passent à la rangée suivante
			# sur cinq voies. Les deux dernières restent à 88 et 120 m.
			var extra := 4.0 if plot.road_expansion > 0.0 else 0.0
			for i in BANKS.size():
				if (merge and i in [1, 2]) or (i == 0 and gate):
					continue
				var offset: float = side * (BANKS[i] + (extra if i < 3 else 0.0))
				var a := Vector3(axis + offset, -0.15, -local)
				var b := Vector3(next + offset, -0.15, -local - 4.0)
				_dike(bank, a, b, Vector3.RIGHT, 0.82 if i else 1.16)
				segments += 1
			if not cross_bank:
				continue
			var from := 88.0 if merge and before else (23.0 if gate else 12.0 + extra)
			var origin := Vector3(axis, -0.12, -local)
			var sluice: bool = full and side == -1 and posmod(step, 7) == 1
			if sluice:
				_cross(bank, origin, side, from, 26.5)
				_cross(bank, origin, side, 29.5, 120.0)
				_build_hut(plot, origin + Vector3(-28, 0, 0))
			else:
				_cross(bank, origin, side, from, 120.0)
			if not full:
				continue
			if posmod(step + 2 * side, 5) == 1:
				if not _island:
					_island = _make_island()
				_place(plot, _island, "Îlot", origin + Vector3(171 * side, -0.81, 0))
			if merge or before:
				if posmod(step, 2) == 1:
					if not _cones:
						_cones = _make_cones()
					_place(plot, _cones, "Camelles", origin + Vector3(101, -0.88, 0))
				continue
			if sluice:
				continue
			if posmod(step + side, 3) == 0:
				if not _cones:
					_cones = _make_cones()
				_place(plot, _cones, "Camelles", origin + Vector3(46 * side, -0.88, 0))
			if not gate and posmod(step - side, 5) == 0:
				if not _rakes:
					_rakes = _make_rakes()
				_place(plot, _rakes, "Râteaux", origin + Vector3((17.0 + extra) * side, 0, 0))
	if segments:
		plot.add_mesh(bank.mesh(), "Digues")


static func _cross(paint: Paint, start: Vector3, side: int, from: float, to: float) -> void:
	var a := start + Vector3.RIGHT * side * from
	var b := start + Vector3.RIGHT * side * to
	if side > 0:
		_dike(paint, a, b, Vector3.BACK, 1.13)
	else:
		_dike(paint, b, a, Vector3.BACK, 1.13)


static func _dike(paint: Paint, a: Vector3, b: Vector3, across: Vector3, width: float) -> void:
	var edge := across * width
	var crest := edge * 0.58
	var foot := Vector3.DOWN * 1.18
	paint.quad(a - crest, b - crest, b + crest, a + crest, SALT)
	paint.quad(a + crest, b + crest, b + edge + foot, a + edge + foot, Color("#f8caba"))
	paint.quad(a - edge + foot, b - edge + foot, b - crest, a - crest, LAVENDER)
	if b.distance_to(a) > 8.0:
		# Chants des digues transversales et petits amas à la pelle.
		paint.quad(a - crest, a + crest, a + edge + foot, a - edge + foot, SALT)
		paint.quad(b + crest, b - crest, b - edge + foot, b + edge + foot, SALT)
		for i in 6:
			var size := 0.14 + 0.07 * sin(7.7 * i + a.x)
			var point := a.lerp(b, 0.11 + 0.143 * i) + across * (0.36 * cos(i * 2.6))
			paint.stone(point, Vector3(size * 3.3, size, size * 2.5), SALT, i)


static func _place(plot, mesh: Mesh, label: String, origin: Vector3) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = label
	piece.mesh = mesh
	piece.position = origin
	piece.extra_cull_margin = 48.0
	plot.add_child(piece)
	return piece


static func _make_cones() -> Mesh:
	var paint := Paint.new()
	for c: Vector3 in [Vector3(0, 8.3, -2), Vector3(-5, 5, 3), Vector3(5, 4, 3), Vector3(-7, 3, -3)]:
		var root := Vector3(c.x, 0, c.z)
		var low := Paint.ring(root, Vector2.ONE * c.y * 1.1, 11, c.x)
		var shoulder := Paint.ring(root + Vector3.UP * c.y * 0.26, Vector2.ONE * c.y * 0.78, 11, c.x + 0.16)
		paint.bands(low, shoulder, SALT.lerp(LAVENDER, 0.34))
		paint.cap(shoulder, c, SALT, true)
	return paint.mesh()


static func _make_island() -> Mesh:
	var paint := Paint.new()
	var base := Paint.ring(Vector3.DOWN, Vector2(26, 42), 9)
	var shelf := Paint.ring(Vector3.UP * 5.3, Vector2(17, 26), 9, 0.17)
	paint.bands(base, shelf, LAVENDER)
	paint.cap(shelf, Vector3.UP * 6.7, Color("#84a74f"), true)
	return paint.mesh()


static func _make_rakes() -> Mesh:
	var paint := Paint.new()
	for side in [-1, 1]:
		var grip := Vector3(0.86 * side, 0.22, 0.28)
		paint.tube(grip, grip + Vector3(0.85, 1.75, -1.05), 0.068, 0.052, OAK)
		paint.box(grip, Vector3(1.43, 0.16, 0.17), TIMBER)
		for tooth in 8:
			paint.box(grip + Vector3(-0.61 + 0.173 * tooth, -0.11, 0.07), Vector3(0.069, 0.21, 0.09), OAK)
	return paint.mesh()


static func _build_hut(plot, origin: Vector3) -> void:
	if not _hut:
		_hut = _make_hut()
		var timber := Paint.PAINT.duplicate() as ShaderMaterial
		timber.set_shader_parameter("pigment_fill", 0.42)
		_hut.surface_set_material(0, timber)
		_flow = _make_flow()
		var foam := Paint.new()
		for i in 12:
			var size := 0.18 + 0.079 * sin(1.7 * i)
			foam.oval(Vector3(-1.38 + 0.25 * i, -0.62, 1.52 + 0.16 * sin(i)), Vector3(0.23, size, 0.31), Color("#e6ffff"))
		_foam = foam.mesh()
	_place(plot, _hut, "Salorge", origin)
	# Le pertuis est alimenté par l'eau de la section, même instance que les bassins.
	var flow := _place(plot, _flow, "Déversoir", origin)
	flow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flow.material_override = (plot.get_parent() as MeshInstance3D).get_active_material(0)
	var foam := _place(plot, _foam, "Écume", origin)
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _make_flow() -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3(0, 0.61, 0.79))
	surface.set_uv2(Vector2(3.0, 0.0))
	surface.set_uv(Vector2.ZERO)
	var profile := [Vector2(0.32, -3.4), Vector2(0.29, 0.61), Vector2(0.11, 1.05), Vector2(-0.78, 1.58)]
	for i in 12:
		var x := -1.5 + 0.25 * i
		surface.set_color(Color(Color("#61bbc9").lerp(Color("#ccffff"), 0.36 + 0.29 * sin(i * 3.8)), 0.25))
		for j in 3:
			var a: Vector2 = profile[j]
			var b: Vector2 = profile[j + 1]
			var left := Vector3(x, a.x, a.y)
			var right := Vector3(x, b.x, b.y)
			var stride := Vector3.RIGHT * 0.25
			for p: Vector3 in [left, left + stride, right, right, left + stride, right + stride]:
				surface.add_vertex(p)
	return surface.commit()


static func _make_hut() -> Mesh:
	var paint := Paint.new()
	# Cabane sur six pieux, passerelle et terrasse au-dessus du pertuis.
	var deck := Vector3(0, 1.90, -7.7)
	for z in [-2.4, 0.0, 2.4]:
		for side in [-1, 1]:
			var foot := deck + Vector3(2.35 * side, -4.7, z)
			paint.tube(foot, foot + Vector3.UP * 4.7, 0.18, 0.16, TIMBER)
			paint.tube(foot + Vector3.UP * 1.8, deck + Vector3(-2.35 * side, 0, z), 0.11, 0.11, TIMBER)
	paint.box(deck, Vector3(6, 0.24, 6), TIMBER)
	paint.box(deck + Vector3(0, 2.23, -0.6), Vector3(5.2, 4.25, 4.3), BLUE)
	for i in 13:
		paint.box(deck + Vector3(-2.4 + 0.4 * i, 2.25, 1.57), Vector3(0.07, 4.2, 0.08), INK)
	for side in [-1, 1]:
		paint.box(deck + Vector3(2.63 * side, 2.47, -0.51), Vector3(0.15, 1.42, 1.48), SALT)
		paint.box(deck + Vector3(2.73 * side, 2.47, -0.51), Vector3(0.11, 1.19, 1.23), INK)
		var peak := deck + Vector3(0, 5.94, -0.6 + 2.17 * side)
		paint.face(peak, peak + Vector3(2.6 * side, -1.6, 0), peak + Vector3(-2.6 * side, -1.6, 0), BLUE)
		var ridge := deck + Vector3(0, 6.0, 2.0)
		var eave := ridge + Vector3(3.01 * side, -1.82, 0)
		var length := Vector3.FORWARD * 5.2
		if side < 0:
			paint.quad(ridge, eave, eave + length, ridge + length, SALT)
		else:
			paint.quad(eave, ridge, ridge + length, eave + length, SALT)
		paint.tube(eave, ridge, 0.11, 0.11, OAK)
		var post := Vector3(1.65 * side, 0, 0)
		paint.box(post + Vector3(0, -0.70, -1.7), Vector3(0.34, 2.24, 3.59), TIMBER)
		paint.box(post + Vector3.UP * 0.14, Vector3(0.39, 3.9, 0.42), TIMBER)
		paint.box(post + Vector3(0, 2.32, -2.37), Vector3(0.12, 0.12, 4.71), OAK)
		for i in 4:
			paint.box(post + Vector3(0, 1.83, -1.51 * i), Vector3(0.12, 1.15, 0.12), TIMBER)
	paint.box(deck + Vector3(-0.87, 1.69, 1.65), Vector3(1.44, 3.25, 0.13), INK)
	paint.box(deck + Vector3(1.01, 2.64, 1.65), Vector3(1.19, 1.36, 0.14), SALT)
	paint.box(deck + Vector3(1.01, 2.64, 1.76), Vector3(0.93, 1.10, 0.13), INK)
	paint.box(Vector3(0, -0.67, -3.42), Vector3(3.5, 1.99, 0.18), TIMBER)
	for i in 12:
		paint.box(Vector3(0, 1.31 + 0.05 * i, -0.15 - i * 0.40), Vector3(3.42, 0.16, 0.40), TIMBER)
	paint.box(Vector3(0, 0.68, 0), Vector3(3.04, 0.75, 0.32), OAK)
	paint.tube(Vector3(-2.03, 1.91, 0), Vector3(2.03, 1.91, 0), 0.16, 0.16, TIMBER)
	paint.tube(Vector3(0, 0.93, 0), Vector3(0, 2.86, 0), 0.078, 0.078, OAK)
	paint.tube(Vector3(-0.76, 2.86, 0), Vector3(0.76, 2.86, 0), 0.075, 0.075, TIMBER)
	return paint.mesh()
