extends Node3D
## La vitre suit le car. Ses éclats poursuivent leur trajectoire depuis le point du choc.

const CENTRE := Vector3(0, 0.60, -0.63)
const OUTLINE: Array[Vector3] = [
	Vector3(0, 1.10, -0.46), Vector3(0.38, 1.04, -0.36),
	Vector3(0.69, 0.82, 0.10), Vector3(0.68, 0.48, 0.12),
	Vector3(0.44, 0.25, -0.24), Vector3(0, 0.12, -0.44),
	Vector3(-0.44, 0.25, -0.24), Vector3(-0.68, 0.48, 0.12),
	Vector3(-0.69, 0.82, 0.10), Vector3(-0.38, 1.04, -0.36),
]
const RIM := Color(0.65, 1.0, 0.96, 0.97)
const RIM_SIDE := Color(0.14, 0.63, 0.70, 0.68)
const RIM_BEVEL := Color(0.30, 0.87, 0.88, 0.72)
# La teinte multiplie le cyan du verre et préserve le contraste entre ses facettes.
const GOLD := Color(4.6, 0.81, 0.085)

var _panel: MeshInstance3D
var _burst := Node3D.new()
var _shards: Array[MeshInstance3D] = []
var _shard_centres := PackedVector3Array()
var _shard_paint := _glass_paint()


func _ready() -> void:
	_panel = make_panel()
	for i in OUTLINE.size():
		var a := OUTLINE[i]
		var b := OUTLINE[(i + 1) % OUTLINE.size()]
		var centre := (CENTRE + a + b) / 3.0
		_shard_centres.append(centre)
		var piece := SurfaceTool.new()
		piece.begin(Mesh.PRIMITIVE_TRIANGLES)
		_sector(piece, CENTRE - centre, a - centre, b - centre, _tint(i))
		var shard := MeshInstance3D.new()
		shard.mesh = piece.commit()
		shard.material_override = _shard_paint
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_burst.add_child(shard)
		_shards.append(shard)
	add_child(_panel)
	add_child(_burst)
	_panel.hide()
	_burst.hide()


static func make_panel() -> MeshInstance3D:
	var whole := SurfaceTool.new()
	whole.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in OUTLINE.size():
		_sector(whole, CENTRE, OUTLINE[i], OUTLINE[(i + 1) % OUTLINE.size()], _tint(i))
	var panel := MeshInstance3D.new()
	panel.mesh = whole.commit()
	panel.material_override = _glass_paint()
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return panel


static func _tint(index: int) -> Color:
	return Color(0.20, 0.86, 0.89, 0.28 + 0.10 * (index % 2))


func render_run(run, coach: Node3D, model: Dictionary, reduced_motion: bool) -> void:
	_panel.visible = run.shield_active
	_burst.hide()
	if _panel.visible:
		_panel.global_transform = coach.global_transform * _mount(model)
		_panel.material_override.albedo_color = GOLD if run.super_shield_charges > 0 else Color.WHITE
	for i in range(run.impacts.size() - 1, -1, -1):
		var impact: Dictionary = run.impacts[i]
		if impact.type == "shield_used":
			_shatter(run, model, impact, reduced_motion)
			break


func _shatter(run, model: Dictionary, impact: Dictionary, reduced_motion: bool) -> void:
	var age: float = run.time - impact.start
	var progress: float = age / impact.duration
	if progress < 0.0 or progress >= 1.0:
		return
	# Les morceaux partent avec l’élan du bus et ralentissent avant de disparaître.
	var drift: Vector2 = impact.velocity * (age * (1.0 - 0.62 * progress))
	var origin := Vector3(impact.x + drift.x, impact.height + 0.04, run.road_z - impact.z - drift.y)
	var pose := Transform3D(Basis(Vector3.UP, -impact.yaw), origin)
	_burst.transform = pose * _mount(model)
	var spread := 0.15 + (0.62 if reduced_motion else 2.1) * (1.0 - pow(1.0 - progress, 2.4))
	var fall := progress * (0.13 - 0.81 * progress)
	var shrink := lerpf(0.94, 0.64, progress)
	for i in _shards.size():
		var shard := _shards[i]
		var centre := _shard_centres[i]
		var push := spread * (0.86 + 0.15 * (i % 3))
		shard.position = centre + Vector3((centre.x - CENTRE.x) * push,
			(centre.y - CENTRE.y) * push + fall, -0.55 * push)
		shard.rotation = Vector3.ZERO if reduced_motion else progress * Vector3(2.1 - (i % 3) * 1.3,
			2.8 * signf(centre.x), (0.6 + 0.32 * (i % 4)) * -signf(centre.x))
		shard.scale = Vector3.ONE * shrink
	var tint := GOLD if impact.get("golden", false) else Color.WHITE
	_shard_paint.albedo_color = Color(tint, 1.0 - smoothstep(0.23, 1.0, progress))
	_burst.show()


static func _mount(model: Dictionary) -> Transform3D:
	var size := Vector3(model.width, model.height, 1.0)
	var nose := Vector3(0, 0.10, -float(model.headlamp[2]) - 0.72)
	return Transform3D(Basis.from_scale(size), nose)


static func _glass_paint() -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	return paint


static func _sector(surface: SurfaceTool, centre: Vector3, a: Vector3, b: Vector3, tint: Color) -> void:
	var inner_a := a.lerp(centre, 0.065)
	var inner_b := b.lerp(centre, 0.065)
	var lip_a := a.lerp(centre, 0.032) + Vector3.FORWARD * 0.14
	var lip_b := b.lerp(centre, 0.032) + Vector3.FORWARD * 0.14
	_triangle(surface, centre, inner_a, inner_b, tint)
	_triangle(surface, inner_a, a, b, RIM)
	_triangle(surface, inner_a, b, inner_b, RIM)
	_triangle(surface, a, lip_a, lip_b, RIM_SIDE)
	_triangle(surface, a, lip_b, b, RIM_SIDE)
	_triangle(surface, lip_a, inner_a, inner_b, RIM_BEVEL)
	_triangle(surface, lip_a, inner_b, lip_b, RIM_BEVEL)


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	surface.set_color(tint)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
