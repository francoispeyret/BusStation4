extends RefCounted
## Le ruisseau est plus étroit qu’une maille du sol. Ses deux berges suivent
## la trajectoire à deux mètres d’intervalle et partagent le shader des lacs.

const Road := preload("res://arcade/road.gd")
const Median := preload("res://arcade/median.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const Oil := preload("res://view/biomes/oil_pigment.gd")
const STEP := 2
const WATER := Color("#158da6", Terrain.WATER_PIGMENT)
const BANK := Color("#eba473")

var side: int
var start: int
var end: int


func _init(plot) -> void:
	var lap := Terrain.lap_at(plot.start + plot.CHUNK * 0.5)
	var giant: bool = plot.run.giant_for_lap(lap).get("id") == "butterfly"
	var seed_ := hash(Vector2i(lap, 319))
	side = -1 if giant or seed_ % 2 == 0 else 1
	var offset := 414 if giant else 266 + seed_ % 284
	start = STEP * floori((Road.z_for_lap(lap) + offset) / STEP)
	end = start + (184 if giant else 104 + STEP * ((seed_ >> 10) % 70))


func clearance(z: int) -> float:
	var distance := minf(z - start, end - z)
	return 9.84 * smoothstep(-16.0, 0.0, distance)


func append_to(plot) -> void:
	var near := PackedVector3Array()
	var banks: SurfaceTool = plot.relief
	for z in range(maxi(start, plot.start), mini(end, plot.start + plot.CHUNK) + 1, STEP):
		var far := _bank(plot, z)
		if not near.is_empty():
			for i in range(far.size() - 1):
				var a := near[i]
				var b := far[i]
				var c := far[i + 1]
				var d := near[i + 1]
				if i == 2 or i == 3:
					var surface: SurfaceTool = plot.water_surface()
					surface.set_uv2(Vector2(Terrain.Water.CREEK, 0.0))
					surface.set_color(WATER)
					var left := Vector2(float(i == 3), 0.69)
					var right := Vector2(float(i == 2), 0.69)
					surface.set_uv(left)
					surface.add_vertex(a)
					surface.add_vertex(b)
					surface.set_uv(right)
					surface.add_vertex(c)
					surface.add_vertex(c)
					surface.add_vertex(d)
					surface.set_uv(left)
					surface.add_vertex(a)
				else:
					banks.set_uv(Vector2.ZERO)
					banks.set_normal((c - a).cross(b - a).normalized())
					Oil.add_face(banks, a, b, c, BANK)
					Oil.add_face(banks, a, c, d, BANK)
		near = far


func _bank(plot, z: int) -> PackedVector3Array:
	var edge: float = plot.run.drivable_half_width + Median.WIDENING * Median.factor(plot.run, z)
	var x := Road.road_x(z) + side * (edge + 2.85 + 0.84 * sin(z * 0.151) + 0.36 * cos(z * 0.29))
	var taper := smoothstep(0.0, 8.0, minf(z - start, end - z))
	var radius := taper * (1.04 + 0.19 * cos(z * 0.23))
	var crest := 0.13 + 0.08 * sin(z * 1.17)
	var y := lerpf(-0.09, 0.018, taper)
	var local: float = plot.start - z
	return PackedVector3Array([
		Vector3(x - radius - 0.67, -0.10, local), Vector3(x - radius - 0.19, crest, local),
		Vector3(x - radius, y, local), Vector3(x, y, local), Vector3(x + radius, y, local),
		Vector3(x + radius + 0.19, crest, local), Vector3(x + radius + 0.67, -0.10, local),
	])
