extends MeshInstance3D
## Les six triangles de chaque écaille forment une facette légèrement bombée.
## Sa coordonnée UV suit la distance au centre, puis son rang de déploiement.

static var _shell: ArrayMesh


func _init() -> void:
	if not _shell:
		_shell = _build()
	mesh = _shell
	material_override = ShaderMaterial.new()
	material_override.shader = preload("res://view/turtle_armor.gdshader")
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func fit(coach: Transform3D, model: Dictionary, age: float, left: float, reduced: bool) -> void:
	var size := Vector3(model.width * 0.79, model.height * 1.09, model.length * 0.71)
	# Compenser le décalage d’origine des modèles dont les porte-à-faux diffèrent.
	var offset := Vector3(0, model.height * 0.17, -0.5 * (model.headlamp[2] + model.taillamp[2]))
	transform = coach * Transform3D(Basis.from_scale(size), offset)
	material_override.set_shader_parameter(&"growth", 1.0 if reduced else smoothstep(0.11, 0.84, age))
	material_override.set_shader_parameter(&"charge", 1.0 if reduced else smoothstep(0.0, 0.38, left))
	material_override.set_shader_parameter(&"wave", -1.0 if reduced else fposmod(age * 0.72, 1.0) * 1.65 - 0.35)


static func _build() -> ArrayMesh:
	var skin := SurfaceTool.new()
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(-3, 4):
		var columns := 4 if row % 2 else 5
		for i in columns:
			var center := Vector2(2.0 * i - columns + 1.0, row * sqrt(3.0))
			var rank := (row + 3.0 + absf(center.x) * 0.18) / 7.0
			for corner in 6:
				skin.set_uv(Vector2(0, rank))
				skin.add_vertex(_on_shell(center) * 1.054)
				skin.set_uv(Vector2(1, rank))
				for j in [corner, corner + 1]:
					var offset := Vector2.from_angle(PI / 6.0 + j * PI / 3.0) * 1.13
					skin.add_vertex(_on_shell(center + offset))
	return skin.commit()


static func _on_shell(p: Vector2) -> Vector3:
	var z := p.y / 6.36
	var radius := sqrt(maxf(0.01, 1.0 - pow(z, 4)))
	return Vector3(sin(p.x * 0.30) * radius, cos(p.x * 0.30) * radius, z)
