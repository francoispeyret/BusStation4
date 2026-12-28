extends RefCounted
## Faune et végétation des collines, forêts, zones arides et plateaux enneigés.

const Plot := preload("res://view/biomes/scenery_plot.gd")
const Placement := Plot.Placement
const Road := Plot.Road
const Terrain := Plot.Terrain
const ROAD := Plot.ROAD
const CHUNK := Plot.CHUNK
const Models := Plot.Models

static func hills(plot: Plot) -> void:
	var index := plot.index
	var start := plot.start
	var rng := plot.rng
	var side := -1.0 if index % 2 else 1.0
	# L’instanciation du troupeau et la déformation du muret peuvent chacune
	# épuiser le budget d’une image avant même le premier arbre.
	for i in 4:
		if plot.budget_spent():
			await plot.placement_resumed
		plot.add_model("ewe", 16.0 + 4.3 * i + rng.next() * 1.4, side * (13.7 + 3.1 * rng.next()),
			0.76 + 0.38 * rng.next(), rng.next() * TAU, Placement.Support.GROUND, "graze")
	plot.add_model("hay_bales", 38.0 + rng.next() * 13, -side * (14.3 + rng.next() * 6), 1.07, 0.46 * side)
	if posmod(index, 2) == 1:
		plot.add_model("swallow", 42.0, side * 16.5, 1.35, 0.0, Placement.Support.AIR, "dart", 3.7)
	if plot.budget_spent():
		await plot.placement_resumed
	var wall_start := 6.7 + 1.3 * sin(index * 2.4)
	plot.add_field_wall(wall_start, wall_start + Models.WALL_LENGTH, -side * (ROAD + 2.3))
	if plot.budget_spent():
		await plot.placement_resumed
	if posmod(index, 3) == 1:
		plot.add_model("farm_barn", 48.0, -side * 13.42, 0.93, -side * 0.54, Placement.Support.FOUNDATION)
	elif posmod(index, 3) == 2:
		plot.add_model("windmill", 37.0, side * 16.8, 1.17, side * 0.46)
	# Les haies et les clôtures marquent les limites de parcelle.
	for z: float in [8.2, 20.0, 52.3, 64.0]:
		if plot.budget_spent():
			await plot.placement_resumed
		var yaw := atan(Road.road_slope(start + z))
		plot.add_model("paddock", z, side * (ROAD + 2.98), 1.0, yaw)
	for s: int in [-1, 1]:
		if plot.budget_spent():
			await plot.placement_resumed
		var z := 22.0 + 14.0 * sin(index * 2.4 + s)
		plot.add_model("oak", z, s * (ROAD + 10.77), 0.92 + 0.17 * cos(index + s), s * 0.11)
		var hedge := 48.0 + 6.7 * cos(index - s)
		plot.add_model("cypresses", hedge, s * (33.0 + 5.0 * sin(index + s)), 1.0, 0.68 * s)
	for i in 29:
		if plot.budget_spent():
			await plot.placement_resumed
		var s := -1 if i % 2 else 1
		var z := 3.8 + rng.next() * 64.4
		var gap := 5.2 + rng.next() * 7.5 if i < 10 else 13 + rng.next() * 35.0
		var kind := rng.variant()
		if kind == 1 and posmod(index + i, 3) != 0:
			kind = 0 if i % 2 else 3
		var key := "tree%d" % kind
		plot.add_model(key, z, s * (ROAD + gap), 3.5 + rng.next() * 5.5, TAU * rng.next(), Placement.Support.GROUND, "", 0.0, 0.25)
	for s: int in [-1, 1]:
		for i in 6:
			if plot.budget_spent():
				await plot.placement_resumed
			var z := 5.9 + i * 11.6 + 2.0 * sin(index + 1.8 * i)
			var offset := ROAD + 3.9 + 1.8 * cos(2.4 * i + index + s)
			plot.add_model("wild_rose", z, s * offset, 0.82 + 0.26 * cos(z), 1.4 * i)
	for i in 8:
		var x := (ROAD + 2.0 + rng.next() * 12.0) * (side if i % 3 else -side)
		var z := 5.0 + i * 8.6
		await plot.add_patch("meadow_wheat" if i % 3 == 1 else "meadow_bloom", Vector2(z, x), Vector2(5.3, 3.2), 8, 1.23)
	for s: int in [-1, 1]:
		for i in 3:
			await plot.add_patch("meadow_bloom", Vector2(9.0 + i * 24.5, s * (ROAD + 2.74)), Vector2(6.6, 1.24), 6, 1.12)
	for z in [4, 28, 52]:
		for s in [-1, 1]:
			if plot.budget_spent():
				await plot.placement_resumed
			plot.add_model("road_reflector", z, s * (ROAD + 0.99), 1.0, atan(Road.road_slope(start + z)))

## Le sous-bois et les bouquets suivent les plaques de neige, sans décaler
## les tirages des autres arbres ni déplacer leurs points d'appui.
static func _woodland(plot: Plot, x: float, local: float, native: String, neighbor: String) -> String:
	var transition := plot.grid.transition
	if transition and transition.connects("forest") and transition.connects("snow"):
		var z := plot.start + local
		var blend := transition.blend(x, z)
		var chance := blend if z < transition.marker else 1.0 - blend
		var sample := Plot.Grid.sample(roundi(x), floori(z), 31)
		if sample < chance:
			return neighbor
	return native

static func forest(plot: Plot) -> void:
	var index := plot.index
	var start := plot.start
	var rng := plot.rng
	var side := 1 if index % 2 else -1
	plot.add_model("stag", 24.0 + rng.next() * 20.0, side * (ROAD + 4.1 + rng.next() * 3.1),
		1.05, side * 0.81, Placement.Support.GROUND, "graze")
	if index % 3 == 0:
		plot.add_model("stag", 48, side * (ROAD + 7.1), 0.72, side * 1.1, Placement.Support.GROUND, "graze")
	plot.add_model("forest_log", 32.5, -side * (ROAD + 3.9), 1.30, side * 0.81, Placement.Support.GROUND, "", 0.0, 0.78)
	# Le centre de la trouée est aussi celui de la lumière projetée au sol.
	var clearing_side := -1 if posmod(index, 4) < 2 else 1
	var center := 0.52 * CHUNK
	for s: int in [-1, 1]:
		var open := s == clearing_side
		# Deux rideaux irréguliers. Le second se retire pour révéler le versant.
		for i in 6:
			if plot.budget_spent():
				await plot.placement_resumed
			var z := 6.4 + 11.8 * i + rng.next() * 2.2
			var x := ROAD + 5.43 + 1.38 * rng.next()
			if absf(z - center) < (12.0 if open else 6.2):
				continue
			var cedar := "cedar%d" % rng.variant()
			var scale_tree := 0.89 + 0.20 * rng.next()
			plot.add_model(cedar, z, s * x, scale_tree, 0.18 * sin(z + index), Placement.Support.GROUND, "", 0.0, 0.82)
		for row in 3:
			if plot.budget_spent():
				await plot.placement_resumed
			for i in 5:
				var z := 7.6 + i * 14.1 + rng.next() * 2.9
				var x := 24.9 + row * 13.4 + 2.3 * sin(z * 0.31 + index)
				var opening := open and absf(z - center) < 13.0 + row * 2.2
				var size := (0.63 if opening else 0.94) + rng.next() * 0.18 + 0.057 * row
				var key := "pine_copse" if rng.next() < 0.5 else "fir_copse"
				plot.add_model(_woodland(plot, s * x, z, key, "frost_copse"), z, s * x, size, PI * 0.5 * rng.variant(4))
		# Épicéas isolés entre les groupes, puis blocs de mousse et digitales.
		for i in 14:
			if i % 7 == 0 and plot.budget_spent():
				await plot.placement_resumed
			var z := 4.5 + rng.next() * 63.0
			var x := 13.1 + rng.next() * 20.0
			var h := 4.6 + 6.3 * rng.next()
			plot.add_model("fir%d" % rng.variant(), z, s * x, h, TAU * rng.next(), Placement.Support.GROUND, "", 0.0, 0.24)
		# Prolonger la lisière au ras de la bande roulable, avec des interruptions.
		for z: float in [4.1, 17.0, 22.8, 29.0, 35.1, 41.5, 53.0, 59.4, 65.5]:
			if plot.budget_spent():
				await plot.placement_resumed
			var size := 0.89 + 0.18 * cos(1.36 * z + index + s)
			var flowers := sin(z + 1.46 * index + s) > -0.15
			plot.add_model("buttercups" if flowers else "sedge", z, s * (ROAD + 1.17), size, atan(Road.road_slope(start + z)))
		for i in 10:
			var z := 3.8 + i * 7.1 + 2.3 * sin(i * 3.1 + index + s)
			var key := "moss_bank" if (index + i) % 3 == 0 else "foxglove"
			plot.add_model(key, z, s * (ROAD + 2.13), 1.24, 0.13 * sin(z))
		for i in 4:
			var z := 8.5 + 17.8 * i + 2.4 * sin(1.7 * index + 2.3 * i + s)
			plot.add_model("bilberry", z - 4.4, s * (ROAD + 3.2 + cos(index + i)), 1.15, 1.3 * i)
			await plot.add_patch("heather", Vector2(z, s * (ROAD + 2.1)), Vector2(5.0, 0.96), 5, 1.50)
		for i in 5:
			var root := Vector2(8.7 + i * 13.7, s * (ROAD + 2.7 + rng.next() * 4.4))
			var plants := _woodland(plot, root.y, root.x, "fern_bank", "snow_grass")
			await plot.add_patch(plants, root, Vector2(4.9, 2.75), 6, 1.86)
			await plot.add_patch("mushroom_ring" if i % 2 == 0 else "heather", root + Vector2(3.1, s * 0.75), Vector2(3.2, 2.5), 4, 1.5)

static func mesa(plot: Plot) -> void:
	var index := plot.index
	var rng := plot.rng
	var side := 1 if index % 2 else -1
	var lizard_z := 23.8 + rng.next() * 9.0
	if not plot.add_model("rock_lizard", lizard_z, side * (ROAD + 2.65), 1.22, 0.49 * side, Placement.Support.GROUND, "crawl"):
		plot.add_model("rock_lizard", lizard_z + 9.7, -side * (ROAD + 2.65), 1.22, -0.49 * side, Placement.Support.GROUND, "crawl")
	plot.add_model("condor", 43.5, -side * 22.0, 1.07, 0, Placement.Support.AIR, "soar", 7.6)
	for s: int in [-1, 1]:
		if posmod(index + s, 3) != 0:
			var sentinel := 34.0 + 18.0 * sin(index * 2.47 + s)
			plot.add_model("mesa_mushroom", sentinel, s * (26.0 + 4.2 * cos(2.2 * index + s)),
				1.07 + 0.36 * sin(index + 1.7 * s), s * 1.46)
		var z := CHUNK * (0.28 + rng.next() * 0.38)
		plot.add_model("sandstoneButte%d" % rng.variant(), z, s * (48 + rng.next() * 10), 1.13 + rng.next() * 0.26)
		for i in 3:
			var local := 12.4 + i * 21.6 + rng.next() * 3.4
			var offset := s * (ROAD + 4.1 + rng.next() * 13.5)
			var hoodoo := "mesa_hoodoo" if posmod(index + i + int(s > 0), 2) else "mesa_hoodoo_alt"
			plot.add_model(hoodoo, local, offset + 6.0 * s, 0.69 + 0.44 * rng.next(), rng.next() * TAU)
			plot.add_model("cactus%d" % rng.variant(), local - 4.3, offset, 0.76 + rng.next() * 0.46, 1.3 * rng.next())
			plot.add_model("cactus%d" % posmod(i + index + s, 3), local + 1.5, s * (ROAD + 3.45 + 0.68 * sin(local)), 0.83, 0.24 * s)
			await plot.add_patch("mesa_scrub", Vector2(local, offset - 2.0 * s), Vector2(5.1, 3.3), 5, 1.26)
			await plot.add_patch("sandstone_scree", Vector2(local + 5.7, offset + 3.3 * s), Vector2(4.3, 3.3), 3, 1.25)

static func desert(plot: Plot) -> void:
	var index := plot.index
	var start := plot.start
	var rng := plot.rng
	var side := -1 if index % 2 else 1
	# Les arches bordent l'oasis, loin des vestiges et des animaux.
	if posmod(index, 3) != 0:
		plot.add_model("wind_arch", 34.0, side * 48.0, 0.91 + 0.19 * cos(index), 0.93 * side)
	var oasis_planted := false
	# Avant les palmiers isolés, un îlot de trois couronnes près de la rive.
	for s: int in [-1, 1]:
		for z: float in [12.4, 28.6, 44.6, 60.7]:
			var x := 18.3 + 0.95 * cos(z + index)
			var ring := Terrain.oasis(s * x, start + z)
			if ring > 1.82 and ring < 6.6:
				plot.add_model("oasis_cluster", z, s * x, 0.93, 0.12 * s)
	for i in 8:
		var z := 4.1 + 8.4 * i
		for s: int in [-1, 1]:
			for x: float in [15.9, 20.7, 29.7, 34.8, 39.9, 46.3]:
				var ring := Terrain.oasis(s * x, start + z)
				if ring > 1.56 and ring < 2.85:
					if plot.add_model("oasis_palm", z, s * x, 0.82 + rng.next() * 0.29, rng.next() * TAU, Placement.Support.GROUND, "", 0.0, 0.31):
						oasis_planted = true
					await plot.add_patch("oasis_reeds", Vector2(z + 1.6, s * x), Vector2(3.7, 2.1), 4, 1.16)
	if posmod(index, 4) == 1:
		plot.add_model("pyramid0", 39.5, -side * 38.0, 1.05)
	if posmod(index, 3) != 0:
		if not plot.add_model("desert_ruin", 29.0, side * (15.8 + rng.next() * 3.7), 1.01, 0.42 * side, Placement.Support.FOUNDATION):
			plot.add_model("desert_ruin", 29.0, -side * 12.95, 1.01, -0.32 * side, Placement.Support.FOUNDATION)
	if posmod(index, 3) == 0:
		plot.add_model("dromedary", 38.5, side * 13.9, 1.04, 0.04, Placement.Support.GROUND, "desert_walk")
		plot.add_model("dromedary", 49.0, side * 16.0, 0.77, -0.36, Placement.Support.GROUND, "desert_walk")
	else:
		plot.add_model("fennec", 42.5, -side * (ROAD + 3.28), 1.28, 0.02, Placement.Support.GROUND, "prowl")
	plot.add_model("desert_jars", 18.1, side * 12.05, 1.04, side * 0.59)
	for s: int in [-1, 1]:
		for i in 3:
			var center := Vector2(8.5 + 22.8 * i + 2.7 * s, s * (ROAD + 3.3))
			await plot.add_patch("dune_grass", center, Vector2(5.7, 1.62), 4, 1.17)
	for i in (5 if oasis_planted else 4):
		var z := 5.9 + i * 13 + rng.next() * 4.7
		var offset := (ROAD + 2.4 + rng.next() * 9.1) * (side if i % 2 == 0 else -side)
		await plot.add_patch("dune_grass", Vector2(z, offset), Vector2(4.2, 2.6), 4, 1.07)
		if i % 2 == 0:
			plot.add_model("sandstone_scree", z + 2.3, offset + side * 8.1, 1.13, 1.71 * i)

static func snow(plot: Plot) -> void:
	var index := plot.index
	var rng := plot.rng
	var side := 1 if index % 2 == 0 else -1
	if posmod(index, 3) != 1:
		var cabin := "snowChalet%d" % rng.variant()
		if not plot.add_model(cabin, 43.8, side * (ROAD + 6.48), 0.98, side * 0.19, Placement.Support.FOUNDATION):
			plot.add_model(cabin, 50.7, -side * (ROAD + 5.45), 0.94, -side * 0.12, Placement.Support.FOUNDATION)
		plot.add_model("snow_rack", 51.3, side * (ROAD + 3.05), 1.12, -side * 0.60, Placement.Support.FOUNDATION)
	if index % 2 == 0:
		plot.add_model("snow_bunny", 31.7, side * (ROAD + 2.86), 1.12, side * 0.57)
	for i in 2:
		plot.add_model("snow_hare", 19.7 + i * 8.5, -side * (ROAD + 3.2 + i * 1.3), 1.23 - 0.14 * i, 0.0, Placement.Support.GROUND, "hop")
	if index % 2 == 0:
		plot.add_model("skier%d" % posmod(index + rng.variant(), 3), 44.3, -side * (ROAD + 6.38), 1.0, 0.0, Placement.Support.GROUND, "ski")
	for s: int in [-1, 1]:
		# Bouquets sur la pente, interrompus par des combes dégagées.
		for i in 5:
			var z := 8.6 + i * 13.9
			if posmod(i + index * 2 + s, 5) <= 1:
				continue
			var x := s * (34.0 + 5.2 * sin(index + i * 2.4))
			plot.add_model(_woodland(plot, x, z, "frost_copse", "fir_copse"), z, x, 0.85 + 0.19 * cos(z))
		for i in 4:
			var z := 13.0 + i * 15.7 + 2.6 * cos(1.69 * (index + i) + s)
			var offset := s * (ROAD + 4.76 + 0.85 * cos(i + index))
			var fir := "frost_fir" if posmod(i + index + s, 3) else "snowSpruce%d" % posmod(i + index, 3)
			plot.add_model(fir, z, offset, 0.91 + 0.16 * sin(z), 1.58 * i, Placement.Support.GROUND, "", 0.0, 0.24)
		for i in 7:
			if plot.budget_spent():
				await plot.placement_resumed
			var z := (i + 0.24 + rng.next() * 0.55) * CHUNK / 7
			var offset := s * (ROAD + 5.5 + rng.next() * (21.5 if i % 2 else 12.5))
			var size := 0.78 + rng.next() * 0.72
			plot.add_model("snowSpruce%d" % rng.variant(), z, offset, size, rng.next() * TAU, Placement.Support.GROUND, "", 0.0, 0.30)
		for i in 2:
			plot.add_model("snowPole0", i * CHUNK * 0.5 + 7.0, s * (ROAD + 1.49))
		for i in 4:
			var center := Vector2(8.2 + i * 16.8, s * (ROAD + 2.45 + rng.next() * 6.0))
			var plants := _woodland(plot, center.y, center.x, "snow_grass", "fern_bank")
			await plot.add_patch(plants, center, Vector2(4.3, 2.0), 5, 0.98)
			await plot.add_patch("snow_rocks", center + Vector2(2.6, s * 2.5), Vector2(2.9, 2.4), 2, 1.18)
