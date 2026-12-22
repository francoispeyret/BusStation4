extends RefCounted

const RADIUS := preload("res://arcade/bosses/surfer.gd").BALL_RADIUS
const RIBS := 30
const RINGS := 12
const PANELS := [Color("#ff7547"), Color("#fff0ad"), Color("#21bad8"),
	Color("#ff7547"), Color("#fff0ad"), Color("#21bad8")]

static var _projectile: ArrayMesh
static var _pickup: ArrayMesh


static func projectile() -> ArrayMesh:
	if _projectile == null:
		_projectile = _build(Vector3.ZERO)
	return _projectile


static func pickup() -> ArrayMesh:
	if _pickup == null:
		_pickup = _build(Vector3.UP * 0.94)
	return _pickup


static func _build(center: Vector3) -> ArrayMesh:
	var ball := SurfaceTool.new()
	ball.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.47
	paint.emission_enabled = true
	paint.emission = Color("#b2b9bc")
	paint.emission_energy_multiplier = 0.15
	ball.set_material(paint)
	for rib in RIBS:
		for ring in RINGS:
			var color: Color = PANELS[floori(float(rib) * PANELS.size() / RIBS)]
			if ring == 0 or ring == RINGS - 1:
				color = Color("#fff2cd")
			elif rib % 5 == 0:
				color = color.darkened(0.12)
			ball.set_color(color)
			var a := _normal(rib, ring)
			var b := _normal(rib + 1, ring)
			var c := _normal(rib + 1, ring + 1)
			var d := _normal(rib, ring + 1)
			for normal: Vector3 in [a, d, b, b, d, c]:
				ball.set_normal(normal)
				ball.add_vertex(center + normal * RADIUS)
	return ball.commit()


static func _normal(rib: int, ring: int) -> Vector3:
	var turn := TAU * float(rib) / RIBS + 0.40 * sin(PI * float(ring) / RINGS)
	var arc := PI * float(ring) / RINGS
	return Vector3(sin(arc) * cos(turn), cos(arc), sin(arc) * sin(turn))
