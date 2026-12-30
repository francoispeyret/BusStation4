extends SceneTree
## Comparaison CPU du relief seul, puis du tronçon complet dans le moteur.
## Le même code de jeu construit les deux variantes. Seule la grille choisit
## son générateur à la création, avant de calculer la première rangée.

const Run := preload("res://arcade/run.gd")
const Section := preload("res://view/biomes/road_section.gd")
const Grid := Section.TerrainGrid
const Paint := preload("res://view/biomes/course_paint.tres")
const SEED := 27
const COUNT := 9
const PASSES := 6
const IDS := Grid.Native.BIOMES

var run := Run.new(false, false)
var failures := 0
var triangles := 0
var poses := 0
var gpu_instances := 0


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args.size() > 2 or args[0].begins_with("--") \
			or (args.size() == 2 and args[1] != "--verify-only"):
		printerr("benchmark.gd -- rapport.json [--verify-only]")
		quit(1)
		return
	if Run.BIOMES != IDS or Section.CHUNK != 72 or Grid.STEP != 4:
		printerr("Vérifier les paramètres et la liste des paysages.")
		quit(1)
		return
	if not Grid.Native.available():
		printerr("Générateur de terrain C++ indisponible.")
		quit(1)
		return
	run.start(SEED)
	await Section.Population.prepare_models()
	var report := {"game": ProjectSettings.get_setting("application/config/version"),
		"godot": Engine.get_version_info().string, "cpu": OS.get_processor_name(),
		"platform": OS.get_name(), "debug": OS.is_debug_build(), "seed": SEED, "sections": COUNT, "passes": PASSES,
		"biomes": {}}
	# Ce premier parcours sert aussi de chauffe. Ne jamais le chronométrer.
	for biome: String in IDS:
		run.set_route([biome])
		report.biomes[biome] = {"name": Section.Terrain.NAMES[biome],
			"terrain": {"gd": [], "cpp": []}, "section": {"gd": [], "cpp": []}}
		for index in range(1, COUNT + 1):
			if not _validate(index):
				printerr("Échec du contrôle ", biome, " / ", index)
				quit(1)
				return
		print("Vérifié ", biome)
	report.validation = {"triangles": triangles, "instances": poses, "sections": COUNT * IDS.size()}
	if DisplayServer.get_name() != "headless":
		report.validation.rendered_instances = gpu_instances
		report.validation.renderer = RenderingServer.get_current_rendering_method()
		if gpu_instances == 0:
			failures += 1
	print(report.validation)
	if failures > 0 or poses == 0:
		printerr("Validation incomplète ou écarts détectés ", failures)
		quit(1)
		return
	if not args.has("--verify-only"):
		for cycle in PASSES:
			for id in IDS.size():
				var biome: String = IDS[id]
				run.set_route([biome])
				var entry: Dictionary = report.biomes[biome]
				for mode in ["terrain", "section"]:
					# Inverser le premier langage entre les passages et entre voisins.
					for order in 2:
						var native := (cycle + id + order) % 2 == 1
						var times: Array = entry[mode]["cpp" if native else "gd"]
						times.append(_measure(native, mode == "section"))
			print("Passage ", cycle + 1, "/", PASSES)
	if failures > 0:
		quit(1)
		return
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if not file:
		printerr("Impossible d'écrire ", args[0])
		quit(1)
		return
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	quit()


func _terrain(grid: Grid, surface: SurfaceTool) -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_uv(Vector2.ZERO)
	surface.set_uv2(Vector2.ZERO)
	var generator := Section.TerrainSurface.new(grid, surface)
	for local in range(0, Section.CHUNK, Grid.STEP):
		generator.append_row(local)


func _measure(native: bool, complete: bool) -> int:
	Grid.Native.force_script = not native
	var total := 0
	for index in range(1, COUNT + 1):
		var grid: Grid
		var start := Time.get_ticks_usec()
		if complete:
			var section := Section.new()
			section.build(run, index, Paint)
			total += Time.get_ticks_usec() - start
			grid = section.population.grid
			section.free()
		else:
			grid = Grid.new(run, index * Section.CHUNK)
			var surface := SurfaceTool.new()
			_terrain(grid, surface)
			total += Time.get_ticks_usec() - start
		_check_generator(grid, native)
	return total


func _check_generator(grid: Grid, native: bool) -> void:
	if (grid.generator != null) != native:
		printerr("Générateur de terrain inattendu à ", grid.start, " m")
		failures += 1


func _validate(index: int) -> bool:
	var start := index * Section.CHUNK
	Grid.Native.force_script = true
	var ref_grid := Grid.new(run, start)
	Grid.Native.force_script = false
	var cpp_grid := Grid.new(run, start)
	if ref_grid.generator != null or cpp_grid.generator == null:
		printerr("Les deux grilles doivent utiliser des générateurs différents.")
		return false
	if ref_grid.giant_site or ref_grid.transition or run.toll_z_at(start) != INF:
		return false
	var gd := SurfaceTool.new()
	var cpp := SurfaceTool.new()
	_terrain(ref_grid, gd)
	_terrain(cpp_grid, cpp)
	if not ref_grid.median_rows.is_empty() or ref_grid._rows.size() != 19 or cpp_grid._rows.size() != 19:
		return false
	for z in ref_grid._rows:
		if ref_grid._rows[z] != cpp_grid._rows.get(z):
			_diff("grille %d" % z, ref_grid._rows[z], cpp_grid._rows.get(z))
	var source := gd.commit_to_arrays()
	triangles += source[Mesh.ARRAY_VERTEX].size() / 3
	_check_arrays("relief", source, cpp.commit_to_arrays())
	var reference := {}
	var candidate := {}
	var a := _checked_section(index, false, reference)
	var b := _checked_section(index, true, candidate)
	_check_arrays("tronçon", a.mesh.surface_get_arrays(0), b.mesh.surface_get_arrays(0))
	for transforms in reference.values():
		poses += transforms.size()
	if DisplayServer.get_name() != "headless":
		var expected := _readback(a)
		var obtained := _readback(b)
		if expected != obtained:
			printerr("Écart de relecture des instances")
			failures += 1
		for group in expected:
			gpu_instances += group.size()
	a.free()
	b.free()
	if reference != candidate:
		printerr("Écart de placement des décors")
		return false
	return failures == 0


func _readback(section: Section) -> Array:
	var result := []
	for group in section.population.find_children("*", "MultiMeshInstance3D", true, false):
		var batch: MultiMesh = group.multimesh
		var transforms := []
		for i in batch.instance_count:
			transforms.append(batch.get_instance_transform(i))
		result.append(transforms)
	return result


func _checked_section(index: int, native: bool, placements: Dictionary) -> Section:
	Grid.Native.force_script = not native
	var section := Section.new()
	section.begin_build(run, index, Paint)
	_check_generator(section._grid, native)
	# Le pilote sans affichage ne garantit pas la relecture des MultiMesh.
	# Capturer les transformations par modèle avant le transfert au moteur.
	while not section.advance_build(Section.CHUNK / Grid.STEP):
		var population := section.population
		if population and not population.layout and population._group_index == 0:
			placements.merge(population._groups.duplicate(true))
	return section


func _check_arrays(stage: String, gd: Array, cpp: Array) -> void:
	if gd.size() != Mesh.ARRAY_MAX or cpp.size() != Mesh.ARRAY_MAX or gd[Mesh.ARRAY_VERTEX] == null \
			or gd[Mesh.ARRAY_VERTEX].is_empty():
		printerr("Surface vide ", stage)
		failures += 1
		return
	for slot in Mesh.ARRAY_MAX:
		if gd[slot] != cpp[slot]:
			_diff("%s / canal %d" % [stage, slot], gd[slot], cpp[slot])


func _diff(label: String, gd, cpp) -> void:
	failures += 1
	if gd == null or cpp == null or gd.size() != cpp.size():
		printerr(label, " structures différentes")
		return
	var count := 0
	for i in gd.size():
		if gd[i] != cpp[i]:
			if count < 2:
				printerr(label, " [", i, "] ", gd[i], " vs ", cpp[i], " delta ", gd[i] - cpp[i])
			count += 1
	printerr(label, " écarts ", count, " / ", gd.size())
