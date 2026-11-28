extends SubViewport
## Une couronne de flammes en volume, composée derrière le cadran du HUD.

const FIRE_SHADER := preload("res://ui/dial_fire.gdshader")
const FRAME := Rect2(-106, -149, 212, 212)
const FLAT_FRAME := Rect2(-128, -154, 256, 184)
const OUTER_HEIGHTS := [27, 43, 30, 58, 32, 46, 64, 35, 52, 28, 54, 36, 47, 24]
const FLAT_HEIGHTS := [43, 65, 86, 110, 89, 120, 76, 102, 73, 65, 43]
const RINGS := 12
const SIDES := 10

var supersampling := 2
var flat_base := false
var _fire := ShaderMaterial.new()
var _last_time := -1.0

func _ready() -> void:
	var frame := FLAT_FRAME if flat_base else FRAME
	size = Vector2i(frame.size * supersampling)
	transparent_bg = true
	world_3d = World3D.new()
	gui_disable_input = true
	render_target_update_mode = SubViewport.UPDATE_DISABLED

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = frame.size.y
	camera.position = Vector3(0, -frame.get_center().y, 180)
	add_child(camera)

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1521
	if flat_base:
		_add_flame_row(surface, rng)
	else:
		_add_flame_crown(surface, rng)

	_fire.shader = FIRE_SHADER
	var crown := MeshInstance3D.new()
	crown.mesh = surface.commit()
	crown.material_override = _fire
	crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(crown)

func _add_flame_crown(surface: SurfaceTool, rng: RandomNumberGenerator) -> void:
	var first := 0
	# Les flammes longues passent derrière les racines plus courtes et plus chaudes.
	for layer in 2:
		var count := OUTER_HEIGHTS.size() if layer == 0 else 10
		for i in count:
			var angle := lerpf(-1.99, 1.99, (i + 0.5 * layer) / float(count - 1 + layer))
			angle += rng.randf_range(-0.075, 0.075)
			var height: float = OUTER_HEIGHTS[i] if layer == 0 else rng.randf_range(17, 35)
			var radial := Vector2(sin(angle), cos(angle))
			var base := radial * (70.5 + 1.5 * layer)
			var reach := Vector2(radial.x * (15.0 - 5.0 * layer) + rng.randf_range(-7.0, 8.0), height)
			_add_plume(surface, rng, base, reach, layer, first)
			first += (RINGS + 1) * SIDES
	for i in 11:
		var angle := lerpf(-1.75, 1.75, i / 10.0)
		var origin := Vector3(sin(angle) * 85.0, cos(angle) * 79.0 + 5.0, 8.0)
		_add_ember(surface, rng, origin, first)
		first += 6

func _add_flame_row(surface: SurfaceTool, rng: RandomNumberGenerator) -> void:
	var first := 0
	for layer in 2:
		var count := FLAT_HEIGHTS.size() - layer
		for i in count:
			var spread := (i + 0.5 * layer) / float(FLAT_HEIGHTS.size() - 1)
			var x := lerpf(-92.0, 92.0, spread) + rng.randf_range(-3.5, 3.5)
			var base := Vector2(x, -3.0 - 9.0 * absf(2.0 * spread - 1.0))
			var height: float = FLAT_HEIGHTS[i] if layer == 0 else rng.randf_range(32.0, 53.0)
			var reach := Vector2(x * 0.17 + rng.randf_range(-13.0, 13.0), height)
			_add_plume(surface, rng, base, reach, layer, first)
			first += (RINGS + 1) * SIDES
	for i in 19:
		var x := lerpf(-104.0, 104.0, i / 18.0)
		var origin := Vector3(x, rng.randf_range(36.0, 88.0), 16.0)
		_add_ember(surface, rng, origin, first)
		first += 6

func render_at(seconds: float) -> void:
	if seconds == _last_time:
		return
	_last_time = seconds
	_fire.set_shader_parameter("fire_time", seconds)
	render_target_update_mode = SubViewport.UPDATE_ONCE

func _add_plume(surface: SurfaceTool, rng: RandomNumberGenerator, base: Vector2, reach: Vector2, layer: int, first: int) -> void:
	var across := Vector2(reach.y, -reach.x).normalized()
	var radius := rng.randf_range(12.5, 18.0)
	var bend := rng.randf_range(-8.5, 8.5)
	var phase := rng.randf_range(0, TAU)
	for ring in RINGS + 1:
		var t := ring / float(RINGS)
		var center := base + reach * t + across * bend * sin(t * 5.2 + phase * 0.45) * t
		var width := radius * (1.0 - t) * (1.16 + 0.19 * sin(t * TAU + phase))
		for side in SIDES:
			var phi := TAU * side / SIDES + 0.22 * t
			var outward := Vector3(across.x * cos(phi), across.y * cos(phi), sin(phi))
			var pos := Vector3(center.x, center.y, layer * 10.0) + outward * width
			surface.set_normal(outward)
			surface.set_uv(Vector2(cos(phi), t))
			surface.set_uv2(Vector2(phase, float(layer)))
			surface.add_vertex(pos)
	_append_ring_indices(surface, first, RINGS, SIDES)

func _append_ring_indices(surface: SurfaceTool, first: int, rings: int, sides: int) -> void:
	for ring in rings:
		for side in sides:
			var a := first + ring * sides + side
			var b := first + ring * sides + (side + 1) % sides
			surface.add_index(a)
			surface.add_index(b)
			surface.add_index(b + sides)
			surface.add_index(a)
			surface.add_index(b + sides)
			surface.add_index(a + sides)

func _add_ember(surface: SurfaceTool, rng: RandomNumberGenerator, origin: Vector3, first: int) -> void:
	var phase := rng.randf_range(0, TAU)
	for axis in [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD, Vector3.UP]:
		# Le shader anime la taille autour de cette origine sans déplacer les autres braises.
		surface.set_normal(axis)
		surface.set_uv(Vector2.ZERO)
		surface.set_uv2(Vector2(phase, 2.0))
		surface.add_vertex(origin + axis)
	for side in 4:
		var a := first + 1 + side
		var b := first + 1 + (side + 1) % 4
		surface.add_index(first)
		surface.add_index(a)
		surface.add_index(b)
		surface.add_index(b)
		surface.add_index(a)
		surface.add_index(first + 5)
