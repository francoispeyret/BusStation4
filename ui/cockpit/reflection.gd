extends RefCounted
## Le ciel, les collines et la route reçoivent le même éclairage que le reste de la cabine.

const GLASS := preload("res://ui/cockpit/reflection.gdshader")


static func material() -> ShaderMaterial:
	var glass := ShaderMaterial.new()
	glass.shader = GLASS
	glass.set_shader_parameter("cloud_noise", preload("res://view/cloud_noise.tres"))
	return glass
