extends RefCounted
## Accessoires et habitants du littoral et des travées du pont.

const Plot := preload("res://view/biomes/scenery_plot.gd")
const Placement := Plot.Placement
const Road := Plot.Road
const Terrain := Plot.Terrain
const ROAD := Plot.ROAD
const CHUNK := Plot.CHUNK

static func beach(plot: Plot) -> void:
	var index := plot.index
	var start := plot.start
	var rng := plot.rng
	if posmod(index, 3) == 2:
		plot.add_model("lifeguard_station", 38.0, 12.63, 1.0, -PI * 0.43, Placement.Support.FOUNDATION)
	plot.add_model("shore_crab", 21.5 + 6.1 * rng.next(), 15.9, 1.15, 0.18, Placement.Support.GROUND, "scuttle")
	plot.add_model("seaTurtle0", 54.0, 14.35, 1.08, 1.18, Placement.Support.GROUND, "crawl")
	for i in 3:
		plot.add_model("gull", 13.0 + i * 13.2, 19.4 + i * 2.7, 0.88 + i * 0.07, 0.0, Placement.Support.AIR, "glide", 5.0 + i * 1.2)
	if posmod(index, 3) != 1:
		plot.add_model("sea_stacks", 35.0, 43.0 + 2.0 * sin(index), 0.78 + 0.11 * sin(index * 2.7), 0.07, Placement.Support.WATER)
	for local: float in [14.0, 43.0, 61.0]:
		plot.add_model("beach_twins", local, -15.96, 1.05 + 0.14 * sin(local + index), 0.16)
	plot.add_model("beach_parasol", 20.0 if index % 2 else 47.8, 12.72, 0.97, 0.22, Placement.Support.FOUNDATION)
	for i in 5:
		if plot.budget_spent():
			await plot.placement_resumed
		var z := 7.9 + i * 13.8
		plot.add_model("seaCliff%d" % posmod(i + index, 3), z, -(ROAD + 12.0 + rng.next() * 14), 0.76 + rng.next() * 0.63, rng.next() * TAU)
		plot.add_model("seaFoam0", z + 1.2, Terrain.tide(start + z) + 1.75 + rng.next(), 0.82 + rng.next() * 0.31, 0.09, Placement.Support.WATER)
		if i % 2 == 0:
			if not plot.add_model("beach_palm", z, 13.0 + rng.next() * 0.60, 0.94 + rng.next() * 0.2, rng.next() * TAU, Placement.Support.GROUND, "", 0.0, 0.30):
				plot.add_model("beach_palm", z, 12.83, 0.86, 0.0, Placement.Support.GROUND, "", 0.0, 0.30)
			plot.add_model("driftwood", z + 4.3, 15.9 + rng.next(), 0.83, -0.62)
		await plot.add_patch("sea_pink", Vector2(z + 3.7, 12.3 + 2.9 * rng.next()), Vector2(4.8, 1.7), 6, 1.02)
		await plot.add_patch("beach_stones", Vector2(z + 2.0, -(ROAD + 4.6 + rng.next() * 5.0)), Vector2(4.5, 3.3), 5, 0.87)

static func bridge(plot: Plot, clear_span := false) -> void:
	var index := plot.index
	var start := plot.start
	var rng := plot.rng
	var side := -1 if posmod(index, 2) else 1
	if not clear_span and posmod(index, 5) == 2:
		plot.add_model("beacon_rock", 34.0, side * 55.0, 1.14, 0.23, Placement.Support.WATER)
	for i in [19.5, 55.0]:
		plot.add_model("bridge_pier", i, 0.0, 1.0, atan(Road.road_slope(start + i)), Placement.Support.DECK)
	if not clear_span and posmod(index, 2) == 0:
		plot.add_model("bridgePortal0", 36.0, 0.0, 1.0, atan(Road.road_slope(start + 36.0)), Placement.Support.DECK)
	for s: int in [-1, 1]:
		if plot.budget_spent():
			await plot.placement_resumed
		for i in 8:
			plot.add_model("bridgePost0", (i + 0.5) * CHUNK / 8, s * (6.34 + Road.LANE_WIDTH), 1.0, 0, Placement.Support.DECK)
		if clear_span:
			continue
		plot.add_model("bridge_pennant", 26.0 if s > 0 else 47.0, s * (6.37 + Road.LANE_WIDTH), 1.08, 0.0 if s > 0 else PI,
			Placement.Support.DECK, "", -0.01)
		plot.add_model("channel_buoy", 17.7 if s > 0 else 54.7, s * (18.9 + rng.next() * 6.7), 1.10, 0.0, Placement.Support.WATER, "bob")
		plot.add_model("cormorant", 33.5 if s > 0 else 20.2, s * (19.8 + rng.next() * 5.3), 1.12,
			0.0, Placement.Support.AIR, "glide", 7.0 + rng.next() * 2.9)
	if clear_span:
		return
	if plot.grid.transition:
		await _strand(plot)
	var boat := "fishingBoat" if posmod(index, 3) == 0 else "sailboat"
	plot.add_model("%s%d" % [boat, posmod(index, 3)], 34.0 + rng.next() * 5.5, side * (29.0 + rng.next() * 4.0),
		1.02 + rng.next() * 0.15, side * (0.37 + rng.next() * 0.5), Placement.Support.WATER, "sail")
	if posmod(index, 3) != 2:
		plot.add_model("humpback0", 45.0 + rng.next() * 5, -side * (26.0 + rng.next() * 7.0), 1.19,
			-side * 0.75, Placement.Support.WATER, "swim")
	for s: int in [-1, 1]:
		for i in 3:
			plot.add_model("seaFoam0", 9.5 + i * 23.6 + rng.next() * 4.8, s * (17.3 + rng.next() * 17.0),
				0.96 + rng.next() * 0.40, 0.8, Placement.Support.WATER)

static func _strand(plot: Plot) -> void:
	var coast := plot.grid.transition
	var direction := 1.0 if coast.after == "bridge" else -1.0
	var stones := "snow_rocks" if coast.connects("snow") else "beach_stones"
	for side: int in [-1, 1]:
		for i in 6:
			if plot.budget_spent():
				await plot.placement_resumed
			var x := side * (14.2 + 5.6 * i)
			var local := coast.marker - plot.start + direction * coast.strand_width(x)
			plot.add_model(stones, local - direction * 4.2, x, 1.2, x)
			if i % 3 == 1:
				plot.add_model("driftwood", local - direction * 7.0, x, 1.1, side * 0.25)
			else:
				plot.add_model("sea_pink", local - direction * 8.5, x + 1.4, 1.44, x)
