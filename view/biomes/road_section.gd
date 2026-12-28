extends MeshInstance3D
## Assemble une section en une passe ou sur plusieurs images. Relief et
## chaussée écrivent dans la même surface pour ne faire qu’un envoi au GPU.

const TerrainSurface := preload("res://view/biomes/terrain_surface.gd")
const RoadSurface := preload("res://view/biomes/road_surface.gd")
const LapSign := preload("res://view/biomes/lap_sign.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const TerrainGrid := preload("res://view/biomes/terrain_grid.gd")
const Road := preload("res://arcade/road.gd")
const Median := preload("res://arcade/median.gd")
const Population := preload("res://view/biomes/population.gd")
const BusStop := preload("res://view/bus_stop.gd")
const CHUNK := Population.CHUNK
const Finish := RoadSurface.Finish

var population: Population
var sign: LapSign
var bus_stop: BusStop
var _course
var _route: Array
var _index: int
var _local: int
var _surface: SurfaceTool
var _terrain: TerrainSurface
var _paving: RoadSurface
var _grid: TerrainGrid

func build(run, index: int, paint: Material) -> void:
	begin_build(run, index, paint)
	while not advance_build(CHUNK / TerrainGrid.STEP):
		pass

# Une rencontre peut prolonger un biome ou masquer un péage. Le raccord de
# relief déborde de 32 m de part et d’autre de la borne, plus une rangée.
func _route_at(run) -> Array:
	var start := _index * CHUNK
	var margin := Terrain.TRANSITION + TerrainGrid.STEP
	# Les Collines du garage restent réutilisables hors de la séparation.
	var median := Median.start_metres(run, Terrain.lap_at(start))
	if median != INF and (Road.metres_at_z(start + CHUNK) <= median or Road.metres_at_z(start) >= median + Median.LENGTH):
		median = INF
	return [Terrain.biome_at(start - margin, run), Terrain.biome_at(start, run),
		Terrain.biome_at(start + CHUNK - 0.000001, run), Terrain.biome_at(start + CHUNK + margin, run),
		run.toll_z_at(start), run.toll_z_at(start + CHUNK), median,
		run.giant_for_lap(Road.lap_at_z(start + CHUNK * 0.5)).get("id", "")]

func matches_route(run) -> bool:
	return _route == _route_at(run)

func resume_build(run) -> void:
	# Un relais en coop peut survenir pendant le relief, le peuplement ou après livraison.
	if _course != null:
		_course = run
		_grid.run = run
	if population:
		population.run = run
	refresh_sign(run)

func begin_build(run, index: int, paint: Material) -> void:
	_course = run
	_index = index
	_route = _route_at(run)
	_local = 0
	_grid = TerrainGrid.new(run, index * CHUNK)
	_surface = SurfaceTool.new()
	_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_surface.set_material(paint)
	_surface.set_uv(Vector2.ZERO)
	_surface.set_uv2(Vector2.ZERO)
	_terrain = TerrainSurface.new(_grid, _surface)
	_paving = RoadSurface.new(_grid, _surface)

func preparation_budget_usec(travel: float, fraction: float) -> int:
	# La section centrale instancie le géant et ses appuis. Répartir ce surcoût
	# sur les 72 m d’approche pour éviter de finir le décor à son entrée à l’écran.
	if _grid and _grid.giant_site and floori(_grid.giant_site.center / CHUNK) == _index:
		# En fusée à 30 Hz, environ 7,2 ms par image. Même une téléportation reste plafonnée.
		return clampi(ceili(2600.0 * travel), 900, 8000)
	return clampi(ceili(60000.0 * (1.0 + fraction) * travel / CHUNK), 900, 5000)

## Permet de répartir le relief, l'envoi du maillage, le panneau et les habitants
## sur des images distinctes. Une section achevée peut alors entrer dans la scène.
func advance_build(rows := 2, deadline_usec := 0) -> bool:
	if not _course:
		return true
	var start := _index * CHUNK
	if _local < CHUNK:
		var stop := mini(CHUNK, _local + TerrainGrid.STEP * maxi(1, rows))
		for local in range(_local, stop, TerrainGrid.STEP):
			_terrain.append_row(local)
			_paving.append_row(local)
		_local = stop
		return false
	if _surface:
		_terrain = null
		_paving = null
		_surface.index()
		mesh = _surface.commit()
		_surface = null
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		custom_aabb = Terrain.bent_bounds(mesh.get_aabb())
		return false
	var lap := Terrain.lap_at(start + CHUNK)
	var sign_z := Road.z_for_lap(lap)
	if not _course.scenic and not sign and lap > 1 and sign_z >= start and sign_z < start + CHUNK:
		var sign_position := Vector3(TerrainGrid.center_at(sign_z) + _course.drivable_half_width + 2.85, 0, start - sign_z)
		sign = LapSign.new(lap, _grid, sign_position)
		add_child(sign)
		return false
	var stop_lap := Terrain.lap_at(start)
	var stop_z := Road.stop_z(stop_lap)
	if not bus_stop and stop_z >= start and stop_z < start + CHUNK:
		bus_stop = BusStop.new()
		bus_stop.build(_course, stop_lap, start)
		add_child(bus_stop)
		return false
	if not population:
		population = Population.new()
		add_child(population)
		population.begin_build(_course, _index, _grid)
		return false
	if not population.advance_build(deadline_usec):
		return false
	_course = null
	_grid = null
	return true

func animate(run, stage) -> void:
	population.animate(run.time, stage.reduced_motion)
	if sign:
		sign.position.y = Terrain.ground_bend(sign.global_position, stage.camera)
	if bus_stop:
		bus_stop.animate(run, stage)

func refresh_sign(run) -> void:
	if is_instance_valid(sign):
		sign.refresh(run)
