extends RefCounted
## Des cultures d’une seule espèce interrompent la prairie sauvage.
## La position des champs et des repères ne dépend pas du nombre de voies.

const Plot := preload("res://view/biomes/scenery_plot.gd")
const Flowers := Plot.Flowers
const Support := Plot.Placement.Support
const STEP := 4
const BANDS := 9


static func populate(plot: Plot) -> void:
	var rng := plot.rng
	var side := -1 if rng.next() < 0.5 else 1
	var index := plot.index
	# Une parcelle cultivée par paire de tronçons, avec des intervalles irréguliers.
	var pair := floori(index * 0.5)
	var field := posmod(index, 2) == (hash(pair) & 1)
	var crop := posmod(pair, 3) if field else -1
	var tulip := rng.variant(Flowers.TULIPS.size())
	if not plot.grid.giant_site:
		var local := 25.0 + rng.next() * 22.0
		match posmod(index, 11):
			2, 8:
				plot.add_model("oak", local, -side * 23.0, 1.35, side * 0.3)
			3, 10:
				plot.add_model("windmill", 21.0, -side * 20.0, 1.35, -side * 0.56)
				if posmod(index, 11) == 10:
					plot.add_model("windmill", 46.0, -side * 30.0, 1.18, -side * 0.72)
			5:
				plot.add_model("flower_cottage", local, -side * 15.5, 1.26, -side * 0.76, Support.FOUNDATION)
		if field and rng.next() < 0.7:
			plot.add_model("cypresses", local, side * 45.0, 0.93, 0.12 * side)

	for bank: int in [-1, 1]:
		await _river_bank(plot, bank)
		_butterflies(plot, bank)
		await _plant(plot, bank, crop if bank == side else -1, tulip)


static func _river_bank(plot: Plot, bank: int) -> void:
	# Les roseaux marquent les rives, y compris au pied du remblai.
	var stream := Plot.Terrain.stream_z(bank * 15.0, plot.start + Plot.CHUNK * 0.5) - plot.start
	if stream > 0 and stream < Plot.CHUNK:
		for i in 12:
			if plot.budget_spent():
				await plot.placement_resumed
			var x := bank * (15.0 + 2.45 * i)
			var shore := Plot.Terrain.stream_z(x, plot.start + stream) - plot.start
			for sign_z: int in [-1, 1]:
				var key := "oasis_reeds" if i % 4 else "beach_stones"
				plot.add_model(key, shore + sign_z * 6.35, x, 0.82, i * 1.32)


static func _butterflies(plot: Plot, bank: int) -> void:
	var group := plot.rng.fork()
	var z := 10.0 + group.next() * 48.0
	# Trois à cinq papillons, chacun avec son propre battement et son altitude.
	for i in 3 + group.variant():
		var key: String = Flowers.WINGS[group.variant(2)]
		plot.add_model(key, z + i * 2.85, bank * (11.0 + 1.35 * group.next()), 1.0 + 0.28 * group.next(),
			0.0, Support.AIR, "flutter", 2.22 + 0.53 * group.next())


static func _plant(plot: Plot, bank: int, crop: int, tulip: int) -> void:
	for row in range(0, Plot.CHUNK, STEP):
		var local := row + STEP * 0.5
		# Les sillons suivent le virage puis s’incurvent ensemble sur le coteau.
		var bend := 1.1 + 1.1 * sin((plot.start + local) * 0.079)
		for band in BANDS:
			if plot.budget_spent():
				await plot.placement_resumed
			var offset := 12.0 + band * STEP + bend * smoothstep(0.0, 3.0, band)
			var kind: String
			var yaw := 0.0
			if crop >= 0 and band >= 1 and band < 8 and local > 5 and local < 67:
				match crop:
					0: kind = "lavender"
					1: kind = Flowers.TULIPS[(tulip + band) % Flowers.TULIPS.size()]
					2: kind = "sunflower"
			else:
				kind = Flowers.VERGE[plot.rng.variant(Flowers.VERGE.size())] if band < 3 else Flowers.DISTANT
				yaw = plot.rng.variant(4) * PI * 0.5
			plot.add_model(kind, local, bank * offset, 1.0, yaw, Support.FLOWER_BED)
