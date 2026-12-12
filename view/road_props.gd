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
const AttackSpell := preload("res://arcade/attack_spell.gd")
const GwenModel := preload("res://view/gwen_model.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const FLUIDS_AND_EFFECTS := ["oil", "oil_spill", "pothole", "rocketFlame", "boostTrail", "waterRipple", "waterDrop", "oilDrop", "repairHalo", "repairSpark", "boostHalo"]
var _enamel := ShaderMaterial.new()
var _ground_paint := ShaderMaterial.new()
var _wet_paint := ShaderMaterial.new()
var _stripes := ShaderMaterial.new()
var _repair := ShaderMaterial.new()
var _boost: ShaderMaterial
var _radar_green := StandardMaterial3D.new()

func _init() -> void:
	_enamel.shader = preload("res://view/reflective_paint.gdshader")
	_stripes.shader = _enamel.shader
	_stripes.set_shader_parameter(&"reflective_stripes", true)
	_repair.shader = _enamel.shader
	_repair.set_shader_parameter(&"pickup", true)
	_ground_paint.shader = _enamel.shader
	_wet_paint.shader = _enamel.shader
	_wet_paint.set_shader_parameter(&"wet_surface", true)
	for paint in [_enamel, _ground_paint, _wet_paint, _stripes, _repair]:
		paint.set_shader_parameter("oil_brush", PaintedMesh.ATLAS)
	_boost = _repair.duplicate()
	_boost.set_shader_parameter(&"emission_strength", 1.0)
	_radar_green.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_radar_green.albedo_color = Color("#36c77b")

func set_night(amount: float) -> void:
	_enamel.set_shader_parameter(&"emission_strength", amount)
	_repair.set_shader_parameter(&"emission_strength", amount)

func model(key: String, object: Dictionary = {}) -> Mesh:
	if key == "jackie_hotdog":
		return BossModels.hotdog_mesh()
	if key == AttackSpell.EAGLE:
		return GwenModel.eagle_mesh()
	if key == AttackSpell.SAW:
		return GwenModel.saw_mesh()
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
	if kind in [AttackSpell.EAGLE, AttackSpell.SAW]:
		node.add_child(GwenModel.pickup_marker())
	elif kind == RoadHazards.COW_PAT:
		node.add_child(CowPatFlies.new())
	if kind in ["cone", "barrier"]:
		node.material_override = _stripes
	elif kind == "boost":
		node.material_override = _boost
	elif kind == "repair":
		node.material_override = _repair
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
				node.set_surface_override_material(index, _enamel)
			elif paint.get_meta("lens", 0) == 4 or kind == "boostTrail":
				var luminous: StandardMaterial3D = paint.duplicate()
				luminous.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				node.set_surface_override_material(index, luminous)
	return node

func update_radar(prop: MeshInstance3D, speed_ok: bool) -> void:
	var surface := ROAD_ITEMS.RADAR_STATUS_SURFACE
	var paint: Material = _radar_green if speed_ok else null
	if prop.get_surface_override_material(surface) != paint:
		prop.set_surface_override_material(surface, paint)

func animate_pickup(prop: Node3D, kind: String, time: float, absolute_z: float) -> void:
	if kind == "jackie_hotdog":
		prop.position.y = -BossModels.hotdog_mesh().get_aabb().position.y + 0.02
	if kind == AttackSpell.EAGLE:
		prop.position.y = 1.05 + 0.19 * sin(time * 4.2 + absolute_z * 0.06)
		prop.rotation.z = 0.18 * sin(time * 3.5 + absolute_z * 0.04)
	if kind == AttackSpell.SAW:
		prop.position.y = 1.45 + 0.17 * sin(time * 4.2 + absolute_z * 0.06)
		prop.rotation.y -= 0.52 * sin(time * 3.0 + absolute_z * 0.11)
	if kind in ["boost", "repair", "rocket", "ticket", "shield"] or kind in ROAD_ITEMS.BONUS_PICKUPS:
		prop.position.y = 0.12 * sin(time * 3.0 + absolute_z * 0.06)
		prop.rotation.y -= 0.29 * sin(time * 2.5 + absolute_z * 0.17)
