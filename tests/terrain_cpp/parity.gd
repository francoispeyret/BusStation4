extends SceneTree
## Comparaison stricte du relief GDScript et du relief natif, sans GPU.
## Le même itinéraire alimente les deux grilles de chaque tronçon.

const Run := preload("res://arcade/run.gd")
const Section := preload("res://view/biomes/road_section.gd")
const Grid := Section.TerrainGrid
const Road := Run.Road
const Paint := preload("res://view/biomes/course_paint.tres")

var failures := 0
var sections := 0
var meshes := 0
var triangles := 0
var giant_sections := 0
var context := ""


func _initialize() -> void:
	await process_frame
	if not Grid.Native.available():
		printerr("Extension de terrain absente. La comparaison exige les deux générateurs.")
		quit(1)
		return
	for wide: bool in [false, true]:
		var run := Run.new(false, false, wide)
		run.start(27)
		# Chaque couple ordonné, y compris les tours sans changement de paysage.
		# Le dégradé et les rives peuvent dépasser le tronçon de la borne.
		var border := Road.z_for_lap(2)
		var reach := Section.Terrain.TRANSITION + Grid.STEP
		var first := floori((border - reach) / Section.CHUNK)
		var stop := ceili((border + reach) / Section.CHUNK)
		for before: String in Run.BIOMES:
			for after: String in Run.BIOMES:
				run.set_route([before, after])
				for index in range(first, stop):
					_compare(run, index, "%s → %s" % [before, after])
		_special_cases(run)
		print("%d voies, %d tronçons cumulés, %d écarts." % [run.lanes.size(), sections, failures])
	Grid.Native.force_script = false
	print("%d tronçons dont %d chez les géants, %d triangles de relief, %d maillages avec chaussée, %d écarts." % [
		sections, giant_sections, triangles, meshes, failures])
	quit(0 if failures == 0 else 1)


func _special_cases(run: Run) -> void:
	# Tracé entier, y compris l'arrière du garage, les lignes droites, les S
	# et l'ouverture puis la fermeture du premier terre-plein.
	run.start(41)
	var median := false
	for index in range(-3, ceili(Road.PERIOD_Z / Section.CHUNK)):
		var split := _compare(run, index, "tracé")
		median = median or split
	if not median:
		_fail("aucun terre-plein dans le parcours")

	var gate := Run.Toll.gate_z(Run.Toll.LAP_INTERVAL)
	if run.toll_z_at(gate) != gate:
		_fail("péage absent du parcours")
	for index in range(floori((gate + Run.Toll.FORK_FROM) / Section.CHUNK),
			floori((gate + Run.Toll.FORK_TO) / Section.CHUNK) + 1):
		_compare(run, index, "péage")

	var high := floori(Road.z_for_lap(999) / Section.CHUNK)
	for index in range(high - 1, high + 2):
		_compare(run, index, "tour 999")

	# À leur tour réel, les appuis et les rives des géants rencontrent des
	# courbes différentes. Inclure chaque tronçon qui touche leur zone.
	for i in Run.Giants.ALL.size():
		var marker := Run.Giants.FIRST_LAP + i * Run.Giants.INTERVAL
		var id: String = Run.Giants.ALL[i].id
		run.start_level_test(marker - 1, 27)
		var center := Run.Giants.center_z(marker)
		var site: Script = Grid.GiantScenery.BY_ID[id]
		if run.giant_for_lap(marker).get("id", "") != id:
			_fail("géant absent au tour %d, attendu %s" % [marker, id])
			continue
		var first := floori((center - site.APPROACH) / Section.CHUNK)
		var stop := ceili((center + site.EXIT) / Section.CHUNK)
		for index in range(first, stop):
			_compare(run, index, id, true)


func _grid(run: Run, index: int, script_only: bool) -> Grid:
	Grid.Native.force_script = script_only
	var grid := Grid.new(run, index * Section.CHUNK)
	if (grid.generator == null) != script_only:
		_fail("sélection du générateur incorrecte")
	return grid


func _relief(grid: Grid) -> Array:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_uv(Vector2.ZERO)
	surface.set_uv2(Vector2.ZERO)
	var terrain := Section.TerrainSurface.new(grid, surface)
	for local in range(0, Section.CHUNK, Grid.STEP):
		terrain.append_row(local)
	return surface.commit_to_arrays()


func _paved(run: Run, index: int, script_only: bool) -> Array:
	Grid.Native.force_script = script_only
	var section := Section.new()
	section.begin_build(run, index, Paint)
	if (section._grid.generator == null) != script_only:
		_fail("sélection du générateur incorrecte avec chaussée")
	# Même ordre de rendu qu'en course, sans construire la population.
	for row in Section.CHUNK / Grid.STEP:
		section.advance_build(1)
	section.advance_build()
	var arrays := section.mesh.surface_get_arrays(0)
	section.free()
	return arrays


func _compare(run: Run, index: int, label: String, expect_giant := false) -> bool:
	context = "%s, %d voies, tronçon %d" % [label, run.lanes.size(), index]
	var gd := _grid(run, index, true)
	var reference := _relief(gd)
	var cpp := _grid(run, index, false)
	var native := _relief(cpp)
	if expect_giant:
		if not gd.giant_site or not cpp.giant_site:
			_fail("décor du géant absent")
		else:
			giant_sections += 1
	if gd._rows.size() < 1 + Section.CHUNK / Grid.STEP or gd._rows.size() != cpp._rows.size():
		_fail("nombre de rangées différent ou incomplet")
	for z in gd._rows:
		_check_data("rangée %.9f" % z, gd._rows[z], cpp._rows.get(z))
	if gd.median_rows != cpp.median_rows:
		_fail("ouverture du terre-plein différente")
	if _check_arrays("relief", reference, native):
		triangles += reference[Mesh.ARRAY_VERTEX].size() / 3
	var source := _paved(run, index, true)
	if _check_arrays("chaussée", source, _paved(run, index, false)):
		meshes += 1
	sections += 1
	return not gd.median_rows.is_empty()


func _check_arrays(stage: String, gd: Array, cpp: Array) -> bool:
	if gd.size() != Mesh.ARRAY_MAX or cpp.size() != Mesh.ARRAY_MAX or gd[Mesh.ARRAY_VERTEX] == null \
			or gd[Mesh.ARRAY_VERTEX].is_empty():
		_fail("surface absente ou incomplète, " + stage)
		return false
	for slot in Mesh.ARRAY_MAX:
		_check_data("%s, canal %d" % [stage, slot], gd[slot], cpp[slot])
	return true


func _check_data(label: String, gd, cpp) -> void:
	if gd == cpp:
		return
	if failures < 10 and typeof(gd) == typeof(cpp) and gd.size() == cpp.size():
		for i in gd.size():
			if gd[i] != cpp[i]:
				_fail("%s [%d], GDScript %s, C++ %s, écart ×10⁶ %s" % [
					label, i, gd[i], cpp[i], (cpp[i] - gd[i]) * 1.0e6])
				return
	_fail("données différentes, " + label)


func _fail(message: String) -> void:
	failures += 1
	if failures <= 10:
		printerr(context, " — ", message)
