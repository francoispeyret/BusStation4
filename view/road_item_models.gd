@tool
extends RefCounted
## Maillages partagés. Chaque objet a une surface mate et des repères lisibles de nuit.

const Run := preload("res://arcade/run.gd")
const GwenModel := preload("res://view/gwen_model.gd")
const SurferBall := preload("res://view/surfer_ball_mesh.gd")
const Shape := preload("res://view/items/item_geometry.gd")
const Obstacles := preload("res://view/items/obstacle_meshes.gd")
const Pickups := preload("res://view/items/pickup_meshes.gd")
const PROPS := preload("res://view/arcade_props.res")
const EpicIcons := preload("res://view/epic_icons.gd")
const BIKE_RADIUS := 0.46
const BIKE_WHEELBASE := 1.48
# Les trois premiers aigles sont présentés ailes déployées, les épiques de face.
const EAGLES := [Run.AttackSpell.EAGLE, Run.AttackSpell.SUPER_EAGLE, Run.AttackSpell.MEGA_EAGLE]
const SAWS := Run.AttackSpell.SAWS
const HEN_PICKUPS := [Run.HenSpell.HEN, Run.HenSpell.SUPER] + Run.HenSpell.EGGS
const BONUS_PICKUPS := ["spring", "shock_absorber", "snowflake", "ghost", "bumper", "alien", "surfer_ball", "balloon",
	"super_shield", "super_spring", "warp", "jump", "double_jump", "magnet", "super_magnet",
	"bike", "super_bike"] + EAGLES + SAWS + HEN_PICKUPS
# Le même repère lumineux suit le pouvoir de la chaussée jusqu’au toit.
const PICKUP_COLORS := {
	"snowflake": Color("#19ceff"), "alien": Color("#4bfb74"), "balloon": Color("#ff5035"),
	Run.Surfer.BALL: Color("#74e8ce"), "rocket": Color("#ff7623"),
	Run.AttackSpell.SAW: Color("#c1dfff"), Run.AttackSpell.EAGLE: Color("#ffc244"),
	"super_saw": Color("#ff9e21"), "super_eagle": Color("#229bff"), "mega_eagle": Color("#ff5018"),
	"bike": Color("#c2ff39"), "super_bike": Color("#ff41c6"),
	"hen": Color("#ff536a"), "super_hen": Color("#03efff"), "mega_hen": Color("#ffcf16"),
	"easter_egg": Color("#ff1a81"), "mega_egg": Color("#ffcf16"),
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
const RADAR_PANEL_HEIGHT := Obstacles.RADAR_PANEL_HEIGHT
const RADAR_PANEL_Y := Obstacles.RADAR_PANEL_Y
const RADAR_STATUS_SURFACE := Obstacles.RADAR_STATUS_SURFACE

static var _models: Dictionary[String, Mesh] = {}
static var _saucer_icon: Mesh
static var _body_paint := Shape.make_paint(false)
static var _sign_paint := Shape.make_paint(true)
static var _bumper_paint := Shape.make_paint(false, 0.40, 0.46)
static var _balloon_paint := Shape.spell_paint(Color("#ff716e"))
static var _saucer_paint := Shape.spell_paint(Color("#54c972"))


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
			_saucer_icon = Pickups.make_saucer_icon(_saucer_paint, _sign_paint)
		return _saucer_icon
	return model(kind)


static func model(kind: String, object: Dictionary = {}) -> Mesh:
	if kind == Run.AttackSpell.SAW:
		return GwenModel.saw_mesh()
	if kind == "surfer_ball":
		return SurferBall.pickup()
	if kind == "oil_spill":
		if not _models.has(kind):
			_models[kind] = Obstacles.oil_spill()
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
	if kind in HEN_PICKUPS:
		_models[key] = EpicIcons.make(kind, PICKUP_COLORS[kind], _sign_paint)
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
		var emoji := Pickups.ghost_emoji()
		if emoji != null:
			_models[key] = emoji
			return emoji
	_models[key] = _build_item(kind, lane_count, speed_limit)
	return _models[key]


static func _build_item(kind: String, lane_count: int, speed_limit: int) -> ArrayMesh:
	var paint := _body_paint
	if kind == "bumper":
		paint = _bumper_paint
	elif kind == "balloon":
		paint = _balloon_paint
	var body := Shape.begin_surface(paint)
	var signs := Shape.begin_surface(_sign_paint)
	var status: SurfaceTool
	match kind:
		"ticket": Pickups.ticket(body, signs)
		"shield", "super_shield", "bumper": Pickups.shield(body, signs, kind)
		"warp": Pickups.warp(body, signs)
		"jump", "double_jump": Pickups.jump(body, signs, kind == "double_jump")
		"magnet", "super_magnet": Pickups.magnet(body, signs, kind == "super_magnet")
		"spring", "super_spring": Pickups.spring(body, signs, kind == "super_spring")
		"shock_absorber": Pickups.shock_absorber(body, signs)
		"snowflake": Pickups.snowflake(body, signs)
		"ghost": Pickups.ghost(body, signs)
		"alien": Pickups.alien(body, signs)
		"balloon": Pickups.balloon(body, signs)
		"radar":
			status = Shape.begin_surface(_sign_paint)
			Obstacles.radar(body, signs, status, lane_count, speed_limit)
		"rockfall": Obstacles.rockfall(body, signs)
		"hypnosis": Obstacles.hypnosis(body, signs)
		"stop_sign": Obstacles.stop_sign(body, signs)
	var mesh := body.commit()
	signs.commit(mesh)
	if status:
		status.commit(mesh)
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
	var paint := Shape.spell_paint(color)
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	result.surface_set_material(0, paint)
	return result


# Le projectile et sa miniature de profil partagent cadre, jantes et empattement.
static func bike_mesh(super_bike: bool) -> ArrayMesh:
	const FacetedMesh := preload("res://view/biomes/faceted_mesh.gd")
	const RUBBER := Color("#212032")
	const CHROME := Color("#cbeaff")
	var key := "rolling_super_bike" if super_bike else "rolling_bike"
	if _models.has(key):
		return _models[key]
	var ink: Color = PICKUP_COLORS["super_bike" if super_bike else "bike"]
	var rim := Color("#ffcc40") if super_bike else Color("#a8fff0")
	var frame := FacetedMesh.new()
	var light := FacetedMesh.new()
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
