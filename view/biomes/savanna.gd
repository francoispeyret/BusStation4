extends RefCounted
## Plateaux lointains et graminées en nappes. Les mêmes troncs en bouteille
## relient les vieux baobabs de la plaine au plant arrosé par l’Éléphant.

const Shape := preload("res://view/biomes/faceted_mesh.gd")
const Road := preload("res://arcade/road.gd")
const MODELS := ["baobab", "acacia", "termite_mound", "aloe", "savanna_grass", "savanna_butte"]
const BARK := Color("#a04736")
const LEAVES := [Color("#89922d"), Color("#b3aa32"), Color("#697e35"), Color("#d2b934")]


static func populate(plot, center := INF) -> void:
	var rng = plot.rng
	var side := -1 if plot.index % 2 == 0 else 1
	# Le lézard de la Mésa se glisse entre les termitières.
	for offset: int in [side, -side]:
		if plot.add_model("rock_lizard", 21.0, offset * (plot.ROAD + 2.9), 1.24, 0.6 * offset,
				plot.Placement.Support.GROUND, "crawl"):
			break
	for s: int in [-1, 1]:
		if plot.budget_spent():
			await plot.placement_resumed
		# La silhouette des tables mauves apparaît loin derrière les cimes.
		if posmod(plot.index + s, 3) == 1:
			plot.add_model("savanna_butte", 36.0, s * (106.0 + 29.0 * rng.next()), 0.81 + 0.21 * rng.next())
		for i in 5:
			var z: float = 14.0 + 42.0 * rng.next()
			var along: float = plot.start + z - center
			var x: float = [23.0, 39.0, 59.0, 78.0, 92.0][i] + 8.0 * rng.next()
			if s < 0 and along > -142.0 and along < 54.0 and x < 82.0:
				continue
			if s > 0 and absf(along) < 91.0 and i == 0:
				continue
			var old: bool = i == 0 and s == side and plot.index % 3 != 1
			var size: float = 1.24 if old else 0.66 + 0.42 * rng.next()
			var tree := "baobab" if old or rng.next() < 0.22 else "acacia"
			plot.add_model(tree, z, s * x, size, TAU * rng.next(), plot.Placement.Support.GROUND, "", 0.0, 1.0)
		for j in 4:
			var z: float = 6.0 + j * 16.0 + 7.0 * rng.next()
			var x: float = s * (11.0 + 4.7 * rng.next())
			var key := "termite_mound" if j % 2 == 0 else "aloe"
			plot.add_model(key, z, x, 0.88 + 0.44 * rng.next(), TAU * rng.next())
			plot.add_model("sandstone_scree", z + 2.2, x + 3.2 * s, 0.78, TAU * rng.next())
			await plot.add_patch("mesa_scrub", Vector2(z, x + 6.0 * s), Vector2(6.0, 3.2), 3, 1.25)
		for j in 16:
			if plot.budget_spent():
				await plot.placement_resumed
			for i in 4:
				var z: float = (j + 0.2 + 0.6 * rng.next()) * 4.5
				var x: float = 11.6 + (4.2 + 0.8 * i) * i + rng.next() * 1.8
				var size: float = 0.77 + 0.23 * i + 0.21 * rng.next()
				plot.add_model("savanna_grass", z, x * s, size, 0.45 * sin(0.13 * (plot.start + z)),
					plot.Placement.Support.FLOWER_BED)
		for z: float in [12.0, 48.0]:
			plot.add_model("road_reflector", z, s * (plot.ROAD + 1.10), 1.0, atan(Road.road_slope(plot.start + z)))


static func make(key: String) -> ArrayMesh:
	var m := Shape.new()
	match key:
		"baobab": _tree(m, true)
		"acacia": _tree(m, false)
		"savanna_grass": _grass(m)
		"aloe": _aloe(m)
		"termite_mound": _spires(m)
		"savanna_butte": _plateau(m)
	return m.mesh()


static func _ray(angle: float) -> Vector3:
	return Vector3(cos(angle), 0.0, sin(angle))


static func _tree(m: Shape, old: bool) -> void:
	var profile := [Vector2(-0.19, 3.53), Vector2(1.0, 3.05), Vector2(4.2, 2.95),
		Vector2(6.7, 2.39), Vector2(8.7, 1.28)] if old else [
		Vector2(-0.12, 0.68), Vector2(1.1, 0.38), Vector2(4.1, 0.28), Vector2(5.5, 0.19)]
	var lower := PackedVector3Array()
	var shoulder := Vector3.ZERO
	var bark := BARK if old else Color("#703b35")
	for i in profile.size():
		var pair: Vector2 = profile[i]
		shoulder = Vector3(0.38 * sin(i * 1.8), pair.x, 0.17 * cos(i * 2.4))
		var rim := Shape.ring(shoulder, Vector2(1.0, 0.89) * pair.y, 9, 0.16 * i)
		if i > 0:
			m.bands(lower, rim, bark.lightened(0.017 * i))
		lower = rim
	m.cap(lower, shoulder + Vector3.UP * 0.46, bark, true)
	for i in 8:
		var ray := _ray(i * 2.4)
		var trunk := shoulder - Vector3.UP * (0.95 if old else 0.52)
		var elbow := trunk + ray * (3.4 if old else 2.2) + Vector3.UP * (1.83 + sin(i * 2.8))
		var crown := elbow + _ray(i * 2.4 + 0.4) * (2.9 if old else 1.96)
		crown.y = (11.54 + 1.22 * sin(1.36 * i)) if old else 7.05 + 0.36 * sin(1.36 * i)
		if i >= 6:
			crown = shoulder + 1.7 * ray + Vector3.UP * (5.0 if old else 2.65)
		var width := 0.97 if old else 0.27
		m.tube(trunk, elbow, width, width * 0.49, bark, 6)
		m.tube(elbow, crown, width * 0.54, width * 0.29, bark, 5)
		for j in 3:
			var end := crown + _ray(j * 2.1 + i) * (1.37 if old else 0.98) + Vector3.UP * (0.61 + 0.24 * sin(i + j))
			m.tube(crown, end, width * 0.25, 0.064, bark, 4)
			var radius := Vector3(2.14, 0.92, 1.81) if old else Vector3(1.93, 0.56, 1.55)
			m.oval(end, radius, LEAVES[(i * 3 + j) % 4], 6, i + j)
	if old:
		for i in 7:
			m.stone(_ray(i * 2.41) * 3.2, Vector3(2.6, 1.4, 1.9), Color("#934839"), i)


static func _grass(m: Shape) -> void:
	for i in 29:
		var p := _ray(2.4 * i) * (1.36 * sqrt(i / 29.0))
		var height := 0.62 + 0.25 * sin(i * 2.2)
		var tip := p + Vector3(0.39 + 0.19 * cos(i * 3.0), height, 0.23 * sin(i))
		var gold := Color("#d48935").lerp(Color("#ffe174"), 0.55 + 0.43 * sin(i * 1.93))
		m.leaf(p, tip, 0.12, gold, Vector2(0, 0.24 * height))


static func _aloe(m: Shape) -> void:
	for i in 14:
		var leaf := _ray(i * 2.4) * (0.54 + 0.26 * cos(i))
		m.leaf(Vector3.ZERO, leaf + Vector3.UP * (0.53 + 0.36 * sin(i * 2.2)), 0.15,
			Color("#617537"), Vector2(0.0, 0.08))
	for i in 3:
		var base := _ray(2.1 * i) * 0.18
		var bud := base * 2.1 + Vector3.UP * (1.43 + 0.38 * sin(2 * i))
		m.tube(base, bud, 0.038, 0.027, Color("#6a7337"), 4)
		m.oval(bud, Vector3(0.13, 0.33, 0.13), Color("#ef4c19"), 5)
		m.oval(bud + Vector3.UP * 0.18, Vector3(0.09, 0.21, 0.09), Color("#ff941e"), 5)


static func _spires(m: Shape) -> void:
	for i in 7:
		var base := _ray(i * 2.4) * sqrt(i) * 0.52
		var height := 2.85 - i * 0.32 + 0.33 * sin(i * 5.0)
		var top := base + Vector3(0.05, height, 0.17)
		var red := Color("#b94c2b").darkened(i * 0.03)
		m.tube(base, top, 0.67, 0.11, red, 6)
		m.oval(top, Vector3(0.11, 0.19, 0.11), red, 5)


static func _plateau(m: Shape) -> void:
	var lower := PackedVector3Array()
	for profile: Vector3 in [Vector3(32, -0.5, 0), Vector3(19, 5, 0.25), Vector3(13, 9, 0.50),
			Vector3(11, 15, 0.75), Vector3(9, 17, 1.0)]:
		var ridge := Shape.ring(Vector3.UP * profile.y, Vector2(1.0, 0.69) * profile.x, 17)
		for i in ridge.size():
			ridge[i].x += 1.4 * sin(2.4 * i)
			ridge[i].z += 1.2 * cos(1.5 * i)
			ridge[i].y += profile.z * 0.6 * cos(4.0 * i)
		if not lower.is_empty():
			m.bands(lower, ridge, Color("#e69578").lerp(Color("#885a85"), profile.z))
		lower = ridge
	m.cap(lower, Vector3.UP * 17.4, Color("#e79376"), true)
