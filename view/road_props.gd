extends RefCounted

const Road := preload("res://arcade/road.gd")
const MODELS := preload("res://view/arcade_meshes.res")
const PROPS := preload("res://view/arcade_props.res")
const ROAD_ITEMS := preload("res://view/road_item_models.gd")
const HAZARDS := preload("res://view/road_hazard_models.gd")
const RoadHazards := preload("res://arcade/road_hazards.gd")
const RoadCreature := preload("res://view/road_creature.gd")
const CowPatFlies := preload("res://view/cow_pat_flies.gd")
const BossModels := preload("res://view/boss_models.gd")
const PICKUP_RING := preload("res://view/pickup_ring.gdshader")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const FLUIDS_AND_EFFECTS := ["oil", "oil_spill", "pothole", "rocketFlame", "boostTrail", "waterRipple", "waterDrop", "oilDrop", "repairHalo", "repairSpark", "boostHalo"]
var _enamel := ShaderMaterial.new()
var _ground_paint := ShaderMaterial.new()
var _wet_paint := ShaderMaterial.new()
var _oil_film := ShaderMaterial.new()
var _stripes := ShaderMaterial.new()
var _repair := ShaderMaterial.new()
var _branch_paint: ShaderMaterial = PaintedMesh.COURSE_PAINT.duplicate()
var _ramp: ShaderMaterial
var _boost: ShaderMaterial
var _radar_green := StandardMaterial3D.new()
var _pickup_rings: Dictionary[String, PlaneMesh] = {}
var _night := -1.0

func _init() -> void:
	_branch_paint.set_shader_parameter(&"pigment_fill", 0.65)
	_enamel.shader = preload("res://view/reflective_paint.gdshader")
	_stripes.shader = _enamel.shader
	_stripes.set_shader_parameter(&"reflective_stripes", true)
	_repair.shader = _enamel.shader
	_repair.set_shader_parameter(&"pickup", true)
	_ground_paint.shader = _enamel.shader
	_wet_paint.shader = _enamel.shader
	_wet_paint.set_shader_parameter(&"wet_surface", true)
	_oil_film.shader = preload("res://view/items/oil_film.gdshader")
	for paint in [_enamel, _ground_paint, _wet_paint, _stripes, _repair]:
		paint.set_shader_parameter("oil_brush", PaintedMesh.ATLAS)
	_ramp = _enamel.duplicate()
	_ramp.set_shader_parameter(&"ramp_marking", true)
	_boost = _repair.duplicate()
	_boost.set_shader_parameter(&"emission_strength", 1.0)
	_radar_green.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_radar_green.albedo_color = Color("#36c77b")

func set_night(amount: float) -> void:
	if amount == _night:
		return
	_night = amount
	_enamel.set_shader_parameter(&"emission_strength", amount)
	_ramp.set_shader_parameter(&"emission_strength", amount)
	_repair.set_shader_parameter(&"emission_strength", amount)

func model(key: String, object: Dictionary = {}) -> Mesh:
	if key == "jackie_hotdog":
		return BossModels.hotdog_mesh()
	if key == "oilDrop":
		key = "waterDrop"
	var item := ROAD_ITEMS.model(key, object)
	if item:
		return item
	var hazard := HAZARDS.model(key, object)
	if hazard:
		return hazard
	var id := PROPS.find_item_by_name(key)
	if id >= 0:
		return PROPS.get_item_mesh(id)
	return MODELS.get_item_mesh(MODELS.find_item_by_name(key))

func make_prop(kind: String, object: Dictionary = {}) -> MeshInstance3D:
	if kind in RoadCreature.SCENES:
		return RoadCreature.new(kind)
	var node := MeshInstance3D.new()
	node.mesh = model(kind, object)
	if kind == "ramp":
		node.mesh = PaintedMesh.course(node.mesh, true)
		var lane_count := int(object.get("lane_count", 1))
		if lane_count > 1:
			node.scale.x = lane_count * Road.LANE_WIDTH / node.mesh.get_aabb().size.x
	elif kind not in FLUIDS_AND_EFFECTS:
		node.mesh = PaintedMesh.standard(node.mesh)
	if kind in ["fallen_fir", "tree_trunk"] and object.has("footprint"):
		var size := node.mesh.get_aabb().size
		var footprint: Vector2 = object.footprint
		node.scale = Vector3(2.0 * footprint.x, object.get("contact_height", size.y), 2.0 * footprint.y) / size
	if kind in ROAD_ITEMS.PICKUP_COLORS:
		var marker := MeshInstance3D.new()
		marker.name = "PickupRing"
		marker.mesh = _pickup_ring(kind)
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(marker)
	elif kind == RoadHazards.COW_PAT:
		node.add_child(CowPatFlies.new())
	if kind in RoadHazards.DEFINITIONS:
		node.material_override = _branch_paint if kind == "branch" else PaintedMesh.COURSE_PAINT
	elif kind in ["cone", "barrier"]:
		node.material_override = _stripes
	elif kind == "boost":
		node.material_override = _boost
	elif kind == "repair":
		node.material_override = _repair
	elif kind == "oil_spill":
		node.material_override = _oil_film
	if kind in ["ramp", "oil", "pothole"]:
		for index in node.mesh.get_surface_count():
			node.set_surface_override_material(index, _wet_paint if kind == "oil" else _ground_paint)
	if kind in FLUIDS_AND_EFFECTS:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind in ["rocket", "rocketMotor", "ramp", "rocketFlame", "boostTrail"]:
		for index in node.mesh.get_surface_count():
			var paint: StandardMaterial3D = node.mesh.surface_get_material(index)
			# Les flammes et la traînée restent lisibles sous la lumière lunaire.
			if paint.get_meta("lens", 0) == 3:
				node.set_surface_override_material(index, _ramp if kind == "ramp" else _enamel)
			elif paint.get_meta("lens", 0) == 4 or kind == "boostTrail":
				var luminous: StandardMaterial3D = paint.duplicate()
				luminous.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				node.set_surface_override_material(index, luminous)
	return node

static func prepare_variants(tree: SceneTree = null) -> void:
	const Run := preload("res://arcade/run.gd")
	# Générer l’icône système et les géométries dont la clé dépend du tirage.
	var budget := preload("res://view/loading_budget.gd").new(tree)
	ROAD_ITEMS.model("ghost")
	for lanes in range(1, Run.COOP_LANES.size() + 1):
		for limit: int in Run.RADAR_LIMITS:
			await budget.checkpoint()
			PaintedMesh.standard(ROAD_ITEMS.model("radar", {"lane_count": lanes, "speed_limit": limit}))
	for variant in RoadHazards.FIR_VARIANTS:
		PaintedMesh.standard(HAZARDS.model("fallen_fir", {"variant": variant}))
	for biome: String in Run.BIOMES:
		if biome in RoadHazards.DEFINITIONS.boulder.excluded:
			continue
		for shape in RoadHazards.ROCK_SHAPES:
			PaintedMesh.standard(HAZARDS.model("boulder", {"shape": shape, "biome": biome}))

func add_start_previews(parent: Node3D, tree: SceneTree = null) -> void:
	const Run := preload("res://arcade/run.gd")
	# Passer par la même fabrique que la route pour inclure la copie peinte et la
	# texture du fantôme extraite de la police système, ainsi que les icônes de réserve.
	var kinds := Run.HAZARDS + ["ramp", Run.OIL_SPILL, "repair", "rocket", "boost"] + ROAD_ITEMS.KINDS
	for kind: String in RoadHazards.DEFINITIONS:
		if kind not in RoadHazards.BREAKDOWNS:
			kinds.append(kind)
	var budget := preload("res://view/loading_budget.gd").new(tree)
	for i in kinds.size():
		await budget.checkpoint()
		var prop := make_prop(kinds[i])
		prop.position = Vector3(1.7 * (i % 10 - 4.5), 0.0, -6.0 + 2.8 * floorf(i / 10.0))
		parent.add_child(prop)
	for kind: String in Run.SPELLS:
		var icon := MeshInstance3D.new()
		icon.mesh = ROAD_ITEMS.spell_icon(kind)
		icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(icon)

func update_radar(prop: MeshInstance3D, speed_ok: bool) -> void:
	var surface := ROAD_ITEMS.RADAR_STATUS_SURFACE
	var paint: Material = _radar_green if speed_ok else null
	if prop.get_surface_override_material(surface) != paint:
		prop.set_surface_override_material(surface, paint)

func _pickup_ring(kind: String) -> PlaneMesh:
	if not _pickup_rings.has(kind):
		var paint := ShaderMaterial.new()
		paint.shader = PICKUP_RING
		paint.set_shader_parameter("tint", ROAD_ITEMS.PICKUP_COLORS[kind])
		if kind in ["magnet", "bike", "gwen_saw"]:
			paint.set_shader_parameter("strength", 0.78)
		paint.set_shader_parameter("charged", kind.begins_with("super_") or kind in ["mega_eagle", "double_jump"])
		var disc := PlaneMesh.new()
		disc.size = Vector2(3.1, 3.1)
		disc.material = paint
		_pickup_rings[kind] = disc
	return _pickup_rings[kind]


func animate_pickup(prop: Node3D, kind: String, time: float, absolute_z: float, reduced_motion := false) -> void:
	if kind in ROAD_ITEMS.EAGLES:
		prop.position.y = 1.05
		if not reduced_motion:
			prop.position.y += 0.19 * sin(time * 4.2 + absolute_z * 0.06)
			prop.rotation.z = 0.18 * sin(time * 3.5 + absolute_z * 0.04)
	elif kind in ROAD_ITEMS.SAWS:
		prop.position.y = 1.45
		if not reduced_motion:
			prop.position.y += 0.17 * sin(time * 4.2 + absolute_z * 0.06)
			prop.rotation.y -= 0.52 * sin(time * 3.0 + absolute_z * 0.11)
	elif kind in ["boost", "repair", "rocket", "ticket", "shield"] or kind in ROAD_ITEMS.BONUS_PICKUPS:
		if not reduced_motion:
			prop.position.y = 0.12 * sin(time * 3.0 + absolute_z * 0.06)
			prop.rotation.y -= 0.29 * sin(time * 2.5 + absolute_z * 0.17)
	if kind in ROAD_ITEMS.PICKUP_COLORS:
		var ring := prop.get_node("PickupRing") as MeshInstance3D
		# La couronne reste à plat sur la chaussée quand l’objet flotte ou s’incline.
		var roll := Basis(Vector3.BACK, -prop.rotation.z)
		var angle := 0.0 if reduced_motion else time * 1.7 + absolute_z
		ring.transform = Transform3D(roll * Basis(Vector3.UP, angle), roll * Vector3.UP * (0.075 - prop.position.y))
