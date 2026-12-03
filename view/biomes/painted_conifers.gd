extends RefCounted

const PAINT := preload("res://view/biomes/course_paint.tres")
const LIGHT := Vector3(-0.49, 0.61, 0.62)
const CROWNS := {
	"hills": [Color("#23444e"), Color("#5e8b52"), Color("#b4c46c")],
	"forest": [Color("#16364b"), Color("#2d6d5e"), Color("#86ab7f")],
	"snow": [Color("#244252"), Color("#61858d"), Color("#e1eeea")],
}
const TRUNK := [Color("#443343"), Color("#715349"), Color("#aa7860")]
const SIDES := 5

static func make(biome: String, variant: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2141 + 177 * variant
	var breadth := 0.20 if biome == "forest" else 0.27
	var scale := 6.24 if biome == "snow" else 1.0
	var foliage: Array = CROWNS[biome]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(PAINT)
	var lean := Vector3(rng.randf_range(-0.067, 0.067), 0.0, rng.randf_range(-0.067, 0.067))
	for i in 4:
		var spin := i * TAU / 4.0
		var a := Vector3(0.028 * cos(spin), 0.0, 0.028 * sin(spin))
		var b := Vector3(-a.z, 0.0, a.x)
		var high := lean * 0.47 + Vector3.UP * 0.61
		_triangle(surface, a, b, high + b * 0.56, TRUNK, scale, 0.0)
		_triangle(surface, a, high + b * 0.56, high + a * 0.56, TRUNK, scale, 0.0)
	var sway := 0.15 if biome == "snow" else 0.18
	for tier in 4:
		var height := 0.22 + 0.164 * tier
		var phase := rng.randf_range(0.0, TAU)
		var core := lean * height + Vector3.UP * height
		var pivot := core + Vector3(rng.randf_range(-0.042, 0.042), 0.0, rng.randf_range(-0.042, 0.042))
		var upper := lean * (height + 0.25) + Vector3.UP * (height + 0.29)
		var lower := pivot - Vector3.UP * 0.047
		var radius := breadth * (1.0 - 0.20 * tier) * rng.randf_range(0.91, 1.07)
		var rim := PackedVector3Array()
		for i in SIDES:
			var spin := phase + TAU * float(i) / SIDES
			var branch := radius * rng.randf_range(0.77, 1.08)
			rim.append(pivot + Vector3(cos(spin) * branch, rng.randf_range(-0.022, 0.043), sin(spin) * branch))
		for i in SIDES:
			var j := (i + 1) % SIDES
			_triangle(surface, rim[i], rim[j], upper, foliage, scale, 0.44 if biome == "snow" else 0.03 * tier, sway)
			_triangle(surface, rim[j], rim[i], lower, foliage, scale, -0.21, sway)
	var mesh := surface.commit()
	mesh.set_meta(&"wind_reach", sway)
	return mesh

static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, palette: Array, scale: float, lift: float, sway := 0.0) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var tone := clampf(0.42 + 0.48 * normal.dot(LIGHT) + lift, 0.0, 1.0)
	var dark: Color = palette[0]
	var color := dark.lerp(palette[1], smoothstep(0.0, 0.64, tone)).lerp(palette[2], smoothstep(0.48, 1.0, tone))
	surface.set_normal(normal)
	surface.set_color(Color(color, 0.6))
	for point: Vector3 in [a, b, c]:
		surface.set_uv(Vector2(sway * smoothstep(0.25, 1.0, point.y), 6.0) if sway > 0 else Vector2.ZERO)
		surface.add_vertex(point * scale)
