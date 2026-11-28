extends RefCounted

const MODELS := preload("res://view/arcade_meshes.res")
const PROPS := preload("res://view/arcade_props.res")
const ROAD_ITEMS := preload("res://view/road_item_models.gd")
var _enamel := ShaderMaterial.new()
var _ground_paint := ShaderMaterial.new()

func _init() -> void:
	_enamel.shader = preload("res://view/reflective_paint.gdshader")
	_ground_paint.shader = _enamel.shader

func shadow_receivers() -> Array[ShaderMaterial]:
	return [_ground_paint, _enamel]

func set_night(amount: float) -> void:
	_enamel.set_shader_parameter("night", amount)

func model(key: String) -> Mesh:
	var item := ROAD_ITEMS.model(key)
	if item:
		return item
	var id := PROPS.find_item_by_name(key)
	if id >= 0:
		return PROPS.get_item_mesh(id)
	return MODELS.get_item_mesh(MODELS.find_item_by_name(key))

func make_prop(kind: String, with_ground_shadow := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = model(kind)
	if with_ground_shadow and (kind in ["cone", "barrier", "ramp", "repair", "boost", "rocket"] or kind in ROAD_ITEMS.KINDS):
		preload("res://view/scenery_shadows.gd").attach_to_prop(node)
	if kind in ["ramp", "oil", "pothole"]:
		for index in node.mesh.get_surface_count():
			node.set_surface_override_material(index, _ground_paint)
	if kind in ["oil", "pothole", "rocketFlame", "boostTrail", "waterRipple", "waterDrop", "repairHalo", "repairSpark", "boostHalo"]:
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

func animate_pickup(prop: Node3D, kind: String, time: float, absolute_z: float) -> void:
	if kind in ["boost", "repair", "rocket", "ticket", "shield"]:
		prop.position.y = 0.12 * sin(time * 3.0 + absolute_z * 0.06)
		prop.rotation.y -= 0.29 * sin(time * 2.5 + absolute_z * 0.17)
