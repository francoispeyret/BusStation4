extends "res://view/biomes/scenery_plot.gd"
## Planifie le peuplement d’une section, éventuellement à cheval sur deux
## paysages. Chaque bâtisseur peut rendre la main entre deux placements.

const Salines := preload("res://view/biomes/salines.gd")
const Geode := preload("res://view/biomes/geode.gd")
const Caldera := preload("res://view/biomes/caldera.gd")
const Canyon := preload("res://view/biomes/canyon.gd")
const CityPopulation := preload("res://view/biomes/city_population.gd")
const VillagePopulation := preload("res://view/biomes/village_population.gd")
const FlowerPopulation := preload("res://view/biomes/flower_population.gd")
const WildPopulation := preload("res://view/biomes/wild_population.gd")
const CoastPopulation := preload("res://view/biomes/coast_population.gd")
const GwenForest := preload("res://view/gwen_forest.gd")
const Taxi := preload("res://arcade/bosses/taxi.gd")
const GROUPS_PER_STEP := 8
const MEDIAN_PLANTS := {
	"hills": "meadow_bloom", "flowers": "meadow_bloom", "forest": "fern_bank", "mesa": "mesa_scrub",
	"canyon": "canyon_grass",
	"desert": "dune_grass", "beach": "sea_pink", "snow": "snow_grass",
}

static var _sandstone: ShaderMaterial
var _water: SurfaceTool
var _themes: Array[String] = []
var _theme_index := 0
var _placing := false
var _group_index := 0
var _group_keys: Array[String] = []
var _felled_trees: Array[GwenForest] = []
var _felling_id := 0
var _crash_lofts: Dictionary[int, MultiMeshInstance3D] = {}

func begin_build(course, chunk_index: int, terrain_grid: Grid) -> void:
	grid = terrain_grid
	run = course
	road_expansion = run.road_half_width - Road.ROAD_HALF_WIDTH
	index = chunk_index
	start = index * CHUNK
	_themes.append(Terrain.biome_at(start, run))
	var last := Terrain.biome_at(start + CHUNK - 0.000001, run)
	if _themes[0] != last:
		_themes.append(last)
	layout = Placement.new(grid, CHUNK)
	relief = SurfaceTool.new()
	relief.begin(Mesh.PRIMITIVE_TRIANGLES)
	if "canyon" in _themes:
		# Le fond encaissé reçoit une part de la lumière réfléchie par le grès.
		if not _sandstone:
			_sandstone = Landforms.PAINT.duplicate()
			_sandstone.set_shader_parameter("pigment_fill", 0.35)
		relief.set_uv(Vector2.ZERO)
		relief.set_material(_sandstone)
	else:
		relief.set_material(Landforms.PAINT)
	var extents: Array[AABB] = []
	if grid.giant_site:
		return
	for biome in _themes:
		Landforms.append_bank(relief, grid, CHUNK, biome, extents)
	for extent in extents:
		layout.reserve_landform(extent)

func _place_theme() -> void:
	_placing = true
	_theme = _themes[_theme_index]
	rng = Stream.new(index + 911)
	_phases = Stream.new(index + 337)
	if grid.giant_site:
		await grid.giant_site.populate(self)
	else:
		match _theme:
			"hills": await WildPopulation.hills(self)
			"flowers": await FlowerPopulation.populate(self)
			"village": await VillagePopulation.populate(self)
			"forest": await WildPopulation.forest(self)
			"mesa": await WildPopulation.mesa(self)
			"salines": await Salines.populate(self)
			"harbor": await Harbor.populate(self)
			"savanna": await Savanna.populate(self)
			"geode": await Geode.populate(self)
			"caldera": await Caldera.populate(self)
			"canyon": await Canyon.populate(self)
			"desert": await WildPopulation.desert(self)
			"beach": await CoastPopulation.beach(self)
			"bridge": await CoastPopulation.bridge(self)
			"city": await CityPopulation.populate(self)
			"snow": await WildPopulation.snow(self)
		if _theme in ["forest", "mesa", "desert"]:
			for side: int in [-1, 1]:
				for z: float in [12.0, 48.0]:
					add_model("road_reflector", z, side * (ROAD + 1.10), 1.0, atan(Road.road_slope(start + z)))
		if not grid.median_rows.is_empty():
			_plant_median()
	_theme_index += 1
	_placing = false

func _plant_median() -> void:
	# Seul le plateau à pleine largeur reçoit les plantes basses du paysage.
	# Les lots sont ceux des bas-côtés, avec des tirages indépendants.
	var plants := Stream.new(start + 177)
	var key: String = MEDIAN_PLANTS[_theme]
	for local in range(0, CHUNK, Grid.STEP):
		var z := float(start + local)
		if grid.median_rows.get(z, 0.0) < 1.0 or grid.median_rows.get(z + Grid.STEP, 0.0) < 1.0:
			continue
		for side: float in [-1.0, 1.0]:
			var depth := local + 2.0 + side * (0.4 + plants.next() * 0.55)
			var x := Grid.center_at(start + depth) + side * (0.18 + plants.next() * 0.48)
			var size := 0.49 + plants.next() * 0.28
			var basis := Basis(Vector3.UP, TAU * plants.next()).scaled(Vector3.ONE * size)
			add_pose(key, Transform3D(basis, Vector3(x, Grid.MEDIAN_Y - 0.025, -depth)))

func advance_build(deadline_usec := 0) -> bool:
	if _theme_index < _themes.size():
		_deadline_usec = deadline_usec
		if _placing:
			placement_resumed.emit()
		else:
			_place_theme()
		return false
	if layout:
		add_mesh(relief.commit(), "ReliefPeint")
		if layout.footing_count:
			add_mesh(layout.footing.mesh(), "Soubassements")
		relief = null
		layout = null
		_group_keys = _groups.keys()
		return false
	var deadline := mini(_group_index + GROUPS_PER_STEP, _group_keys.size())
	for i in range(_group_index, deadline):
		_add_group(_group_keys[i])
	_group_index = deadline
	if _group_index < _group_keys.size():
		return false
	if _water:
		_water.index()
		add_mesh(_water.commit(), "EauDuDécor")
		_water = null
	_groups.clear()
	_group_keys.clear()
	return true

func _add_group(key: String) -> void:
	var transforms := _groups[key]
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh_for(key)
	multi.instance_count = transforms.size()
	if multi.mesh.has_meta(&"basins"):
		for basin: Dictionary in multi.mesh.get_meta(&"basins"):
			for placement: Transform3D in transforms:
				_add_basin(placement, basin)
	var local := multi.mesh.get_aabb()
	var bounds := AABB()
	for i in transforms.size():
		var pose: Transform3D = transforms[i]
		multi.set_instance_transform(i, pose)
		var extent := pose * local
		bounds = extent if i == 0 else bounds.merge(extent)
	multi.custom_aabb = Terrain.bent_bounds(bounds.grow(wind_margin(multi.mesh)))
	var group := MultiMeshInstance3D.new()
	group.name = key
	group.multimesh = multi
	if key.begins_with(CRASH_LOFT):
		_crash_lofts[int(key.trim_prefix(CRASH_LOFT))] = group
	if key in DETAIL_MODELS:
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(group)

# Une seule surface d’eau pour les éléments plus fins que la grille du sol.
# La section a déjà envoyé son maillage avant le début du peuplement.
func water_surface() -> SurfaceTool:
	if not _water:
		_water = SurfaceTool.new()
		_water.begin(Mesh.PRIMITIVE_TRIANGLES)
		_water.set_material((get_parent() as MeshInstance3D).get_active_material(0))
		_water.set_normal(Vector3.UP)
	return _water

func _add_basin(pose: Transform3D, basin: Dictionary) -> void:
	var surface := water_surface()
	# Les parois en pierre arrêtent l’eau, sans rouleaux de plage.
	surface.set_uv(Vector2.ZERO)
	surface.set_uv2(Vector2(Terrain.Water.BASIN, 0.0))
	surface.set_color(Color(basin.tint, Terrain.WATER_PIGMENT))
	var center: Vector3 = pose * basin.center
	var rim: PackedVector3Array = pose * basin.rim
	for i in rim.size():
		surface.add_vertex(center)
		surface.add_vertex(rim[i])
		surface.add_vertex(rim[(i + 1) % rim.size()])

func _animate_forest(reduced_motion: bool) -> void:
	var boss := run.boss_for_scenery() as GwenForest.Gwen
	var id := boss.get_instance_id() if boss and not boss.active else 0
	if id != _felling_id:
		# Une section peut être réutilisée après une reprise ou un changement de course.
		for tree in _felled_trees:
			tree.batch.set_instance_transform(tree.index, tree.start)
		_felled_trees.clear()
		_felling_id = id
		if id:
			GwenForest.collect(self, grid, boss, _felled_trees)
	for tree in _felled_trees:
		tree.update(boss.exit_progress * boss.outro_seconds, reduced_motion)


func animate(time: float, reduced_motion: bool) -> void:
	if "forest" in _themes:
		_animate_forest(reduced_motion)
	if not _crash_lofts.is_empty():
		var boss = run.boss_for_scenery()
		if boss is Taxi and boss.crash_lot != null and boss.crash_lot.section_start == start:
			var loft: MultiMeshInstance3D = _crash_lofts.get(boss.crash_lot.row)
			if loft:
				loft.hide()
	if grid.giant_site:
		grid.giant_site.sample(time, reduced_motion)
	if absf(run.road_z - (start + CHUNK * 0.5)) > 191.0:
		return
	for sails in _sails:
		sails.rotation.z = 0.63 if reduced_motion else 0.63 - time * 0.51
	for actor in _animated:
		actor.animate(0.0 if reduced_motion else time, grid)
