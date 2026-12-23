@tool
extends RefCounted
## Maillages partagés. Chaque objet a une surface mate et des repères lisibles de nuit.

const Run := preload("res://arcade/run.gd")
const GwenModel := preload("res://view/gwen_model.gd")
const SurferBall := preload("res://view/surfer_ball_mesh.gd")
const FONT := preload("res://assets/archivo-black.woff2")
const PROPS := preload("res://view/arcade_props.res")
const EpicIcons := preload("res://view/epic_icons.gd")
const BIKE_RADIUS := 0.46
const BIKE_WHEELBASE := 1.48
# Les trois premiers aigles sont présentés ailes déployées, les épiques de face.
const EAGLES := [Run.AttackSpell.EAGLE, Run.AttackSpell.SUPER_EAGLE, Run.AttackSpell.MEGA_EAGLE]
const SAWS := Run.AttackSpell.SAWS
const BONUS_PICKUPS := ["spring", "shock_absorber", "snowflake", "ghost", "bumper", "alien", "surfer_ball", "balloon",
	"super_shield", "super_spring", "warp", "jump", "double_jump", "magnet", "super_magnet",
	"bike", "super_bike"] + EAGLES + SAWS
# Le même repère lumineux suit le pouvoir de la chaussée jusqu’au toit.
const PICKUP_COLORS := {
	"snowflake": Color("#19ceff"), "alien": Color("#4bfb74"), "balloon": Color("#ff5035"),
	Run.Surfer.BALL: Color("#74e8ce"), "rocket": Color("#ff7623"),
	Run.AttackSpell.SAW: Color("#c1dfff"), Run.AttackSpell.EAGLE: Color("#ffc244"),
	"super_saw": Color("#ff9e21"), "super_eagle": Color("#229bff"), "mega_eagle": Color("#ff5018"),
	"bike": Color("#c2ff39"), "super_bike": Color("#ff41c6"),
	"jump": Color("#14ebff"), "double_jump": Color("#a970ff"),
	"magnet": Color("#39cdff"), "super_magnet": Color("#ff4db6"),
	"bumper": Color("#3dffcc"), "shield": Color("#57d1d1"), "super_shield": Color("#ffca20"),
	"spring": Color("#ffb454"), "shock_absorber": Color("#90d9ff"),
	"warp": Color("#b06aff"), "super_spring": Color("#87ff36"),
	"ultra_eagle": Color("#ff1539"), "ultra_ram": Color("#ffa346"),
	"ultra_moth": Color("#9760ff"), "ultra_butterfly": Color("#ff64bd"),
	"ultra_turtle": Color("#70ec69"), "ultra_cat": Color("#ffab40"),
	"ultra_rabbit": Color("#ff91b8"), "ultra_fennec": Color("#ffd148"),
	"ultra_whale": Color("#44edff"), "giga_eagle": Color("#ffc21b"),
}
const KINDS := ["ticket", "shield", "radar", "rockfall", "hypnosis", "stop_sign"] + BONUS_PICKUPS
const RADAR_PANEL_HEIGHT := 1.45
const RADAR_PANEL_Y := Run.RADAR_HEIGHT - RADAR_PANEL_HEIGHT * 0.5
const RADAR_STATUS_SURFACE := 2
const GHOST_EMOJI := 0x1f47b

static var _models: Dictionary[String, Mesh] = {}
static var _saucer_icon: Mesh
static var _box_mesh := BoxMesh.new()
static var _cylinder_mesh := _unit_cylinder()
static var _icon_sphere := _unit_sphere()
static var _body_paint := _paint(false)
static var _sign_paint := _paint(true)
static var _bumper_paint := _paint(false, 0.40, 0.46)
static var _balloon_paint := _spell_paint(Color("#ff716e"))
static var _saucer_paint := _spell_paint(Color("#54c972"))


static func _unit_cylinder() -> CylinderMesh:
	var cylinder := CylinderMesh.new()
	cylinder.height = 1.0
	return cylinder


static func _unit_sphere() -> SphereMesh:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 24
	sphere.rings = 12
	return sphere


static func spell_icon(kind: String) -> Mesh:
	if kind in Run.EPIC_SPELLS:
		if not _models.has(kind):
			_models[kind] = EpicIcons.make(kind, PICKUP_COLORS[kind], _sign_paint)
		return _models[kind]
	if kind == Run.Surfer.BALL:
		return SurferBall.projectile()
	if kind == "rocket":
		return PROPS.get_item_mesh(PROPS.find_item_by_name(kind))
	if kind == "alien":
		if _saucer_icon == null:
			_saucer_icon = _make_saucer_icon()
		return _saucer_icon
	return model(kind)


static func model(kind: String, object: Dictionary = {}) -> Mesh:
	if kind == Run.AttackSpell.SAW:
		return GwenModel.saw_mesh()
	if kind == "surfer_ball":
		return SurferBall.pickup()
	if kind == "oil_spill":
		if not _models.has(kind):
			_models[kind] = _oil_spill()
		return _models[kind]
	if kind not in KINDS:
		return null
	var key := kind
	var lane_count := 1
	var speed_limit := Run.DEFAULT_RADAR_LIMIT
	if kind == "radar":
		lane_count = int(object.get("lane_count", 1))
		speed_limit = int(object.get("speed_limit", Run.DEFAULT_RADAR_LIMIT))
		key = "radar_%d_%d" % [lane_count, speed_limit]
	if _models.has(key):
		return _models[key]
	if kind in ["bike", "super_bike"]:
		var roll := Basis(Vector3.BACK, 0.20) * Basis(Vector3.UP, -1.42)
		var pose := Transform3D(roll.scaled(Vector3.ONE * 0.81), Vector3(0.06, 0.56, 0))
		_models[key] = _posed(bike_mesh(kind == "super_bike"), pose)
		return _models[key]
	if kind in EAGLES:
		var bird := GwenModel.eagle_mesh() if kind == Run.AttackSpell.EAGLE else _gwen_variant(kind)
		# Montrer le bec et les ailes au pilote qui arrive derrière.
		_models[key] = _posed(bird, Transform3D(Basis(Vector3.UP, PI - 0.32), Vector3.ZERO))
		return _models[key]
	if kind == Run.AttackSpell.SUPER_SAW:
		_models[key] = _gwen_variant(kind)
		return _models[key]
	if kind == "ghost":
		var emoji := _ghost_emoji()
		if emoji != null:
			_models[key] = emoji
			return emoji
	var paint := _body_paint
	if kind == "bumper":
		paint = _bumper_paint
	elif kind == "balloon":
		paint = _balloon_paint
	var body := _surface(paint)
	var signs := _surface(_sign_paint)
	var status: SurfaceTool
	match kind:
		"ticket": _ticket(body, signs)
		"shield", "super_shield", "bumper": _shield(body, signs, kind)
		"warp": _warp(body, signs)
		"jump", "double_jump": _jump(body, signs, kind == "double_jump")
		"magnet", "super_magnet": _magnet(body, signs, kind == "super_magnet")
		"spring", "super_spring": _spring(body, signs, kind == "super_spring")
		"shock_absorber": _shock_absorber(body, signs)
		"snowflake": _snowflake(body, signs)
		"ghost": _ghost(body, signs)
		"alien": _alien(body, signs)
		"balloon": _balloon(body, signs)
		"radar":
			status = _surface(_sign_paint)
			_radar(body, signs, status, lane_count, speed_limit)
		"rockfall": _rockfall(body, signs)
		"hypnosis": _hypnosis(body, signs)
		"stop_sign": _stop_sign(body, signs)
	var mesh := body.commit()
	signs.commit(mesh)
	if status:
		status.commit(mesh)
	_models[key] = mesh
	return mesh


static func _posed(source: Mesh, pose: Transform3D) -> ArrayMesh:
	var result := ArrayMesh.new()
	for i in source.get_surface_count():
		var part := SurfaceTool.new()
		part.append_from(source, i, pose)
		part.set_material(source.surface_get_material(i))
		part.commit(result)
	return result


static func _gwen_variant(kind: String) -> ArrayMesh:
	var color: Color = PICKUP_COLORS[kind]
	var shape := SurfaceTool.new()
	var saw := kind == "super_saw"
	if saw:
		# Deux vraies lames, décalées en profondeur pour détacher les dents.
		for side: float in [-1, 1]:
			var pose := Transform3D(Basis.from_scale(Vector3.ONE * 0.72), Vector3(0.43, -0.21, 0.13) * side)
			shape.append_from(GwenModel.saw_mesh(), 0, pose)
	else:
		shape.create_from(GwenModel.eagle_mesh(), 0)
	var arrays := shape.commit_to_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	# Les rémiges vont du bleu nuit au cyan ou du rouge braise au jaune.
	var tip := Color("#ffec69") if kind == "mega_eagle" else Color("#81fbff")
	for i in vertices.size():
		if not saw and vertices[i].z < -0.41:
			continue
		var bright := smoothstep(0.65, 1.75, absf(vertices[i].x))
		var tint := color if saw else color.lerp(tip, bright)
		var pigment := tint.darkened(0.5 * (1.0 - bright))
		colors[i] = colors[i].lerp(pigment, 0.35 if saw else 0.70)
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var paint := _spell_paint(color)
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	result.surface_set_material(0, paint)
	return result


# Le projectile et sa miniature de profil partagent cadre, jantes et empattement.
static func bike_mesh(super_bike: bool) -> ArrayMesh:
	const Shape := preload("res://view/biomes/faceted_mesh.gd")
	const RUBBER := Color("#212032")
	const CHROME := Color("#cbeaff")
	var key := "rolling_super_bike" if super_bike else "rolling_bike"
	if _models.has(key):
		return _models[key]
	var ink: Color = PICKUP_COLORS["super_bike" if super_bike else "bike"]
	var rim := Color("#ffcc40") if super_bike else Color("#a8fff0")
	var frame := Shape.new()
	var light := Shape.new()
	var rear := Vector3(0, BIKE_RADIUS, BIKE_WHEELBASE * 0.5)
	var front := Vector3(0, BIKE_RADIUS, -BIKE_WHEELBASE * 0.5)
	var saddle := Vector3(0, 1.21, 0.31)
	var head := Vector3(0, 1.17, -0.53)
	var crank := Vector3(0, 0.42, 0.08)
	for hub: Vector3 in [rear, front]:
		frame.tube(hub + Vector3.LEFT * 0.13, hub + Vector3.RIGHT * 0.13, 0.11, 0.11, CHROME, 8)
		for index in 24:
			var a := Vector3.UP.rotated(Vector3.RIGHT, TAU * index / 24.0)
			var b := Vector3.UP.rotated(Vector3.RIGHT, TAU * (index + 1) / 24.0)
			var outer := BIKE_RADIUS - 0.072
			frame.tube(hub + a * outer, hub + b * outer, 0.072, 0.072, RUBBER, 6)
			light.tube(hub + a * 0.315, hub + b * 0.315, 0.035, 0.035, rim, 5)
			if index % 4 == 0:
				frame.tube(hub, hub + a * 0.32, 0.022, 0.013, CHROME, 4)
	light.tube(rear, crank, 0.052, 0.052, ink, 6)
	light.tube(rear, saddle, 0.052, 0.052, ink, 6)
	light.tube(crank, head, 0.075, 0.075, ink, 6)
	light.tube(crank, saddle, 0.066, 0.066, ink, 6)
	light.tube(saddle, head, 0.068, 0.068, ink, 6)
	frame.tube(front, head, 0.054, 0.066, CHROME, 6)
	frame.tube(head, head + Vector3.UP * 0.26, 0.06, 0.045, RUBBER, 6)
	frame.tube(saddle, saddle + Vector3.UP * 0.16, 0.056, 0.056, CHROME, 6)
	frame.oval(saddle + Vector3.UP * 0.18, Vector3(0.19, 0.084, 0.27), RUBBER, 8)
	frame.tube(crank + Vector3.LEFT * 0.14, crank + Vector3.RIGHT * 0.14, 0.15, 0.15, RUBBER, 10)
	for side: float in [-1, 1]:
		var grip := head + Vector3(side * 0.42, 0.30, -0.06)
		frame.tube(head + Vector3.UP * 0.25, grip, 0.04, 0.04, CHROME, 6)
		light.tube(grip, grip + Vector3.BACK * 0.20, 0.06, 0.06, ink, 6)
		var pedal := crank + Vector3(0.19, 0.16, -0.10) * side
		frame.tube(crank, pedal, 0.044, 0.035, CHROME, 6)
		light.box(pedal, Vector3(0.15, 0.06, 0.13), rim)
		if super_bike:
			light.leaf(saddle, saddle + Vector3(0.35 * side, 0.37, 0.77), 0.24, rim)
	var mesh := frame.mesh()
	mesh.surface_set_material(0, _body_paint)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, light.mesh().surface_get_arrays(0))
	mesh.surface_set_material(1, _sign_paint)
	_models[key] = mesh
	return mesh


static func _magnet(body: SurfaceTool, signs: SurfaceTool, charged: bool) -> void:
	var left := Color("#ff36bb") if charged else Color("#ff3d45")
	var right := Color("#ff970f") if charged else Color("#17c9ff")
	# Fer à cheval bicolore, avec les deux pôles dirigés vers le haut.
	for side: float in [-1, 1]:
		var color := left if side < 0 else right
		var outline := PackedVector2Array([Vector2(side * 0.72, 1.57)])
		for index in range(9):
			var angle := index * PI / 16.0
			outline.append(Vector2(0, 1.11) + 0.72 * Vector2(side * cos(angle), -sin(angle)))
		for index in range(8, -1, -1):
			var angle := index * PI / 16.0
			outline.append(Vector2(0, 1.11) + 0.30 * Vector2(side * cos(angle), -sin(angle)))
		outline.append(Vector2(side * 0.30, 1.57))
		if Geometry2D.is_polygon_clockwise(outline):
			outline.reverse()
		_plate(body, outline, 0.14, 0.36, color.darkened(0.3))
		_plate(signs, outline, 0.17, 0.04, color)
		_box(body, Vector3(side * 0.51, 1.57, 0), Vector3(0.47, 0.10, 0.44), "#222041")
		_box(signs, Vector3(side * 0.51, 1.76, 0), Vector3(0.43, 0.28, 0.40), "#d8f6ff")
	if charged:
		_plate(signs, PackedVector2Array([Vector2(-0.15, 0.74), Vector2(0.30, 1.42), Vector2(0.08, 1.42),
			Vector2(0.23, 1.95), Vector2(-0.31, 1.17), Vector2(-0.07, 1.17)]), 0.31, 0.15, Color("#fff394"))


static func _jump(body: SurfaceTool, signs: SurfaceTool, twice: bool) -> void:
	var edge := Color("#6730c3") if twice else Color("#0965bb")
	var glow := Color("#d6a5ff") if twice else Color("#73ffff")
	for step in (2 if twice else 1):
		var y := 0.51 + 0.64 * step if twice else 0.83
		var shape := PackedVector2Array([Vector2(-0.76, y), Vector2(0, y + 0.36), Vector2(0.76, y),
			Vector2(0.76, y + 0.46), Vector2(0, y + 0.88), Vector2(-0.76, y + 0.46)])
		_plate(body, shape, 0.14, 0.38, edge)
		for i in shape.size():
			shape[i] = Vector2(0, y + 0.4).lerp(shape[i], 0.78)
		_plate(signs, shape, 0.21, 0.08, glow)
	if not twice:
		for i in 3:
			_box(signs, Vector3((i - 1) * 0.28, 0.65, 0.07), Vector3(0.1, 0.65 if i == 1 else 0.34, 0.18), "#bfffff")


static func _warp(body: SurfaceTool, signs: SurfaceTool) -> void:
	const CENTER := Vector2(0, 1.20)
	_plate(body, _regular_polygon(CENTER, 0.82, 16), 0.08, 0.30, Color("#362365"))
	# Un tunnel de trois bras converge vers un diamant blanc.
	for arm in 3:
		var tint: Color = [Color("#8d76ff"), Color("#ff5cc3"), Color("#5eeaff")][arm]
		var ribbon := PackedVector2Array()
		for i in range(17):
			var t := i / 16.0
			var direction := Vector2.from_angle(arm * TAU / 3.0 + t * 3.85)
			ribbon.append(CENTER + direction * lerpf(0.15, 0.91, t))
			ribbon.insert(0, CENTER + direction * lerpf(0.09, 0.71, t))
		_plate(signs, ribbon, 0.18, 0.18, tint)
	_plate(signs, _regular_polygon(CENTER, 0.19, 4), 0.30, 0.17, Color("#fff7ff"))


static func _oil_spill() -> ArrayMesh:
	const SIDES := 32
	const RADII := [0.0, 0.51, 0.80, 1.0]
	const OIL := Color("#12111a")
	const EDGE := Color("#22181a")
	const FILM := [Color("#343d63"), Color("#48665f"), Color("#785967")]
	var paint := _paint(false, 0.24, 0.31)
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var surface := _surface(paint)
	for ring in RADII.size():
		for i in SIDES:
			# Les bandes irrégulières d'irisation suivent le bord noir de la flaque.
			var angle := TAU * i / SIDES
			var outline := 0.87 + 0.08 * sin(3.0 * angle) + 0.05 * cos(7.0 * angle)
			var radius: float = RADII[ring] * outline
			var color := OIL
			if ring == 3:
				color = EDGE
			elif ring > 0:
				var band := 0.5 + 0.5 * sin(2.0 * angle + ring * 0.8)
				var tint := FILM[0].lerp(FILM[1], 0.5 + 0.5 * cos(angle))
				tint = tint.lerp(FILM[2], 0.5 + 0.5 * sin(angle + ring))
				color = OIL.lerp(tint, band * (0.40 if ring == 1 else 0.82))
			surface.set_color(color)
			surface.set_normal(Vector3.UP)
			surface.add_vertex(Vector3(1.12 * radius * cos(angle), 0.026, 0.97 * radius * sin(angle)))
	for ring in range(1, RADII.size()):
		for i in SIDES:
			var inner := (ring - 1) * SIDES
			var outer := ring * SIDES
			var next := (i + 1) % SIDES
			for index in [inner + i, outer + i, outer + next]:
				surface.add_index(index)
			if ring > 1:
				for index in [inner + i, outer + next, inner + next]:
					surface.add_index(index)
	return surface.commit()


static func _paint(unshaded: bool, metallic := 0.0, roughness := 0.83) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.metallic = metallic
	paint.roughness = roughness
	if unshaded:
		paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return paint


static func _spell_paint(tint: Color) -> StandardMaterial3D:
	var paint := _paint(false, 0.0, 0.35)
	paint.emission_enabled = true
	paint.emission = tint
	paint.emission_energy_multiplier = 0.28
	return paint


static func _surface(paint: Material) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(paint)
	return surface


static func _ticket(body: SurfaceTool, signs: SurfaceTool) -> void:
	var outline := PackedVector2Array([
		Vector2(-0.73, 0.58), Vector2(0.73, 0.58), Vector2(0.85, 0.70),
		Vector2(0.85, 0.93), Vector2(0.71, 1.06), Vector2(0.85, 1.19),
		Vector2(0.85, 1.45), Vector2(0.73, 1.57), Vector2(-0.73, 1.57),
		Vector2(-0.85, 1.45), Vector2(-0.85, 1.19), Vector2(-0.71, 1.06),
		Vector2(-0.85, 0.93), Vector2(-0.85, 0.70),
	])
	_plate(body, outline, 0.105, 0.21, Color("#e8982d"))
	_box(signs, Vector3(-0.10, 1.08, 0.112), Vector3(0.96, 0.64, 0.020), "#ffce58")
	_box(signs, Vector3(-0.11, 1.19, 0.125), Vector3(0.60, 0.16, 0.015), "#fff4c4")
	_box(signs, Vector3(-0.19, 0.98, 0.125), Vector3(0.44, 0.07, 0.015), "#a65728")
	for y: float in [0.77, 0.97, 1.17, 1.37]:
		_box(signs, Vector3(0.51, y, 0.115), Vector3(0.06, 0.09, 0.020), "#764627")


static func _shield(body: SurfaceTool, signs: SurfaceTool, kind: String) -> void:
	const CENTER := Vector2(0, 1.14)
	var outline := PackedVector2Array([
		Vector2(0, 0.39), Vector2(0.30, 0.55), Vector2(0.55, 0.76), Vector2(0.71, 1.06),
		Vector2(0.76, 1.34), Vector2(0.71, 1.55), Vector2(0.36, 1.66), Vector2(0, 1.76),
		Vector2(-0.36, 1.66), Vector2(-0.71, 1.55), Vector2(-0.76, 1.34), Vector2(-0.71, 1.06),
		Vector2(-0.55, 0.76), Vector2(-0.30, 0.55),
	])
	# Le contour se replie vers l’arrière et encadre une coque bombée.
	var rear_inset := _shield_ring(outline, CENTER, 0.80, -0.14)
	var rear_lip := _shield_ring(outline, CENTER, 0.95, -0.22)
	var outer := _shield_ring(outline, CENTER, 1.0, -0.12)
	var bevel := _shield_ring(outline, CENTER, 0.93, 0.04)
	var trim := _shield_ring(outline, CENTER, 0.85, 0.085)
	var face := _shield_ring(outline, CENTER, 0.72, 0.17)
	var crown := _shield_ring(outline, CENTER, 0.39, 0.29)
	var gold := kind == "super_shield"
	_shield_band(body, rear_inset, rear_lip, Color("#b95809") if gold else Color("#196a70"))
	_shield_band(body, rear_lip, outer, Color("#692f0c") if gold else Color("#174d5a"))
	_shield_band(body, outer, bevel, Color("#ffa519") if gold else Color("#2c8388"))
	_shield_band(signs, bevel, trim, Color("#ffef86") if gold else Color("#6ae4cd"))
	_shield_band(body, trim, face, Color("#a94d00") if gold else Color("#205c68"))
	_shield_band(body, face, crown, Color("#ffc832") if gold else Color("#29847f"))
	var front_center := Vector3(CENTER.x, CENTER.y, 0.34)
	var back_center := Vector3(CENTER.x, CENTER.y, -0.10)
	for i in outline.size():
		var next := (i + 1) % outline.size()
		_triangle(body, crown[i], crown[next], front_center, Color("#ff9b0e") if gold else Color("#318e84"))
		_triangle(body, rear_inset[next], rear_inset[i], back_center, Color("#19525e"))

	if kind == "bumper":
		var heart := PackedVector2Array([Vector2(0, 0.75), Vector2(0.44, 1.19), Vector2(0.44, 1.38),
			Vector2(0.32, 1.50), Vector2(0.14, 1.50), Vector2(0, 1.36), Vector2(-0.14, 1.50),
			Vector2(-0.32, 1.50), Vector2(-0.44, 1.38), Vector2(-0.44, 1.19)])
		_plate(signs, heart, 0.39, 0.20, Color("#ff3259"))
		_box(signs, Vector3(-0.24, 1.36, 0.40), Vector3(0.15, 0.075, 0.04), "#fff0df")
	else:
		var boss := Vector2(0, 1.18)
		if gold:
			_plate(body, _regular_polygon(boss, 0.45, 6, PI / 6.0), 0.44, 0.31, Color("#a44910"))
			for x: float in [-0.25, 0, 0.25]:
				_plate(signs, _regular_polygon(Vector2(x, 1.18), 0.113, 4), 0.47, 0.05, Color("#fffbc1"))
		else:
			_plate(body, _regular_polygon(boss, 0.33, 6, PI / 6.0), 0.44, 0.26, Color("#164d5d"))
			_plate(signs, _regular_polygon(boss, 0.23, 6, PI / 6.0), 0.47, 0.035, Color("#c7fff0"))
	for x: float in [-0.29, 0.29]:
		_box(body, Vector3(x, 1.19, -0.25), Vector3(0.17, 0.21, 0.24), "#216873")
	_box(body, Vector3(0, 1.19, -0.36), Vector3(0.65, 0.12, 0.12), "#183e4b")


static func _shield_ring(outline: PackedVector2Array, center: Vector2, scale: float, depth: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for point in outline:
		var position := center.lerp(point, scale)
		ring.append(Vector3(position.x, position.y, depth - 0.20 * absf(position.x)))
	return ring


static func _shield_band(surface: SurfaceTool, outer: PackedVector3Array, inner: PackedVector3Array, color: Color) -> void:
	for i in outer.size():
		var next := (i + 1) % outer.size()
		_quad(surface, outer[i], outer[next], inner[next], inner[i], color)


static func _spring(body: SurfaceTool, signs: SurfaceTool, charged: bool) -> void:
	_coil(signs, 0.57, 1.65, 0.44, 0.095, 3.0, Color("#9efa37") if charged else Color("#f6ae3d"))
	if charged:
		for y: float in [0.74, 1.09, 1.44]:
			_add_primitive(body, _cylinder_mesh, Vector3(0, y, 0), Vector3(0.52, 0.23, 0.52), Color("#1e745b"))
			_add_primitive(signs, _cylinder_mesh, Vector3(0, y, 0), Vector3(0.53, 0.12, 0.53), Color("#ddff97"))
	for y: float in [0.54, 1.68]:
		_add_primitive(body, _cylinder_mesh, Vector3(0, y, 0), Vector3(1.18, 0.17, 1.18), Color("#634036"))
		_add_primitive(signs, _cylinder_mesh, Vector3(0, y + 0.073, 0), Vector3(1.08, 0.08, 1.08),
			Color("#c8ff6a") if charged else Color("#ffdf7d"))


static func _shock_absorber(body: SurfaceTool, signs: SurfaceTool) -> void:
	_add_primitive(body, _cylinder_mesh, Vector3(0, 0.91, 0), Vector3(0.56, 0.78, 0.56), Color("#27647f"))
	_add_primitive(signs, _cylinder_mesh, Vector3(0, 1.46, 0), Vector3(0.22, 0.65, 0.22), Color("#dce6ed"))
	_coil(signs, 0.72, 1.52, 0.34, 0.073, 3.0, Color("#5fd1e7"))
	for y: float in [0.54, 1.73]:
		_box(body, Vector3(0, y, 0), Vector3(0.85, 0.18, 0.51), "#244454")
		_box(signs, Vector3(0, y, 0.262), Vector3(0.61, 0.065, 0.02), "#a9eaf4")


static func _coil(surface: SurfaceTool, bottom: float, top: float, radius: float, wire: float, turns: float, color: Color) -> void:
	const SEGMENTS_PER_TURN := 20
	const SIDES := 8
	var segments := roundi(turns * SEGMENTS_PER_TURN)
	var pitch := (top - bottom) / (turns * TAU)
	var previous := PackedVector3Array()
	for step in range(segments + 1):
		var angle := TAU * turns * step / segments
		var radial := Vector3(cos(angle), 0, sin(angle))
		var center := radial * radius + Vector3.UP * (bottom + pitch * angle)
		var tangent := Vector3(-radial.z * radius, pitch, radial.x * radius).normalized()
		var binormal := radial.cross(tangent)
		var ring := PackedVector3Array()
		for side in SIDES:
			var azimuth := TAU * side / SIDES
			ring.append(center + wire * (radial * cos(azimuth) + binormal * sin(azimuth)))
		if step > 0:
			for side in SIDES:
				var next := (side + 1) % SIDES
				var tint := color.lerp(color.lightened(0.35), 0.5 + 0.5 * cos(TAU * side / SIDES))
				_quad(surface, previous[side], ring[side], ring[next], previous[next], tint)
		previous = ring


static func _snowflake(body: SurfaceTool, signs: SurfaceTool) -> void:
	var center := Vector2(0, 1.19)
	for arm in 6:
		var direction := Vector2.UP.rotated(arm * TAU / 6.0)
		_ice_branch(body, signs, center, center + direction * 0.82)
		var fork := center + direction * 0.49
		for side: float in [-1.0, 1.0]:
			_ice_branch(body, signs, fork, fork + direction.rotated(side * TAU / 6.0) * 0.30)


static func _ice_branch(body: SurfaceTool, signs: SurfaceTool, start: Vector2, end: Vector2) -> void:
	var side := (end - start).normalized().orthogonal() * 0.098
	_plate(body, PackedVector2Array([start - side, start + side, end + side, end - side]),
		0.10, 0.20, Color("#43a8cc"))
	side *= 0.63
	_plate(signs, PackedVector2Array([start - side, start + side, end + side, end - side]),
		0.115, 0.018, Color("#e0f9ff"))


static func _make_saucer_icon() -> Mesh:
	var body := _surface(_saucer_paint)
	var signs := _surface(_sign_paint)
	_add_primitive(body, _icon_sphere, Vector3.ZERO, Vector3(1.70, 0.35, 1.48), Color("#64c475"))
	_add_primitive(body, _icon_sphere, Vector3(0, 0.04, 0), Vector3(1.37, 0.31, 1.22), Color("#a3e98d"))
	_add_primitive(body, _icon_sphere, Vector3(0, 0.17, 0), Vector3(0.71, 0.65, 0.68), Color("#69aa92"))
	for index in 10:
		var angle := TAU * index / 10.0
		var point := Vector3(0.70 * cos(angle), 0.13, 0.61 * sin(angle))
		_add_primitive(signs, _icon_sphere, point, Vector3.ONE * 0.092, Color("#faffae"))
	var mesh := body.commit()
	signs.commit(mesh)
	return mesh


static func _balloon(body: SurfaceTool, signs: SurfaceTool) -> void:
	var coral := Color("#ff7773")
	_add_primitive(body, _icon_sphere, Vector3(0, 1.33, 0), Vector3(1.25, 1.37, 0.95), coral)
	_add_primitive(body, _icon_sphere, Vector3(0, 0.64, 0), Vector3(0.25, 0.16, 0.20), coral.darkened(0.18))
	# Une corde ondulée reste visible quand le ballon tourne dans la réserve.
	const POINTS := 8
	const SIDES := 5
	for index in POINTS:
		var from := float(index) / POINTS
		var to := float(index + 1) / POINTS
		var a := Vector3(0.10 * sin(TAU * from), 0.15 + 0.46 * from, 0)
		var b := Vector3(0.10 * sin(TAU * to), 0.15 + 0.46 * to, 0)
		for side in SIDES:
			var first := TAU * side / SIDES
			var second := TAU * (side + 1) / SIDES
			var u := Vector3(cos(first), 0, sin(first)) * 0.026
			var v := Vector3(cos(second), 0, sin(second)) * 0.026
			_quad(signs, a + u, b + u, b + v, a + v, Color("#ffe4d5"))


static func _ghost_emoji() -> QuadMesh:
	var font := SystemFont.new()
	font.disable_embedded_bitmaps = false
	font.allow_system_fallback = false
	font.font_names = ["Apple Color Emoji", "Noto Color Emoji", "Segoe UI Emoji"]
	if not font.has_char(GHOST_EMOJI):
		return null
	var server := TextServerManager.get_primary_interface()
	var font_rid: RID = font.get_rids()[0]
	var size := Vector2i(128, 0)
	var glyph := server.font_get_glyph_index(font_rid, size.x, GHOST_EMOJI, 0)
	var index := server.font_get_glyph_texture_idx(font_rid, size, glyph)
	if index < 0:
		return null
	var atlas := server.font_get_texture_image(font_rid, size, index)
	if atlas == null or atlas.get_format() != Image.FORMAT_RGBA8:
		return null
	var region := Rect2i(server.font_get_glyph_uv_rect(font_rid, size, glyph))
	var image := atlas.get_region(region)
	image.generate_mipmaps()
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = ImageTexture.create_from_image(image)
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	paint.alpha_scissor_threshold = 0.32
	var face := QuadMesh.new()
	face.material = paint
	face.size = Vector2(region.size) * (2.0 / maxf(region.size.x, region.size.y))
	face.center_offset.y = 1.22
	return face


static func _ghost(body: SurfaceTool, signs: SurfaceTool) -> void:
	var outline := PackedVector2Array([
		Vector2(-0.65, 0.56), Vector2(-0.40, 0.70), Vector2(-0.21, 0.48),
		Vector2(0.08, 0.69), Vector2(0.32, 0.53), Vector2(0.57, 0.68),
		Vector2(0.61, 1.14), Vector2(0.92, 1.32), Vector2(0.85, 1.56),
		Vector2(0.55, 1.47), Vector2(0.40, 1.80), Vector2(0.13, 1.98),
		Vector2(-0.20, 1.98), Vector2(-0.48, 1.79), Vector2(-0.60, 1.46),
		Vector2(-0.87, 1.54), Vector2(-0.96, 1.31), Vector2(-0.67, 1.14),
	])
	_plate(body, outline, 0.11, 0.23, Color("#8c9bc8"))
	var inset := PackedVector2Array()
	var center := Vector2(0, 1.16)
	for point in outline:
		inset.append(center.lerp(point, 0.88))
	_plate(signs, inset, 0.128, 0.027, Color("#f3f3ff"))
	for x: float in [-0.24, 0.22]:
		_box(signs, Vector3(x, 1.50, 0.137), Vector3(0.15, 0.22, 0.022), "#292946")
	_box(signs, Vector3(-0.01, 1.19, 0.137), Vector3(0.23, 0.18, 0.022), "#292946")


static func _alien(body: SurfaceTool, signs: SurfaceTool) -> void:
	const HEIGHT := 1.80
	const WIDTH_TAPER := 1.16
	const DEPTH_TAPER := 0.23
	const TILT := -0.18
	const CHIN := Color("#7ab49a")
	const BROW := Color("#c9ead5")
	var sphere := SphereMesh.new()
	sphere.radial_segments = 24
	sphere.rings = 12
	var skull := sphere.get_mesh_arrays()
	var points: PackedVector3Array = skull[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = skull[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = skull[Mesh.ARRAY_INDEX]
	for index in indices:
		var point := points[index]
		var normal := normals[index]
		var width := 1.58 + WIDTH_TAPER * point.y
		var depth := 1.17 + DEPTH_TAPER * point.y
		# La déformation élargit le front et ramène le menton vers l'avant.
		normal.x /= width
		normal.z /= depth
		normal.y -= normal.x * WIDTH_TAPER * point.x + normal.z * (DEPTH_TAPER * point.z + TILT)
		normal.y /= HEIGHT
		body.set_normal(normal.normalized())
		body.set_color(CHIN.lerp(BROW, smoothstep(-0.5, 0.5, point.y)))
		body.add_vertex(Vector3(point.x * width, 1.24 + HEIGHT * point.y, point.z * depth + TILT * point.y))

	sphere.radial_segments = 16
	sphere.rings = 8
	var detail := sphere.get_mesh_arrays()
	for side: float in [-1.0, 1.0]:
		var eye := Vector3(side * 0.39, 1.34, 0.46)
		var tilt := Basis.from_euler(Vector3(0, side * 0.40, side * 0.48))
		_alien_detail(body, detail, eye, tilt, Vector3(0.73, 0.38, 0.27), Color("#142334"))
		var glint := eye + tilt * Vector3(-0.085, 0.066, 0.119)
		_alien_detail(signs, detail, glint, tilt, Vector3(0.15, 0.049, 0.035), Color("#d7f8ed"))
	_alien_detail(body, detail, Vector3(0, 0.79, 0.524), Basis.IDENTITY,
		Vector3(0.22, 0.046, 0.07), Color("#334c46"))
	body.index()
	signs.index()


static func _alien_detail(surface: SurfaceTool, sphere: Array, center: Vector3, tilt: Basis, size: Vector3,
		color: Color) -> void:
	var points: PackedVector3Array = sphere[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = sphere[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = sphere[Mesh.ARRAY_INDEX]
	surface.set_color(color)
	for index in indices:
		surface.set_normal((tilt * (normals[index] / size)).normalized())
		surface.add_vertex(center + tilt * (points[index] * size))


static func _radar(body: SurfaceTool, signs: SurfaceTool, status: SurfaceTool, lane_count: int, speed_limit: int) -> void:
	var half_width := Run.radar_half_width(lane_count)
	var width := half_width * 2.0
	for side: float in [-1.0, 1.0]:
		var x := side * half_width
		_box(body, Vector3(x, 0.13, 0), Vector3(0.42, 0.26, 0.78), "#475257")
		_box(body, Vector3(x, 2.26, 0), Vector3(0.20, 4.32, 0.30), "#42474d")
		for y: float in [0.72, 1.28, 1.84, 2.40, 2.96, 3.52]:
			_box(signs, Vector3(x, y, 0.153), Vector3(0.18, 0.20, 0.02), "#ffc166")
		_box(signs, Vector3(side * (half_width - 0.32), RADAR_PANEL_Y, 0.30), Vector3(0.30, 0.22, 0.08), "#ffbf68")
	_box(body, Vector3(0, RADAR_PANEL_Y, 0), Vector3(width + 0.25, RADAR_PANEL_HEIGHT, 0.44), "#3f4950")
	_box(status, Vector3(0, RADAR_PANEL_Y, 0.22), Vector3(width + 0.07, 1.28, 0.08), "#e55a41")
	_box(signs, Vector3(0, RADAR_PANEL_Y, 0.27), Vector3(1.94, 1.10, 0.08), "#213036")
	var numerals := TextMesh.new()
	numerals.font = FONT
	numerals.text = str(speed_limit)
	numerals.font_size = 56
	numerals.pixel_size = 0.022
	numerals.depth = 0.0
	_add_primitive(signs, numerals, Vector3(0, RADAR_PANEL_Y, 0.32), Vector3.ONE, Color("#fff8e1"))


static func _rockfall(body: SurfaceTool, signs: SurfaceTool) -> void:
	_stone(body, Vector3(-0.19, 0, -0.08), Vector3(1.66, 1.09, 1.31), Color("#74685e"))
	_stone(body, Vector3(0.67, 0, 0.23), Vector3(0.88, 0.61, 0.72), Color("#87786a"))
	_stone(body, Vector3(-0.83, 0, 0.39), Vector3(0.57, 0.40, 0.58), Color("#675c55"))
	for x: float in [-1.05, 1.05]:
		_box(body, Vector3(x, 0.29, 0.59), Vector3(0.11, 0.58, 0.14), "#3d3630")
		_box(signs, Vector3(x, 0.48, 0.666), Vector3(0.13, 0.13, 0.04), "#ffac4d")


static func _hypnosis(body: SurfaceTool, signs: SurfaceTool) -> void:
	const CENTER := Vector3(0, 1.32, 0)
	const FACE_RADIUS := 0.99
	const FACE_RINGS := 8
	# Soutenir le cadran sans déplacer son sommet, qui fixe la hauteur de franchissement.
	_box(body, Vector3(0, 0.065, -0.04), Vector3(0.94, 0.13, 0.56), "#2b2d3b")
	_box(body, Vector3(0, 0.205, -0.04), Vector3(0.50, 0.19, 0.28), "#697086")
	# Profil du carter depuis le dos, suivi par le rebord autour du cadran.
	var housing := PackedVector2Array([
		Vector2(0, -0.39), Vector2(0.62, -0.39), Vector2(0.87, -0.32),
		Vector2(1.06, -0.21), Vector2(1.10, -0.13), Vector2(1.10, 0.09),
		Vector2(1.06, 0.19), Vector2(1.02, 0.22), Vector2(FACE_RADIUS, _hypnosis_face_z(FACE_RADIUS)),
	])
	var housing_colors := [
		"#383a4a", "#515467", "#363949", "#697086", "#2b2d3b", "#53586e", "#707488", "#21212a",
	]
	for i in range(housing.size() - 1):
		_hypnosis_ring(body, CENTER, housing[i], housing[i + 1], Color(housing_colors[i]))
	for i in FACE_RINGS:
		var outer := FACE_RADIUS * float(FACE_RINGS - i) / FACE_RINGS
		var inner := FACE_RADIUS * float(FACE_RINGS - i - 1) / FACE_RINGS
		var ivory := Color("#fffdf5").lerp(Color("#dfdfeb"), outer * outer)
		_hypnosis_ring(signs, CENTER, Vector2(outer, _hypnosis_face_z(outer)),
			Vector2(inner, _hypnosis_face_z(inner)), ivory)
	_hypnosis_spiral(body, signs, CENTER)


static func _hypnosis_face_z(radius: float) -> float:
	return 0.255 - 0.08 * radius * radius


static func _hypnosis_ring(surface: SurfaceTool, center: Vector3, rear: Vector2, front: Vector2, color: Color) -> void:
	const SIDES := 48
	for i in SIDES:
		var first := Vector2.from_angle(TAU * i / SIDES)
		var next := Vector2.from_angle(TAU * (i + 1) / SIDES)
		var a := center + Vector3(first.x * rear.x, first.y * rear.x, rear.y)
		var b := center + Vector3(next.x * rear.x, next.y * rear.x, rear.y)
		var c := center + Vector3(next.x * front.x, next.y * front.x, front.y)
		var d := center + Vector3(first.x * front.x, first.y * front.x, front.y)
		if rear.x > 0.0:
			_triangle(surface, a, b, c, color)
		if front.x > 0.0:
			_triangle(surface, a, c, d, color)


static func _hypnosis_spiral(body: SurfaceTool, signs: SurfaceTool, center: Vector3) -> void:
	const SEGMENTS := 80
	const END_ANGLE := TAU * 2.5
	const INNER_RADIUS := 0.09
	const OUTER_RADIUS := 0.90
	const RADIAL_ADVANCE := (OUTER_RADIUS - INNER_RADIUS) / END_ANGLE
	const HALF_WIDTH := 0.079
	const BEVEL := 0.016
	const HEIGHT := 0.107
	const DARK := Color("#12121a")
	const EDGE := Color("#333344")
	var previous := PackedVector3Array()
	for step in range(SEGMENTS + 1):
		var progress := float(step) / SEGMENTS
		var angle := END_ANGLE * progress
		var direction := Vector2.from_angle(angle)
		var radius := lerpf(INNER_RADIUS, OUTER_RADIUS, progress)
		var tangent := direction * RADIAL_ADVANCE + Vector2(-direction.y, direction.x) * radius
		var across := Vector2(tangent.y, -tangent.x).normalized() * HALF_WIDTH
		var path := center + Vector3(direction.x * radius, direction.y * radius, _hypnosis_face_z(radius) - 0.018)
		var edge := Vector3(across.x, across.y, 0)
		var lip := edge * (1.0 - BEVEL / HALF_WIDTH)
		var bevel_base := Vector3.BACK * (HEIGHT - BEVEL)
		var top := Vector3.BACK * HEIGHT
		var section := PackedVector3Array([
			path - edge, path + edge, path + edge + bevel_base, path + lip + top,
			path - lip + top, path - edge + bevel_base,
		])
		if step > 0:
			for i in range(1, section.size()):
				var next := (i + 1) % section.size()
				var surface := signs if i == 3 else body
				var color := EDGE if i == 2 or i == 4 else DARK
				_quad(surface, previous[i], section[i], section[next], previous[next], color)
		if step == 0 or step == SEGMENTS:
			if step == SEGMENTS:
				section.reverse()
			for i in range(1, section.size() - 1):
				_triangle(body, section[0], section[i], section[i + 1], DARK)
		previous = section


static func _stop_sign(body: SurfaceTool, signs: SurfaceTool) -> void:
	const CENTER := Vector2(0, 1.90)
	const OCTAGON_ANGLE := PI / 8.0
	var rubber := CylinderMesh.new()
	rubber.radial_segments = 8
	rubber.rings = 0
	rubber.height = 1.0
	rubber.bottom_radius = 0.55
	rubber.top_radius = 0.41
	_add_primitive(body, rubber, Vector3(0, 0.115, -0.08), Vector3(0.82, 0.23, 0.94), Color("#3c454b"))
	_box(body, Vector3(0, 0.24, -0.09), Vector3(0.29, 0.16, 0.28), "#4f575d")
	_box(body, Vector3(0, 1.09, -0.12), Vector3(0.15, 1.80, 0.18), "#78828a")
	_box(body, Vector3(0, 1.90, -0.245), Vector3(0.59, 0.42, 0.16), "#555d65")
	for x: float in [-0.21, 0.21]:
		_box(body, Vector3(x, 1.90, -0.329), Vector3(0.095, 0.095, 0.034), "#a1a8ac")

	# Les flancs et les chanfreins relient le dos métallique à la face réfléchissante.
	var profiles: Array[Vector2] = [Vector2(0.96, -0.21), Vector2(1.04, -0.15),
		Vector2(1.04, 0.12), Vector2(1.00, 0.20)]
	var edge_colors: Array[Color] = [Color("#7d8a92"), Color("#65444c"), Color("#9e2937")]
	var rings: Array[PackedVector3Array] = []
	for profile in profiles:
		var ring := PackedVector3Array()
		for point in _regular_polygon(CENTER, profile.x, 8, OCTAGON_ANGLE):
			ring.append(Vector3(point.x, point.y, profile.y))
		rings.append(ring)
	var face := _regular_polygon(CENTER, 0.91, 8, OCTAGON_ANGLE)
	for side in 8:
		var next := (side + 1) % 8
		for layer in edge_colors.size():
			var rear := rings[layer]
			var front := rings[layer + 1]
			_quad(body, rear[side], rear[next], front[next], front[side], edge_colors[layer])
		_triangle(body, Vector3(CENTER.x, CENTER.y, -0.21), rings[0][next], rings[0][side], Color("#5f6971"))
		var a := Vector3(face[side].x, face[side].y, 0.19)
		var b := Vector3(face[next].x, face[next].y, 0.19)
		_quad(signs, rings[3][side], rings[3][next], b, a, Color("#fff9ee"))
		_triangle(signs, Vector3(CENTER.x, CENTER.y, 0.19), a, b, Color("#c42632"))

	var lettering := TextMesh.new()
	lettering.font = FONT
	lettering.text = "STOP"
	lettering.font_size = 56
	lettering.curve_step = 2.0
	lettering.pixel_size = 1.43 / FONT.get_string_size(lettering.text, HORIZONTAL_ALIGNMENT_CENTER, -1, lettering.font_size).x
	lettering.depth = 0.05
	_add_primitive(signs, lettering, Vector3(0, CENTER.y, 0.215), Vector3.ONE, Color("#fff9ee"))


static func _regular_polygon(center: Vector2, radius: float, sides: int, offset := 0.0) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for side in sides:
		outline.append(center + Vector2.from_angle(offset + TAU * side / sides) * radius)
	return outline


static func _stone(surface: SurfaceTool, origin: Vector3, size: Vector3, color: Color) -> void:
	var rim := [
		Vector3(-0.48, 0.28, 0.31), Vector3(0.04, 0.36, 0.49), Vector3(0.49, 0.31, 0.19),
		Vector3(0.41, 0.32, -0.35), Vector3(-0.16, 0.26, -0.51), Vector3(-0.50, 0.24, -0.19),
	]
	var foot_scale := size * Vector3(0.86, 0.0, 0.86)
	var tip := origin + Vector3(0.10, 1.0, -0.15) * size
	for i in rim.size():
		var left: Vector3 = rim[i]
		var right: Vector3 = rim[(i + 1) % rim.size()]
		var tint := color.lightened(0.05 * (i % 3))
		var a := origin + left * size
		var b := origin + right * size
		_quad(surface, origin + left * foot_scale, origin + right * foot_scale, b, a, tint)
		_triangle(surface, a, b, tip, tint.lightened(0.13))


static func _plate(surface: SurfaceTool, profile: PackedVector2Array, front: float, depth: float, color: Color) -> void:
	var points := PackedVector3Array()
	for p in profile:
		points.append(Vector3(p.x, p.y, front))
	var indices := Geometry2D.triangulate_polygon(profile)
	var back := Vector3(0, 0, -depth)
	for i in range(0, indices.size(), 3):
		var a := points[indices[i]]
		var b := points[indices[i + 1]]
		var c := points[indices[i + 2]]
		_triangle(surface, a, b, c, color)
		_triangle(surface, a + back, c + back, b + back, color.darkened(0.18))
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		_quad(surface, a, a + back, b + back, b, color.darkened(0.26))


static func _box(surface: SurfaceTool, center: Vector3, size: Vector3, hex: String) -> void:
	_add_primitive(surface, _box_mesh, center, size, Color(hex))


static func _add_primitive(surface: SurfaceTool, primitive: PrimitiveMesh, center: Vector3, size: Vector3, color: Color) -> void:
	var arrays := primitive.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	surface.set_color(color)
	for index in indices:
		surface.set_normal(normals[index])
		surface.add_vertex(center + points[index] * size)


static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_triangle(surface, a, b, c, color)
	_triangle(surface, a, c, d, color)


static func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	surface.set_normal((b - a).cross(c - a).normalized())
	surface.set_color(color)
	# Godot affiche les triangles dont les sommets tournent dans le sens horaire.
	surface.add_vertex(a)
	surface.add_vertex(c)
	surface.add_vertex(b)
