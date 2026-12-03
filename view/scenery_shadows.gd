extends MultiMeshInstance3D
## Un volume par objet. Le shader retrouve la surface visible dans la profondeur
## de la scène pour que l'empreinte épouse aussi les talus et les marquages.

static var _volume := BoxMesh.new()
static var _landscape_material: ShaderMaterial
static var _prop_material: ShaderMaterial

static func _material(curved: bool) -> ShaderMaterial:
	if _landscape_material == null:
		_landscape_material = ShaderMaterial.new()
		_landscape_material.shader = preload("res://view/scenery_shadow.gdshader")
		_prop_material = _landscape_material.duplicate()
		# Les accessoires reçoivent déjà la courbure dans leur transformation.
		_prop_material.set_shader_parameter("bend_with_terrain", false)
	return _landscape_material if curved else _prop_material

static func footprint(mesh: Mesh, scale_: Vector3 = Vector3.ONE) -> Transform3D:
	var bounds := mesh.get_aabb()
	var size := bounds.size * scale_
	var penumbra := clampf(0.47 * size.y, 0.25, 3.2)
	var width := size.x + 2.0 * penumbra
	var length := size.z + 2.0 * penumbra
	var center := bounds.get_center() * scale_
	var vertical := 0.50 + 0.28 * maxf(width, length)
	return Transform3D(Basis.from_scale(Vector3(width, vertical, length)), Vector3(center.x, 0, center.z))

static func attach_to_prop(prop: MeshInstance3D) -> void:
	var shadow := MeshInstance3D.new()
	shadow.mesh = _volume
	shadow.material_override = _material(false)
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.transform = footprint(prop.mesh)
	shadow.visibility_range_end = 110.0
	prop.add_child(shadow)

func build(poses: Array[Transform3D]) -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 175.0 # La section couvre 72 m de route.
	extra_cull_margin = 12.0
	material_override = _material(true)
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _volume
	multimesh.instance_count = poses.size()
	for i in poses.size():
		multimesh.set_instance_transform(i, poses[i])
