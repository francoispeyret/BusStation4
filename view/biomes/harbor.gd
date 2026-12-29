extends RefCounted
## Le mur suit le tracé du quai sur les deux largeurs de chaussée.
## Les grands appareils, les piles de fret et les navires sont instanciés
## par le même plan de placement que les autres décors du parcours.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const Road := preload("res://arcade/road.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const Freight := preload("res://view/biomes/harbor_freight.gd")
const MODELS := ["harbor_crane", "harbor_crane_high", "harbor_shed", "harbor_stack",
	"harbor_stack_blue", "harbor_city", "harbor_ship"] + Freight.MODELS
const QUAY := 12.0
const QUAY_Y := 0.045
const RED := Color("#d44429")
const OXIDE := Color("#8d3035")
const GOLD := Color("#ffb51f")
const STEEL := Color("#303543")
const CABIN := Color("#ffdeae")
const GLASS := Color("#267587")
const DECK := Color("#bc8d7e")
const FREIGHT := [Color("#17618a"), Color("#c95230"), Color("#ff9a34"), Color("#258487")]


static func populate(plot, center := INF) -> void:
	var start: int = plot.start
	var index: int = plot.index
	var distance := absf(start + 36.0 - center)
	var dock := Shape.new()
	var built := false
	for i in range(0, plot.CHUNK, plot.Grid.STEP):
		if plot.budget_spent():
			await plot.placement_resumed
		# La coupure exacte appartient aux deux rives, y compris si la
		# limite tombe entre deux rangées de la chaussée.
		var a := float(start + i)
		var b: float = a + plot.Grid.STEP
		var cut: float = plot.grid.cut_at(start + i)
		if cut < INF:
			if Terrain.biome_at((a + cut) * 0.5, plot.run) == "harbor":
				b = cut
			else:
				a = cut
		if Terrain.biome_at((a + b) * 0.5, plot.run) != "harbor":
			continue
		_quay(dock, plot, a, b)
		built = true
	if built:
		plot.add_mesh(dock.mesh(), "QuaiMaritime")
	# Les portiques restent du côté du terre-plein. La grue la plus proche
	# du panoramique est retirée pour détacher la coque levée sur le ciel.
	var z := 35.0 + 5.0 * sin(index * 2.4)
	if distance > 59.0 and (start + 36.0 >= center or distance > 108.0):
		var high := posmod(index, 3) == 1
		var size := 0.90 + 0.1 * cos(index * 1.3)
		var yaw := atan(Road.road_slope(start + z))
		var key := "harbor_crane_high" if high else "harbor_crane"
		if plot.add_model(key, z, -32.0, size, yaw):
			var pivot: Vector3 = plot._groups[key][0].origin
			plot.harbor_crane = Vector4(pivot.x, pivot.z, yaw, size * (32.6 if high else 26.8))
	if plot.budget_spent():
		await plot.placement_resumed
	plot.add_model("harbor_shed", 38.0, -57.0, 0.91 + 0.13 * plot.rng.next())
	plot.add_model("harbor_city", 36.0, -104.0, 0.82 + 0.32 * plot.rng.next())
	await _deliveries(plot)
	for i in 6:
		var local: float = 6.5 + 11.6 * i
		var x := 14.0 + 3.8 * sin(i * 2.13 + index)
		if distance < 96.0:
			x += 10.0
		var key := "harbor_stack_blue" if posmod(index + i, 3) else "harbor_stack"
		plot.add_model(key, local, -x, 0.94, atan(Road.road_slope(start + local)))
		if i % 2 == 0:
			plot.add_model("harbor_stack", local, -43.0, 1.08)
		if plot.budget_spent():
			await plot.placement_resumed
	# Le remorqueur et ses sillages appartiennent exclusivement à la rencontre.
	if distance > 123.0 and posmod(index, 4) == 2:
		plot.add_model("harbor_ship", 36.0, 59.0, 1.0, -0.29, plot.Placement.Support.WATER)
	if distance > 79.0:
		for i in 3:
			var local := 11.0 + i * 22.0
			plot.add_model("gull", local, 21.0 + 5.1 * i, 1.17, 0.0, plot.Placement.Support.AIR,
				"glide", 8.6 + 2.1 * sin(index + i))


## Réserver les aires de livraison avant les rangées de conteneurs. Une des
## deux palettes accompagne un camion, avec le chargement côté hayon.
static func _deliveries(plot) -> void:
	var rng = plot.rng
	var parking: int = rng.variant(2)
	for i in 2:
		if plot.budget_spent():
			await plot.placement_resumed
		var local: float = 13.0 + 37.0 * i + 8.0 * rng.next()
		var yaw := atan(Road.road_slope(plot.start + local))
		if i == parking:
			var truck := "harbor_truck_blue" if rng.variant(2) else "harbor_truck"
			var reverse: bool = rng.next() < 0.4
			plot.add_model(truck, local, -13.2, 1.0, yaw + (PI if reverse else 0.0))
			local += -6.1 if reverse else 6.1
		plot.add_model("harbor_cartons", local, -12.0, 1.0, yaw + 0.34 * (rng.next() - 0.5))
		var crew: int = rng.variant(Freight.WORKERS.size())
		plot.add_model(Freight.WORKERS[crew], local - 2.0, -10.5, 1.0, yaw + 2.55)
		plot.add_model(Freight.WORKERS[(crew + 1) % Freight.WORKERS.size()], local + 2.1, -11.7, 1.02, yaw + 0.25)


## Le reflet des portiques absents ou hors champ disparaît avec leur tronçon.
static func publish(chunks: Dictionary, paint: ShaderMaterial) -> void:
	var cranes := PackedVector4Array()
	for index: int in chunks:
		var section = chunks[index]
		var crane: Vector4 = section.population.harbor_crane
		if crane.w <= 0.0:
			continue
		crane.y += section.position.z
		if absf(crane.y) < 198.0 and cranes.size() < 5:
			cranes.append(crane)
	paint.set_shader_parameter(&"harbor_count", cranes.size())
	if not cranes.is_empty():
		cranes.resize(5)
		paint.set_shader_parameter(&"harbor_cranes", cranes)


static func _quay(m: Shape, plot, a: float, b: float) -> void:
	var z := 0.5 * (a + b)
	var lap := Terrain.lap_at(z)
	var stop := absf(Road.stop_z(lap) - z) < 10.0
	var toll: bool = plot.run.route.toll_clearway_at(z)
	var shift: float = plot.road_expansion
	var near := Vector3(plot.Grid.center_at(a) + shift, 0.0, plot.start - a)
	var far := Vector3(plot.Grid.center_at(b) + shift, 0.0, plot.start - b)
	var inner := Road.DRIVABLE_HALF_WIDTH
	var outer := QUAY + 0.35
	var y := QUAY_Y if not toll else -0.04
	var p := near + Vector3(inner, y, 0.0)
	var q := near + Vector3(outer, y, 0.0)
	var r := far + Vector3(outer, y, 0.0)
	var s := far + Vector3(inner, y, 0.0)
	var stone := DECK.lightened(0.06 * (1.0 + sin(a)))
	m.quad(p, s, r, q, stone)
	m.quad(q, r, r - Vector3.UP * 3.1, q - Vector3.UP * 3.1, stone.darkened(0.26))
	m.quad(p, q, q - Vector3.UP * 0.16, p - Vector3.UP * 0.16, stone.darkened(0.30))
	m.quad(p, p - Vector3.UP * 0.16, s - Vector3.UP * 0.16, s, stone.darkened(0.18))
	if toll or stop or b - a < 1.0:
		return
	var edge := Vector3.LEFT * 0.66
	var top := Vector3.UP * 0.17
	m.quad(q + edge, q + edge + top, r + edge + top, r + edge, stone.darkened(0.24))
	m.quad(q + edge + top, r + edge + top, r + top, q + top, stone.lightened(0.27))
	m.quad(q + top, r + top, r, q, stone)
	m.quad(q, q + edge, q + edge + top, q + top, stone.darkened(0.20))
	var phase := posmod(floori(a / 4.0), 4)
	if phase == 1 and absf(z - Road.z_for_lap(lap + 1)) > 6.0 and z - Road.z_for_lap(lap) > 6.0:
		_bollard(m, q.lerp(r, 0.5) + Vector3(-1.32, 0, 0), atan(Road.road_slope(z)))
	if phase == 3:
		m.box(q.lerp(r, 0.5) + Vector3(0.09, -1.02, 0), Vector3(0.32, 1.96, 0.71), STEEL, -atan(Road.road_slope(z)))
		# À mi-distance entre les bollards, les pieds sur le quai surélevé.
		if plot.rng.next() < 0.48:
			var worker: String = Freight.WORKERS[plot.rng.variant(Freight.WORKERS.size())]
			plot.add_model(worker, z - plot.start, 10.46, 1.0, atan(Road.road_slope(z)) + 0.64,
				plot.Placement.Support.DECK, "", QUAY_Y)


static func _bollard(m: Shape, p: Vector3, yaw: float) -> void:
	m.box(p + Vector3.UP * 0.08, Vector3(1.17, 0.16, 1.17), GOLD.darkened(0.11), -yaw)
	for i in 4:
		var bolt := Vector3.RIGHT.rotated(Vector3.UP, PI * 0.25 + i * PI * 0.5 - yaw) * 0.63
		m.box(p + bolt + Vector3.UP * 0.17, Vector3(0.11, 0.09, 0.11), STEEL, -yaw)
	m.tube(p + Vector3.UP * 0.15, p + Vector3.UP * 0.94, 0.35, 0.31, GOLD, 7)
	m.tube(p + Vector3.UP * 0.92, p + Vector3.UP * 1.22, 0.55, 0.51, GOLD.lightened(0.11), 8)


static func make(key: String) -> ArrayMesh:
	var m := Shape.new()
	match key:
		"harbor_crane", "harbor_crane_high": _crane(m, key == "harbor_crane_high")
		"harbor_shed": _shed(m)
		"harbor_stack", "harbor_stack_blue": _stack(m, key == "harbor_stack_blue")
		"harbor_city": _skyline(m)
		"harbor_ship": _ship(m)
		_: return Freight.make(key)
	return m.mesh()


static func _beam(m: Shape, a: Vector3, b: Vector3, width: float, color: Color) -> void:
	# La section carrée reste lisible sur les poutres du treillis.
	m.tube(a, b, width, width, color, 4)


static func _crane(m: Shape, high: bool) -> void:
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			var foot := Vector3(5.1 * x, 0, 4.3 * z)
			m.box(foot + Vector3.UP * 0.79, Vector3(2.4, 1.58, 2.7), GOLD.darkened(0.20))
			m.box(foot + Vector3.UP * 0.27, Vector3(2.56, 0.54, 2.84), STEEL)
			_beam(m, foot + Vector3.UP * 1.0, Vector3(3.0 * x, 10.8, 2.7 * z), 1.25, RED)
	m.box(Vector3(0, 11, 0), Vector3(9.8, 2.2, 8.0), OXIDE)
	m.tube(Vector3.UP * 12.0, Vector3.UP * 13.2, 3.7, 3.4, STEEL, 10)
	m.box(Vector3(-1, 13.5, 0), Vector3(13.5, 0.83, 7.5), RED)
	m.box(Vector3(-5.3, 15.9, 0), Vector3(4.4, 4.0, 5.6), OXIDE)
	m.box(Vector3(3.9, 15.64, 1.63), Vector3(3.35, 3.6, 3.64), CABIN)
	m.box(Vector3(3.9, 17.54, 1.63), Vector3(3.77, 0.35, 4.06), RED)
	for i in 3:
		m.box(Vector3(5.59, 16.03, 0.51 + 1.12 * i), Vector3(0.06, 1.95, 0.96), GLASS)
		m.box(Vector3(2.9 + i, 16.03, 3.47), Vector3(0.87, 1.95, 0.05), GLASS)
	# Passerelle, rambardes et deux flasques du mât.
	for side: int in [-1, 1]:
		m.box(Vector3(-2.2, 13.51, side * 4.3), Vector3(10.0, 0.27, 1.2), STEEL)
		for y: float in [14.2, 14.82]:
			m.box(Vector3(-2.2, y, side * 4.86), Vector3(10.0, 0.085, 0.09), GOLD)
		for i in 6:
			m.box(Vector3(-7.15 + i * 1.98, 14.17, side * 4.86), Vector3(0.11, 1.35, 0.11), GOLD)
		var summit := Vector3(-2.7, 23.2, side * 1.91)
		for x: float in [-6.0, 0.5]:
			_beam(m, Vector3(x, 14.0, side * 2.38), summit, 0.37, RED)
		m.tube(summit - Vector3.BACK * 0.38, summit + Vector3.BACK * 0.38, 0.56, 0.56, OXIDE, 8)
	var hinge := Vector3(1.12, 14.9, -1.06)
	var pulley := Vector3(14.8, 32.6, -1.06) if high else Vector3(20.3, 26.8, -1.06)
	var normal := (pulley - hinge).normalized().cross(Vector3.BACK) * 0.91
	for side: int in [-1, 1]:
		var delta := Vector3.BACK * side * 0.92
		_beam(m, hinge + delta + normal, pulley + delta + normal * 0.36, 0.32, RED)
		_beam(m, hinge + delta - normal, pulley + delta - normal * 0.36, 0.32, RED)
		var previous := hinge + delta + normal
		for i in range(1, 11):
			var t := i * 0.1
			var turn := -1.0 if i % 2 else 1.0
			var joint := hinge.lerp(pulley, t) + delta + normal * turn * (1.0 - 0.64 * t)
			_beam(m, previous, joint, 0.20, OXIDE)
			previous = joint
		m.tube(Vector3(-2.7, 23.2, side * 1.91), pulley + delta, 0.072, 0.067, STEEL, 5)
	m.box(pulley, Vector3(2.11, 1.11, 2.6), RED)
	var hook := pulley - Vector3.UP * (9.6 if high else 6.7)
	for i in 3:
		var delta := Vector3.RIGHT * (i - 1) * 0.47
		m.tube(pulley + delta, hook + delta, 0.062, 0.062, STEEL, 4)
	m.box(hook, Vector3(1.54, 1.56, 1.20), GOLD)
	m.tube(hook - Vector3.BACK * 0.69, hook + Vector3.BACK * 0.69, 0.33, 0.33, OXIDE, 8)
	var link := hook + Vector3.DOWN * 0.71
	for i in 10:
		var angle := 0.31 + i * 0.54
		var point := hook + Vector3(0.57 * sin(angle), -1.86 + 0.68 * cos(angle), 0.0)
		m.tube(link, point, 0.14, 0.14, STEEL, 5)
		link = point
	_flag(m, Vector3(-2.7, 23.18, 1.91))


static func _flag(m: Shape, start: Vector3) -> void:
	var tip := start + Vector3.UP * 2.9
	m.tube(start, tip, 0.09, 0.06, STEEL, 5)
	m.lamp_box(tip, Vector3(0.29, 0.31, 0.29), RED)
	var a := tip - Vector3.UP * 0.28
	var b := a - Vector3.UP
	for i in 5:
		var c := a + Vector3(0.51, -0.03, 0.14 * cos(i * 1.24))
		var d := c - Vector3.UP * (0.95 - 0.14 * i)
		var sway := 0.1 * i
		var color := CABIN if i == 2 else RED
		m.face(a, c, d, color, Vector3(sway, sway + 0.1, sway + 0.1))
		m.face(a, d, b, color, Vector3(sway, sway + 0.1, sway))
		a = c
		b = d


static func _shed(m: Shape) -> void:
	var wall := Color("#ce8e62")
	var roof := Color("#784858")
	m.box(Vector3(0, 3.65, 0), Vector3(15, 7.30, 30), wall)
	for side: int in [-1, 1]:
		var apex := Vector3(0, 10.1, side * 15.0)
		m.face(apex, Vector3(-7.5, 7.3, side * 15.0), Vector3(7.5, 7.3, side * 15.0), wall)
		var a := Vector3(side * 7.9, 7.17, -15.6)
		var b := Vector3(0, 10.17, -15.6)
		var depth := Vector3.BACK * 31.2
		m.quad(a, b, b + depth, a + depth, roof)
	for i in 4:
		var z := -11.25 + 7.5 * i
		m.box(Vector3(7.51, 2.45, z), Vector3(0.13, 4.9, 6.03), STEEL)
		m.box(Vector3(7.61, 6.10, z), Vector3(0.16, 1.24, 6.23), GLASS)
		for j in 5:
			m.box(Vector3(7.63, 0.6 + j * 0.86, z), Vector3(0.14, 0.13, 6.03), Color("#574850"))
			m.box(Vector3(7.73, 6.10, z - 2.2 + j * 1.1), Vector3(0.10, 1.27, 0.13), wall)
		m.box(Vector3(8.06, 5.19, z), Vector3(1.43, 0.16, 6.42), roof)
		m.lamp_box(Vector3(8.55, 5.03, z), Vector3(0.15, 0.16, 1.35), CABIN)


static func _stack(m: Shape, blue: bool) -> void:
	for i in 2:
		var base := Vector3(0, 0, 1.42 if i == 0 else -1.42)
		_container(m, base, 0 if blue else 1, true)
		if i == 1 or not blue:
			_container(m, base + Vector3.UP * 2.65, 3 if blue else i + 1, true)


# Longueur de 6 m sur X et interverrouillage d’un étage sur l’autre.
# Sur le cargo, seules les nervures des deux extrémités restent visibles.
static func _container(m: Shape, p: Vector3, index: int, detailed: bool) -> void:
	var color: Color = FREIGHT[index % FREIGHT.size()]
	m.box(p + Vector3.UP * 1.32, Vector3(6.0, 2.64, 2.64), color)
	for side: int in [-1, 1]:
		m.box(p + Vector3(side * 3.01, 1.32, 0), Vector3(0.09, 2.64, 0.09), color.darkened(0.35))
		if detailed:
			for i in 11:
				m.box(p + Vector3(-2.87 + i * 0.574, 1.32, side * 1.33), Vector3(0.135, 2.58, 0.13), color.lightened(0.11))
			for z: float in [-0.88, 0.88]:
				m.box(p + Vector3(side * 3.04, 1.32, z), Vector3(0.08, 2.48, 0.08), STEEL)


static func _ship(m: Shape) -> void:
	# La ligne de flottaison du cargo est le zéro local. La proue évasée
	# et l’antifouling rouge restent visibles en lumière rasante.
	var lower := PackedVector3Array()
	var blue := Color("#204b74")
	for step: Vector3 in [Vector3(0.85, -2.13, 0.63), Vector3(0.98, 0.74, 0.95),
			Vector3(1.0, 3.66, 1.0), Vector3(1.01, 4.07, 1.0)]:
		var rim := PackedVector3Array()
		for q: Vector2 in [Vector2(-24, -4.1), Vector2(-20, -6.0), Vector2(14, -6),
				Vector2(21, -4.18), Vector2(26.0, -0.84), Vector2(26.0, 0.84),
				Vector2(21, 4.18), Vector2(14, 6), Vector2(-20, 6), Vector2(-24, 4.1)]:
			var sheer := smoothstep(13.0, 26.0, q.x) * maxf(0.0, 0.31 * step.y)
			rim.append(Vector3(q.x * step.x, step.y + sheer, q.y * step.z))
		if not lower.is_empty():
			m.bands(lower, rim, OXIDE if step.y < 1.0 else (blue if step.y < 4.0 else blue.lightened(0.19)))
		lower = rim
	m.cap(lower, Vector3.UP * 4.07, STEEL, true)
	for i in 4:
		for j in 3:
			var p := Vector3(-8.9 + 6.24 * i, 4.07, -2.78 + j * 2.78)
			_container(m, p, i + j, false)
			if i in [1, 2]:
				_container(m, p + Vector3.UP * 2.65, i + 2 * j, false)
	var white := Color("#f0e2c6")
	m.box(Vector3(-16.43, 7.34, 0), Vector3(7.8, 6.54, 7.26), white)
	m.box(Vector3(-15.9, 11.31, 0), Vector3(8.64, 1.84, 9.0), white)
	m.box(Vector3(-15.9, 12.35, 0), Vector3(9.27, 0.28, 9.46), RED)
	for side: int in [-1, 1]:
		for i in 6:
			m.box(Vector3(-19.42 + i * 1.40, 11.44, side * 4.51), Vector3(1.14, 0.98, 0.08), GLASS)
			m.box(Vector3(-19.42 + i * 1.19, 8.44, side * 3.65), Vector3(0.55, 0.58, 0.08), STEEL)
		m.lamp_box(Vector3(-11.44, 12.56, side * 4.53), Vector3.ONE * 0.33, RED if side == 1 else Color("#5dc797"))
	for i in 6:
		m.box(Vector3(-11.56, 11.44, -3.64 + i * 1.44), Vector3(0.08, 0.98, 1.14), GLASS)
	m.box(Vector3(-21.3, 7.0, 0), Vector3(1.6, 5.9, 3.4), RED)
	m.box(Vector3(-21.3, 10.2, 0), Vector3(1.66, 0.68, 3.5), STEEL)
	for foot: Vector3 in [Vector3(-15.9, 12.45, 0), Vector3(20.0, 4.66, 0)]:
		m.tube(foot, foot + Vector3.UP * 5.27, 0.19, 0.09, white, 6)
		m.lamp_box(foot + Vector3.UP * 5.32, Vector3.ONE * 0.28, CABIN)
		m.box(foot + Vector3.UP * 3.5, Vector3(0.16, 0.19, 2.88), white)


static func _skyline(m: Shape) -> void:
	var blue := Color("#414a69")
	var base := Shape.ring(Vector3.DOWN * 1.9, Vector2(30, 30), 12)
	var ridge := Shape.ring(Vector3.UP * 9.0, Vector2(14.5, 16.0), 12, 0.28)
	m.bands(base, ridge, blue)
	m.cap(ridge, Vector3.UP * 10.0, blue, true)
	for i in 14:
		var h := 4.8 + 4.2 * (1.0 + sin(1.9 * i))
		var p := Vector3(7.3 * cos(2.4 * i), 8.1 + 0.5 * h, i * 2.0 - 13.0)
		m.box(p, Vector3(3.35, h, 3.1), blue.lightened(0.08 * (i % 3)))
