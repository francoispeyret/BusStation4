extends RefCounted
## Chaque silhouette est un seul maillage pondéré. Les squelettes restent individuels.

const WALKERS := [
	preload("res://assets/inhabitants/coast.glb"),
	preload("res://assets/inhabitants/lina.glb"),
	preload("res://assets/inhabitants/maya.glb"),
	preload("res://assets/inhabitants/ravi.glb"),
	preload("res://assets/inhabitants/ama.glb"),
	preload("res://assets/inhabitants/ines.glb"),
	preload("res://assets/inhabitants/lucia.glb"),
	preload("res://assets/inhabitants/omar.glb"),
	preload("res://assets/inhabitants/kenji.glb"),
	preload("res://assets/inhabitants/sun.glb"),
	preload("res://assets/inhabitants/noah.glb"),
	preload("res://assets/inhabitants/sakura.glb"),
	preload("res://assets/inhabitants/jade.glb"),
	preload("res://assets/inhabitants/stella.glb"),
	preload("res://assets/inhabitants/walker2.glb"),
]
const SCENES := {
	"ewe": preload("res://assets/inhabitants/ewe.glb"),
	"swallow": preload("res://assets/inhabitants/swallow.glb"),
	"village_cat": preload("res://assets/inhabitants/village_cat.glb"),
	"stag": preload("res://assets/inhabitants/stag.glb"),
	"rock_lizard": preload("res://assets/inhabitants/rock_lizard.glb"),
	"condor": preload("res://assets/inhabitants/condor.glb"),
	"dromedary": preload("res://assets/inhabitants/dromedary.glb"),
	"fennec": preload("res://assets/inhabitants/fennec.glb"),
	"shore_crab": preload("res://assets/inhabitants/shore_crab.glb"),
	"seaTurtle0": preload("res://assets/inhabitants/seaTurtle0.glb"),
	"gull": preload("res://assets/inhabitants/gull.glb"),
	"cormorant": preload("res://assets/inhabitants/cormorant.glb"),
	"humpback0": preload("res://assets/inhabitants/humpback0.glb"),
	"pigeon": preload("res://assets/inhabitants/pigeon.glb"),
	"snow_hare": preload("res://assets/inhabitants/snow_hare.glb"),
	"skier0": preload("res://assets/inhabitants/skier0.glb"),
	"skier1": preload("res://assets/inhabitants/skier1.glb"),
	"skier2": preload("res://assets/inhabitants/skier2.glb"),
}
static var _bounds: Dictionary[String, AABB] = {}
static var _paint: ShaderMaterial
static var _textured: Dictionary[Texture2D, ShaderMaterial] = {}

static func scene(kind: String) -> PackedScene:
	if kind.begins_with("walker"):
		return WALKERS[int(kind.trim_prefix("walker"))]
	return SCENES.get(kind)

static func body_of(model: Node3D) -> MeshInstance3D:
	return model.get_node("Rig/Skeleton3D/Body")

static func bounds(kind: String) -> AABB:
	if not _bounds.has(kind):
		var model: Node3D = scene(kind).instantiate()
		_bounds[kind] = body_of(model).mesh.get_aabb()
		model.free()
	return _bounds[kind]

static func instantiate(kind: String) -> Node3D:
	if not _paint:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://view/passenger.gdshader")
		# À ciel ouvert, conserver le contraste des volumes en plein soleil.
		_paint.set_shader_parameter(&"daylight_fill", 0.245)
		_paint.set_shader_parameter(&"scenery", true)
	var model: Node3D = scene(kind).instantiate()
	var body := body_of(model)
	var source := body.get_active_material(0) as BaseMaterial3D
	if source and source.albedo_texture:
		# Les vêtements reçoivent uniquement la lumière du décor et des phares.
		var texture := source.albedo_texture
		if not _textured.has(texture):
			var paint := ShaderMaterial.new()
			paint.shader = preload("res://view/biomes/pedestrian.gdshader")
			paint.set_shader_parameter(&"albedo_texture", texture)
			_textured[texture] = paint
		body.material_override = _textured[texture]
	else:
		body.material_override = _paint
	return model
