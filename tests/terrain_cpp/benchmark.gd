extends SceneTree
## Comparaison CPU du relief seul, puis du tronçon complet dans le moteur.
## Le descripteur est chargé à la demande. Le jeu ne dépend pas du prototype.

const Run := preload("res://arcade/run.gd")
const Section := preload("res://view/biomes/road_section.gd")
const Grid := Section.TerrainGrid
const Paint := preload("res://view/biomes/course_paint.tres")
const SEED := 27
const COUNT := 9
const PASSES := 6
const IDS := ["hills", "flowers", "village", "forest", "mesa", "desert", "beach", "bridge",
	"city", "snow", "canyon", "caldera", "geode", "salines", "savanna", "harbor"]

var run := Run.new(false, false)
var biome_id: int
var failures := 0
var triangles := 0
var poses := 0
var gpu_instances := 0


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or Run.BIOMES != IDS or Section.CHUNK != 72 or Grid.STEP != 4:
		printerr("Vérifier les paramètres et la liste des paysages.")
		quit(1)
		return
	if GDExtensionManager.load_extension(args[0]) != GDExtensionManager.LOAD_STATUS_OK \
			or not ClassDB.class_exists(&"TerrainPrototype"):
		printerr("Impossible de charger le prototype ", args[0])
		quit(1)
		return
	run.start(SEED)
	await Section.Population.prepare_models()
	var report := {"game": ProjectSettings.get_setting("application/config/version"),
		"godot": Engine.get_version_info().string, "cpu": OS.get_processor_name(),
		"platform": OS.get_name(), "debug": OS.is_debug_build(), "seed": SEED, "sections": COUNT, "passes": PASSES,
		"biomes": {}}
	# Ce premier parcours sert aussi de chauffe. Ne jamais le chronométrer.
	for id in IDS.size():
		biome_id = id
		var biome: String = IDS[id]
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
				biome_id = id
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
	var file := FileAccess.open(args[1], FileAccess.WRITE)
	if not file:
		printerr("Impossible d'écrire ", args[1])
		quit(1)
		return
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	quit()


func _native(grid: Grid):
	var village := PackedVector4Array()
	for side in [-1, 1]:
		var field := grid.village.field_band(side)
		village.append(Vector4(field.x, field.y, float(grid.village.farmyard(side)), float(grid.village.has_path(side))))
	var generator = ClassDB.instantiate(&"TerrainPrototype")
	if not generator.prepare(biome_id, grid.start, run.road_half_width, run.drivable_half_width,
			village, Grid.bands, Grid._jitter, grid._rows):
		failures += 1
		return null
	return generator


func _terrain(grid: Grid, surface: SurfaceTool, native: bool) -> void:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_uv(Vector2.ZERO)
	surface.set_uv2(Vector2.ZERO)
	if native:
		var generator = _native(grid)
		for row in Section.CHUNK / Grid.STEP:
			generator.append_row(surface, row)
	else:
		var generator := Section.TerrainSurface.new(grid, surface)
		for local in range(0, Section.CHUNK, Grid.STEP):
			generator.append_row(local)


func _build(index: int, native: bool) -> Section:
	var section := Section.new()
	if not native:
		section.build(run, index, Paint)
		return section
	# Conserver l'initialisation du jeu, même le calcul de la première rangée.
	# Échanger seulement la boucle de relief, puis rendre la main à RoadSection.
	section.begin_build(run, index, Paint)
	_append_native(section)
	while not section.advance_build():
		pass
	return section


func _append_native(section: Section) -> void:
	var generator = _native(section._grid)
	for local in range(0, Section.CHUNK, Grid.STEP):
		generator.append_row(section._surface, local / Grid.STEP)
		section._paving.append_row(local)
	section._local = Section.CHUNK


func _measure(native: bool, complete: bool) -> int:
	var total := 0
	for index in range(1, COUNT + 1):
		var start := Time.get_ticks_usec()
		if complete:
			var section := _build(index, native)
			total += Time.get_ticks_usec() - start
			section.free()
		else:
			var grid := Grid.new(run, index * Section.CHUNK)
			var surface := SurfaceTool.new()
			_terrain(grid, surface, native)
			total += Time.get_ticks_usec() - start
	return total


func _validate(index: int) -> bool:
	var start := index * Section.CHUNK
	var ref_grid := Grid.new(run, start)
	var cpp_grid := Grid.new(run, start)
	if ref_grid.giant_site or ref_grid.transition or run.toll_z_at(start) != INF:
		return false
	var gd := SurfaceTool.new()
	var cpp := SurfaceTool.new()
	_terrain(ref_grid, gd, false)
	_terrain(cpp_grid, cpp, true)
	if not ref_grid.median_rows.is_empty() or ref_grid._rows.size() != 19 or cpp_grid._rows.size() != 19:
		return false
	for z in ref_grid._rows:
		if ref_grid._rows[z] != cpp_grid._rows.get(z):
			_diff("grille %d" % z, ref_grid._rows[z], cpp_grid._rows[z])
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
	var section := Section.new()
	section.begin_build(run, index, Paint)
	if native:
		_append_native(section)
	else:
		section.advance_build(Section.CHUNK / Grid.STEP)
	# Le pilote sans affichage ne garantit pas la relecture des MultiMesh.
	# Capturer les transformations par modèle avant le transfert au moteur.
	while not section.advance_build():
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
