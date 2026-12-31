extends RefCounted
## Dessine la chaussée, les marquages et les bordures. La grille de terrain
## donne le relief et le tracé des rues pour chaque rangée.

const City := preload("res://view/biomes/city_layout.gd")
const Village := preload("res://view/biomes/village_layout.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const TerrainGrid := preload("res://view/biomes/terrain_grid.gd")
const Oil := preload("res://view/biomes/oil_pigment.gd")
const Road := preload("res://arcade/road.gd")
const Median := preload("res://arcade/median.gd")
const BusStop := preload("res://view/bus_stop.gd")
const Toll := preload("res://arcade/toll.gd")
const BAND_WIDTH := float(TerrainGrid.STEP)
# UV.y distingue le marquage et le bitume quelle que soit leur couleur.
enum Finish { PLAIN, OIL, MARKING = 9, ASPHALT = 10 }
const EDGE_COLOR := Color("#f7db8c")
const LANE_COLOR := Color("#ffe7b8")
const CITY_ASPHALT := Color("#504f5a")
const CITY_SIDE_STREET := Color("#5b5963")
const CITY_WALK := Color("#b5ada8")
const CITY_CURB := Color("#8f8990")
const CITY_PAINT := Color("#e9e3d6")
const VILLAGE_STONE := Color("#cbc0aa")
const VILLAGE_SQUARE := Color("#bcb1a3")
const VILLAGE_DIRT := Color("#aa8161")
const VILLAGE_TRACK := Color("#896847")
const BRIDGE_EDGE := 6.70 + Road.LANE_WIDTH
const BRIDGE_UNDERSIDE := -0.62
const BRIDGE_DECK := Color("#a6afb1")
const RAILS := [[5.46, 6.65, 0.045, "#b5baae"], [6.20, 6.48, 0.08, "#92a7a3"],
	[6.24, 6.44, 0.64, "#809a99"], [6.20, 6.48, 1.30, "#b9cbbe"]]

var _surface: SurfaceTool
var _grid: TerrainGrid


func _init(grid: TerrainGrid, surface: SurfaceTool) -> void:
	_grid = grid
	_surface = surface


func append_row(local: int) -> void:
	var start := _grid.start
	var run = _grid.run
	var z := start + local
	var end := z + TerrainGrid.STEP
	var boundary := Road.z_for_lap(Terrain.lap_at(z) + 1)
	var road_near := Vector3(Road.road_x(z), 0, -local)
	var road_far := Vector3(Road.road_x(end), 0, -local - TerrainGrid.STEP)
	_surface.set_normal(Vector3.UP)
	var split := Vector2(_grid.median_rows.get(float(z), 0.0), _grid.median_rows.get(float(end), 0.0))
	if split != Vector2.ZERO:
		_median_road(road_near, road_far, z, split, run, Terrain.biome_at(z, run))
		return
	if boundary > z and boundary < end:
		var join := Vector3(Road.road_x(boundary), 0, start - boundary)
		_road(road_near, join, z, boundary, run)
		_road(join, road_far, boundary, end, run)
	else:
		_road(road_near, road_far, z, end, run)
	var gate_z: float = run.toll_z_at(z)
	var on_fork := end > gate_z + Toll.FORK_FROM and z < gate_z + Toll.FORK_TO
	if local % 12 == 0 and not on_fork \
			and (not _grid.city_crossing or local + 3.7 < City.CROSSWALK_NEAR or local > City.CROSSWALK_FAR + City.CROSSWALK_LENGTH):
		for i in range(1, run.lanes.size()):
			var x: float = i * Road.LANE_WIDTH - run.road_half_width
			_strip(road_near, road_near.lerp(road_far, 3.7 / 4.0),
				x - 0.08, x + 0.08, 0.015, LANE_COLOR, Finish.MARKING)

func _asphalt(theme: String, z: float) -> Color:
	var blend := _grid.transition
	if not blend:
		return CITY_ASPHALT if theme == "city" else Terrain.asphalt_color(theme)
	var start := CITY_ASPHALT if blend.before == "city" else Terrain.asphalt_color(blend.before)
	var end := CITY_ASPHALT if blend.after == "city" else Terrain.asphalt_color(blend.after)
	return start.lerp(end, smoothstep(-Terrain.TRANSITION, Terrain.TRANSITION, z - blend.marker))

func _road(a: Vector3, b: Vector3, from: float, to: float, run) -> void:
	var z := (from + to) * 0.5
	var theme := Terrain.biome_at(z, run)
	var gate_z: float = run.toll_z_at(z)
	if to > gate_z + Toll.FORK_FROM and from < gate_z + Toll.FORK_TO:
		_toll_road(a, b, from - gate_z, to - gate_z, run.road_half_width, theme)
		return
	if theme == "city":
		_city_road(a, b, from, to, run)
		return
	if theme == "village":
		_village_road(a, b, from, to, run)
		return
	var edge: float = run.road_half_width
	var drivable_edge: float = run.drivable_half_width
	var verge := edge + float(Terrain.SHOULDER.get(theme, 0.68))
	var soft := theme in Terrain.SOFT_SHOULDERS
	if not soft:
		_strip(a, b, -verge, verge, TerrainGrid.VERGE_Y, Terrain.VERGE[theme], Finish.OIL)
	_strip(a, b, -edge, edge, 0, _asphalt(theme, z), Finish.ASPHALT)
	# Relier la voie au quai sur l’accotement. Les trottoirs de ville et du
	# village et le tablier du pont ont déjà leur propre revêtement.
	if theme != "bridge":
		var marker := Terrain.lap_at(z)
		var stop := Road.stop_z(marker)
		if from < stop + TerrainGrid.BAY_END and to > stop - TerrainGrid.BAY_END:
			var side: int = run.stop_side(marker)
			var widths := Vector2(TerrainGrid.bay_width(from - stop), TerrainGrid.bay_width(to - stop))
			var border := Vector2.ONE * side * edge
			_tapered_strip(a, b, border, border + side * widths, Vector2.ZERO, _asphalt(theme, z), Finish.ASPHALT)
	if theme == "bridge":
		var outer := BRIDGE_EDGE + edge - Road.ROAD_HALF_WIDTH
		_surface.set_normal(Vector3.DOWN)
		_strip(a, b, -outer, outer, BRIDGE_UNDERSIDE, BRIDGE_DECK.darkened(0.31), Finish.OIL)
		_surface.set_normal(Vector3.UP)
	for side: float in [-1.0, 1.0]:
		var x := side * (edge - 0.18)
		_strip(a, b, x - 0.055, x + 0.055, 0.013, EDGE_COLOR, Finish.MARKING)
		if not soft and verge < drivable_edge:
			var outer := side * drivable_edge
			_strip(a, b, minf(side * verge, outer), maxf(side * verge, outer), TerrainGrid.SHOULDER_Y,
				Terrain.shoulder_color_at(outer, z, run), Finish.OIL)
		if theme == "bridge":
			var widening := edge - Road.ROAD_HALF_WIDTH
			var deck_edge := side * (BRIDGE_EDGE + widening)
			_strip(a, b, minf(side * verge, deck_edge), maxf(side * verge, deck_edge), -0.017, BRIDGE_DECK, Finish.OIL)
			_long_face(a, b, deck_edge, -0.017, BRIDGE_UNDERSIDE, BRIDGE_DECK.darkened(0.18), side)
			# Le quai élargit le tablier sur la rive desservie.
			var lap := Terrain.lap_at(z)
			if side == run.stop_side(lap):
				var span := BusStop.platform_span(Road.stop_z(lap), side)
				if from < span.y and to > span.x:
					continue
			for rail in RAILS:
				var u: float = side * (rail[0] + Road.LANE_WIDTH + widening)
				var v: float = side * (rail[1] + Road.LANE_WIDTH + widening)
				var top: float = rail[2]
				var pigment := Color(rail[3])
				_strip(a, b, minf(u, v), maxf(u, v), top, pigment, Finish.OIL)
				_long_face(a, b, u, top, top - 0.069, pigment, -side)
				_long_face(a, b, v, top, top - 0.069, pigment, side)

func _median_road(a: Vector3, b: Vector3, z: int, split: Vector2, run, theme: String) -> void:
	var bank := split * Median.HALF_WIDTH
	var inner := split * Median.INNER_EDGE
	var outer := Vector2(Median.road_edge(run, split.x), Median.road_edge(run, split.y))
	var top := split * TerrainGrid.MEDIAN_Y
	var shoulder := Vector2.ONE * TerrainGrid.SHOULDER_Y
	var turf := Terrain.surface(theme, 0.0, z, Vector3.UP, TerrainGrid.sample(0, z, 913))
	_tapered_strip(a, b, -bank, bank, top, turf, Finish.OIL)
	for side: float in [-1.0, 1.0]:
		_tapered_wall(a, b, side * bank, shoulder, top, side, turf.darkened(0.25))
		_tapered_strip(a, b, side * bank, side * inner, shoulder, Terrain.VERGE[theme], Finish.OIL)
		_tapered_strip(a, b, side * inner, side * outer, Vector2.ZERO, Terrain.asphalt_color(theme), Finish.ASPHALT)
		# La ligne intérieure naît en pointe et s'efface à la jonction.
		var paint := Vector2.ONE * 0.013
		_tapered_strip(a, b, side * (inner + split * 0.125), side * (inner + split * 0.235),
			paint, EDGE_COLOR, Finish.MARKING)
		_tapered_strip(a, b, side * (outer - Vector2.ONE * 0.235), side * (outer - Vector2.ONE * 0.125),
			paint, EDGE_COLOR, Finish.MARKING)
		if z % 12 == 0:
			# Les pointillés suivent le bord extérieur jusque dans le raccord.
			var dash := outer - Vector2.ONE * Road.LANE_WIDTH
			var fraction := 3.7 / TerrainGrid.STEP
			dash.y = lerpf(dash.x, dash.y, fraction)
			_tapered_strip(a, a.lerp(b, fraction), side * (dash - Vector2.ONE * 0.08),
				side * (dash + Vector2.ONE * 0.08), Vector2.ONE * 0.015, LANE_COLOR, Finish.MARKING)


func _toll_road(a: Vector3, b: Vector3, from: float, to: float, half_width: float, theme: String) -> void:
	var split := Vector2(Toll.fork(from), Toll.fork(to))
	var inner := split * Toll.INNER_EDGE
	var outer := Vector2.ONE * half_width + split * Toll.WIDENING
	var height := split * Toll.MEDIAN_HEIGHT
	var curb := Vector2(minf(inner.x, 0.23), minf(inner.y, 0.23))
	var turf := Color("#a3ac70") if theme != "snow" else Color("#cbdde1")
	var asphalt := Terrain.asphalt_color(theme)
	if theme == "bridge":
		var deck := outer + Vector2.ONE * (BRIDGE_EDGE - Road.ROAD_HALF_WIDTH) + 1.48 * split
		_tapered_strip(a, b, -deck, deck, Vector2.ONE * -0.035, BRIDGE_DECK)
		for side: float in [-1.0, 1.0]:
			_tapered_wall(a, b, side * deck, Vector2.ONE * BRIDGE_UNDERSIDE, Vector2.ONE * -0.035,
				side, BRIDGE_DECK.darkened(0.18))
	_tapered_strip(a, b, -inner + curb, inner - curb, height, turf)
	for side: float in [-1.0, 1.0]:
		_tapered_strip(a, b, side * outer, side * (outer + split * 0.73),
			Vector2(-0.02, -0.02), Color("#a19d90"))
		_tapered_strip(a, b, side * inner, side * outer, Vector2.ZERO, asphalt, Finish.ASPHALT)
		_tapered_strip(a, b, side * (inner - curb), side * inner, height, Color("#c5c6b6"))
		_tapered_wall(a, b, side * inner, Vector2.ZERO, height, side, Color("#8d9183"))
		if minf(inner.x, inner.y) >= 0.62:
			_toll_rail(a, b, side, inner - Vector2.ONE * 0.40, height)
		var outer_line := outer - Vector2.ONE * 0.19
		_tapered_strip(a, b, side * (outer_line - Vector2.ONE * 0.07), side * (outer_line + Vector2.ONE * 0.07),
			Vector2.ONE * 0.017, EDGE_COLOR, Finish.MARKING)
		if minf(inner.x, inner.y) > 0.30:
			var inner_line := inner + Vector2.ONE * 0.18
			_tapered_strip(a, b, side * (inner_line - Vector2.ONE * 0.07), side * (inner_line + Vector2.ONE * 0.07),
				Vector2.ONE * 0.017, EDGE_COLOR, Finish.MARKING)
		if from < -4.5 and to > -5.0:
			var near := clampf(inverse_lerp(from, to, -5.0), 0.0, 1.0)
			var far := clampf(inverse_lerp(from, to, -4.5), 0.0, 1.0)
			_strip(a.lerp(b, near), a.lerp(b, far), minf(side * (inner.x + 0.34), side * (outer.x - 0.36)),
				maxf(side * (inner.x + 0.34), side * (outer.x - 0.36)), 0.019, LANE_COLOR, Finish.MARKING)
		elif posmod(floori(-a.z / TerrainGrid.STEP), 3) == 0:
			var center := (inner + outer) * 0.5
			_tapered_strip(a, b, side * (center - Vector2.ONE * 0.075), side * (center + Vector2.ONE * 0.075),
				Vector2.ONE * 0.016, LANE_COLOR, Finish.MARKING)


func _toll_rail(a: Vector3, b: Vector3, side: float, rail: Vector2, height: Vector2) -> void:
	var top := height + Vector2.ONE * 0.57
	var near_edge := side * (rail + Vector2.ONE * 0.065)
	var far_edge := side * (rail - Vector2.ONE * 0.065)
	_tapered_strip(a, b, near_edge, far_edge, top, Color("#b6c2bf"))
	_tapered_wall(a, b, near_edge, top - Vector2.ONE * 0.13, top, side, Color("#8d9b9d"))
	_tapered_wall(a, b, far_edge, top - Vector2.ONE * 0.13, top, -side, Color("#838f90"))
	# Un montant court à chaque bord de la facette de chaussée.
	var tip := a.lerp(b, 0.041)
	var post := Vector2(near_edge.x, lerpf(near_edge.x, near_edge.y, 0.041))
	_tapered_wall(a, tip, post, Vector2.ONE * height.x, Vector2.ONE * (top.x - 0.10), side, Color("#879390"))


func _tapered_wall(a: Vector3, b: Vector3, edge: Vector2, base: Vector2, top: Vector2, side: float, color: Color) -> void:
	var near_top := a + Vector3(edge.x, top.x, 0.0)
	var far_top := b + Vector3(edge.y, top.y, 0.0)
	var near_base := a + Vector3(edge.x, base.x, 0.0)
	var far_base := b + Vector3(edge.y, base.y, 0.0)
	_surface.set_normal(-(near_top - near_base).cross(far_top - near_top).normalized() * side)
	if side > 0.0:
		_quad(near_top, near_base, far_base, far_top, color)
	else:
		_quad(near_top, far_top, far_base, near_base, color)
	_surface.set_normal(Vector3.UP)


func _tapered_strip(a: Vector3, b: Vector3, edge_a: Vector2, edge_b: Vector2, heights: Vector2,
		color: Color, finish := Finish.PLAIN) -> void:
	var left := edge_a.min(edge_b)
	var right := edge_a.max(edge_b)
	var width := right - left
	var segments := maxi(1, ceili(maxf(width.x, width.y) / BAND_WIDTH))
	for i in segments:
		var low := left + width * (float(i) / segments)
		var high := left + width * (float(i + 1) / segments)
		_quad(a + Vector3(low.x, heights.x, 0), a + Vector3(high.x, heights.x, 0),
			b + Vector3(high.y, heights.y, 0), b + Vector3(low.y, heights.y, 0), color, finish)


func _village_road(a: Vector3, b: Vector3, from: float, to: float, run) -> void:
	var local := from - _grid.start
	var end := to - _grid.start
	var layout := _grid.village
	if layout.has_path(-1) or layout.has_path(1):
		for cut: float in [Village.CROSS - Village.CROSS_HALF, Village.CROSS - Village.TRACK_OUTER,
				Village.CROSS - Village.TRACK_INNER, Village.CROSS + Village.TRACK_INNER,
				Village.CROSS + Village.TRACK_OUTER, Village.CROSS + Village.CROSS_HALF]:
			if cut > local + 0.00001 and cut < end - 0.00001:
				var join := a.lerp(b, (cut - local) / (end - local))
				_village_road(a, join, from, _grid.start + cut, run)
				_village_road(join, b, _grid.start + cut, to, run)
				return
	var edge: float = run.road_half_width
	var curb: float = run.drivable_half_width
	var middle := 0.5 * (local + end)
	_strip(a, b, -edge, edge, 0.0, _asphalt("village", (from + to) * 0.5), Finish.ASPHALT)
	for side: int in [-1, 1]:
		if layout.in_path(side, middle):
			var track := absf(middle - Village.CROSS)
			var color := VILLAGE_TRACK if track > Village.TRACK_INNER and track < Village.TRACK_OUTER else VILLAGE_DIRT
			_village_path(a, b, from, to, side, edge, curb + layout.path_depth(side), color)
			continue
		var shoulder := VILLAGE_STONE if layout.built_up(side) else Terrain.VERGE["village"].lerp(Color("#9e9a72"), 0.54)
		_strip(a, b, minf(side * edge, side * curb), maxf(side * edge, side * curb),
			TerrainGrid.VERGE_Y, shoulder, Finish.OIL)
		var line := side * (edge - 0.18)
		_strip(a, b, line - 0.045, line + 0.045, 0.013, EDGE_COLOR, Finish.MARKING)
		if not layout.built_up(side):
			continue
		var back := curb + Village.WALK_WIDTH
		_strip(a, b, minf(side * curb, side * back), maxf(side * curb, side * back),
			Village.WALK_TOP, VILLAGE_STONE, Finish.OIL)
		_long_face(a, b, curb * side, Village.WALK_TOP, TerrainGrid.VERGE_Y, VILLAGE_STONE.darkened(0.20), side)
		if layout.square(side):
			var begin := maxf(local, Village.SQUARE_FROM)
			var finish := minf(end, Village.SQUARE_TO)
			if begin < finish:
				var sa := a.lerp(b, (begin - local) / (end - local))
				var sb := a.lerp(b, (finish - local) / (end - local))
				var plaza_edge := side * (curb + Village.SQUARE_DEPTH)
				_strip(sa, sb, minf(side * back, plaza_edge), maxf(side * back, plaza_edge),
					Village.WALK_TOP, VILLAGE_SQUARE, Finish.OIL)

func _village_path(a: Vector3, b: Vector3, from: float, to: float,
		side: int, edge: float, end: float, color: Color) -> void:
	var width := ceili((end - edge) / 3.0)
	var near := a + Vector3(side * edge, -0.005, 0.0)
	var far := b + Vector3(side * edge, -0.005, 0.0)
	for i in range(1, width + 1):
		var offset := side * lerpf(edge, end, float(i) / width)
		var c := a + Vector3(offset, 0.0, 0.0)
		var d := b + Vector3(offset, 0.0, 0.0)
		var clearance := lerpf(0.082, 0.155, smoothstep(25.0, 53.0, absf(offset)))
		c.y = maxf(-0.005, _grid.height(c.x, from, false) + clearance)
		d.y = maxf(-0.005, _grid.height(d.x, to, false) + clearance)
		var pigment := color.lerp(VILLAGE_DIRT, smoothstep(0.74, 1.0, float(i) / width) * 0.62)
		if side > 0:
			_quad(near, c, d, far, pigment, Finish.OIL)
		else:
			_quad(c, near, far, d, pigment, Finish.OIL)
		near = c
		far = d

func _city_road(a: Vector3, b: Vector3, from: float, to: float, run) -> void:
	var local := from - _grid.start
	var length := to - from
	# Les bords de rue tombent parfois au milieu d'une rangée du terrain.
	if _grid.city_crossing:
		for cut in [City.CROSS_FROM, City.CROSS_TO]:
			if cut > local and cut < local + length:
				var join := a.lerp(b, (cut - local) / length)
				_city_road(a, join, from, from + cut - local, run)
				_city_road(join, b, from + cut - local, to, run)
				return
	var road_edge: float = run.road_half_width
	var curb: float = run.drivable_half_width
	var wide := City.widening(run)
	var world_a := Vector3(0, 0, a.z)
	var world_b := Vector3(0, 0, b.z)
	if _grid.city_crossing and local >= City.CROSS_FROM and local < City.CROSS_TO:
		_strip(world_a, world_b, -City.EDGE - wide, City.EDGE + wide, 0.0, CITY_SIDE_STREET, Finish.ASPHALT)
		_strip(a, b, -curb, curb, 0.003, _asphalt("city", from + 0.5 * length), Finish.ASPHALT)
		_city_cross_street_paint(a, b, world_a, world_b, local, length, curb, wide)
		return
	_strip(a, b, -curb, curb, 0.0, _asphalt("city", from + 0.5 * length), Finish.ASPHALT)
	for side: int in [-1, 1]:
		_city_walk(a, b, side * curb, side * (curb + City.BOULEVARD_SIDEWALK))
		var edge := side * (road_edge + 0.08)
		if not _grid.city_crossing or local < City.CROSSWALK_NEAR - 2.0 or local >= City.CROSSWALK_FAR + City.CROSSWALK_LENGTH:
			_strip(a, b, edge - 0.05, edge + 0.05, 0.013, CITY_PAINT, Finish.MARKING)
		for avenue: float in City.AVENUES:
			var center := side * (avenue + wide)
			var left := center - City.AVENUE_HALF_WIDTH
			var right := center + City.AVENUE_HALF_WIDTH
			_strip(world_a, world_b, left, right, 0.0, CITY_SIDE_STREET, Finish.ASPHALT)
			_city_walk(world_a, world_b, left, left - City.SIDEWALK_WIDTH)
			_city_walk(world_a, world_b, right, right + City.SIDEWALK_WIDTH)
			if fposmod(local + 0.001, 12.0) < 4.0:
				_strip(world_a, world_b, center - 0.07, center + 0.07, 0.014, LANE_COLOR, Finish.MARKING)
		if _grid.city_plaza == side:
			var begin := maxf(local, City.PLAZA_FROM)
			var end := minf(local + length, City.PLAZA_TO)
			if begin < end:
				var pa := a.lerp(b, (begin - local) / length)
				var pb := a.lerp(b, (end - local) / length)
				_strip(pa, pb, minf(side * (curb + City.BOULEVARD_SIDEWALK), side * (curb + City.PLAZA_FAR)),
					maxf(side * (curb + City.BOULEVARD_SIDEWALK), side * (curb + City.PLAZA_FAR)), City.SIDEWALK_TOP, Color("#c5afa4"))
	if _grid.city_crossing:
		for crosswalk in [City.CROSSWALK_NEAR, City.CROSSWALK_FAR]:
			var begin := maxf(local, crosswalk)
			var end := minf(local + length, crosswalk + City.CROSSWALK_LENGTH)
			if begin >= end:
				continue
			var ca := a.lerp(b, (begin - local) / length)
			var cb := a.lerp(b, (end - local) / length)
			var bars := floori((2.0 * curb - 0.8) / 1.08)
			for i in bars:
				var x := (i - 0.5 * (bars - 1)) * 1.08
				_strip(ca, cb, x - 0.30, x + 0.30, 0.026, CITY_PAINT, Finish.MARKING)

func _city_walk(a: Vector3, b: Vector3, curb: float, back: float) -> void:
	var left := minf(curb, back)
	var right := maxf(curb, back)
	_strip(a, b, left, right, City.SIDEWALK_TOP, CITY_WALK)
	_long_face(a, b, curb, City.SIDEWALK_TOP, -0.035, CITY_CURB, -signf(back - curb))
	var inset := curb + 0.26 * signf(back - curb)
	var seam := CITY_CURB.lerp(CITY_WALK, 0.48)
	_strip(a, b, inset - 0.027, inset + 0.027, City.SIDEWALK_TOP + 0.014, seam)
	if fposmod(-a.z + 0.001, BAND_WIDTH) < 0.002:
		_strip(a, a.lerp(b, minf(1.0, 0.035 / (a.z - b.z))), left, right, City.SIDEWALK_TOP + 0.014, seam)

func _city_cross_street_paint(a: Vector3, b: Vector3, wa: Vector3, wb: Vector3,
		local: float, length: float, curb: float, wide: float) -> void:
	# Les bandes suivent les trottoirs et restent à l'extérieur des voies du bus.
	for bar in 10:
		var z := City.CROSS_FROM + 0.68 + bar * 1.13
		var begin := maxf(local, z)
		var end := minf(local + length, z + 0.55)
		if begin >= end:
			continue
		var u := (begin - local) / length
		var v := (end - local) / length
		for side: int in [-1, 1]:
			var x := side * (curb + 0.52)
			var y := side * (curb + 3.03)
			_strip(a.lerp(b, u), a.lerp(b, v), minf(x, y), maxf(x, y), 0.025, CITY_PAINT, Finish.MARKING)
			for avenue: float in City.AVENUES:
				for corner: int in [-1, 1]:
					var lip := side * (avenue + wide) + corner * (City.AVENUE_HALF_WIDTH + 0.45)
					var outer := lip + corner * 1.92
					_strip(wa.lerp(wb, u), wa.lerp(wb, v),
						minf(lip, outer), maxf(lip, outer), 0.025, CITY_PAINT, Finish.MARKING)
	for stripe in [31.78, 32.05]:
		var begin := maxf(local, stripe)
		var end := minf(local + length, stripe + 0.09)
		if begin >= end:
			continue
		var u := (begin - local) / length
		var v := (end - local) / length
		for side: int in [-1, 1]:
			var inner := curb + 4.4
			for i in City.AVENUES.size():
				var avenue: float = City.AVENUES[i] + wide
				var outer := side * (avenue - City.AVENUE_HALF_WIDTH - 3.1)
				var base_a := a if i == 0 else wa
				var base_b := b if i == 0 else wb
				var from_a := base_a.lerp(base_b, u) + Vector3(side * inner, 0.0, 0.0)
				var from_b := base_a.lerp(base_b, v) + Vector3(side * inner, 0.0, 0.0)
				var to_a := wa.lerp(wb, u) + Vector3(outer, 0.0, 0.0)
				if side > 0:
					_strip(from_a, from_b, 0.0, to_a.x - from_a.x, 0.018, LANE_COLOR, Finish.MARKING)
				else:
					_strip(from_a, from_b, to_a.x - from_a.x, 0.0, 0.018, LANE_COLOR, Finish.MARKING)
				inner = avenue + City.AVENUE_HALF_WIDTH + 3.1

func _long_face(a: Vector3, b: Vector3, x: float, top: float, bottom: float, color: Color, side: float) -> void:
	var near_top := a + Vector3(x, top, 0)
	var far_top := b + Vector3(x, top, 0)
	var near_foot := a + Vector3(x, bottom, 0)
	var far_foot := b + Vector3(x, bottom, 0)
	var normal := (near_top - near_foot).cross(far_top - near_top).normalized()
	_surface.set_normal(-normal * side)
	if side > 0.0:
		_quad(near_top, near_foot, far_foot, far_top, color, Finish.OIL)
	else:
		_quad(near_top, far_top, far_foot, near_foot, color, Finish.OIL)
	_surface.set_normal(Vector3.UP)

func _strip(a: Vector3, b: Vector3, l: float, r: float, y: float,
		color: Color, finish := Finish.PLAIN) -> void:
	# Les grandes bandes s'enfoncent sous le terrain quand le shader courbe leurs sommets.
	# Reprendre les subdivisions du terrain proche pour suivre sa courbure.
	var left := l
	while left < r:
		var right := minf(r, (floorf(left / BAND_WIDTH) + 1.0) * BAND_WIDTH)
		_quad(a + Vector3(left, y, 0), a + Vector3(right, y, 0),
			b + Vector3(right, y, 0), b + Vector3(left, y, 0), color, finish)
		left = right

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		color: Color, finish := Finish.PLAIN) -> void:
	if finish == Finish.OIL:
		_surface.set_uv(Vector2.ZERO)
		Oil.add_face(_surface, a, c, b, color)
		Oil.add_face(_surface, a, d, c, color)
		return
	_surface.set_uv(Vector2(0, finish))
	_surface.set_uv2(Vector2.ZERO)
	_surface.set_color(color)
	_surface.add_vertex(a)
	_surface.add_vertex(c)
	_surface.add_vertex(b)
	_surface.add_vertex(a)
	_surface.add_vertex(d)
	_surface.add_vertex(c)
