extends RefCounted
## Chaque regard est cadré dans sa propre case de la planche des profils.

const Portrait := preload("res://ui/driver_portrait.gd")
const GLASS := preload("res://ui/cockpit/reflection.gdshader")
const ASPECT := 2.85
# Centre du cadrage et largeur en pixels. Les sourcils restent dans le miroir.
const CROPS := [
	Vector3(189, 159, 265), Vector3(190, 145, 245), Vector3(186, 161, 256), Vector3(186, 162, 270),
	Vector3(198, 160, 281), Vector3(193, 141, 245), Vector3(194, 165, 266), Vector3(194, 156, 274),
	Vector3(199, 161, 265), Vector3(185, 139, 266), Vector3(187, 169, 255), Vector3(189, 158, 265),
]


static func material(avatar: int) -> ShaderMaterial:
	var index := clampi(avatar, 0, CROPS.size() - 1)
	var crop: Vector3 = CROPS[index]
	var sheet := Portrait.SHEET.get_size()
	var tile := Vector2(index % Portrait.COLUMNS, floori(float(index) / Portrait.COLUMNS))
	var center := (tile * (sheet.x / Portrait.COLUMNS) + Vector2(crop.x, crop.y)) / sheet
	var extent := Vector2(crop.z, crop.z / ASPECT) / sheet
	var glass := ShaderMaterial.new()
	glass.shader = GLASS
	glass.set_shader_parameter("cloud_noise", preload("res://view/cloud_noise.tres"))
	glass.set_shader_parameter("portraits", Portrait.SHEET)
	glass.set_shader_parameter("crop", Vector4(center.x, center.y, extent.x, extent.y))
	return glass
