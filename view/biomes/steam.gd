extends MultiMeshInstance3D
## Un seul lot par source. Les volutes suivent le temps de course publié
## par RoadView, sans particules à restaurer après une pause ou un chargement.

enum Kind { VENT, CRATER, RING, THREAD }
const COUNT := [19, 37, 64, 13]
static var _sprites: Array[QuadMesh] = []


func _init(kind: Kind, phase := 0.0) -> void:
	name = ["Fumerolle", "Panache", "Anneau", "Filet"][kind]
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _sprites.is_empty():
		for i in Kind.size():
			var paint := ShaderMaterial.new()
			paint.shader = preload("res://view/biomes/steam.gdshader")
			paint.set_shader_parameter("kind", i)
			var sprite := QuadMesh.new()
			sprite.material = paint
			_sprites.append(sprite)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = _sprites[kind]
	batch.instance_count = COUNT[kind]
	for i in batch.instance_count:
		var t := float(i) / batch.instance_count
		var angle := t * TAU
		var point := Vector3.ZERO
		if kind == Kind.RING:
			point = Vector3(cos(angle), sin(angle), 0.07 * sin(3.0 * angle))
		elif kind == Kind.THREAD:
			point = Vector3(t, 0.05 * sin(angle), 0.04 * sin(2 * angle))
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY, point))
		batch.set_instance_custom_data(i, Color(t, fposmod(phase * 0.13, 1.0), fposmod(i * 0.618, 1.0), 1.0))
	var reach := [18.0, 126.0, 1.8, 1.8]
	var extent := Vector3.ONE * float(reach[kind])
	batch.custom_aabb = AABB(-extent, 2.0 * extent)
	multimesh = batch
	extra_cull_margin = 48.0
