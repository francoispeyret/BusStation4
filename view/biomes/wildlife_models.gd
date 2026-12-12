extends RefCounted
## Chaque silhouette est un seul maillage pondéré. Les squelettes restent individuels.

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
	"walker0": preload("res://assets/inhabitants/walker0.glb"),
	"walker1": preload("res://assets/inhabitants/walker1.glb"),
	"walker2": preload("res://assets/inhabitants/walker2.glb"),
	"skier0": preload("res://assets/inhabitants/skier0.glb"),
	"skier1": preload("res://assets/inhabitants/skier1.glb"),
	"skier2": preload("res://assets/inhabitants/skier2.glb"),
}
static var _bounds: Dictionary[String, AABB] = {}
static var _paint: ShaderMaterial

static func bounds(kind: String) -> AABB:
	if not _bounds.has(kind):
		var model: Node3D = SCENES[kind].instantiate()
		var body: MeshInstance3D = model.get_node("Rig/Skeleton3D/Body")
		_bounds[kind] = body.mesh.get_aabb()
		model.free()
	return _bounds[kind]

static func instantiate(kind: String) -> Node3D:
	if not _paint:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://view/passenger.gdshader")
		# À ciel ouvert, conserver le contraste des volumes en plein soleil.
		_paint.set_shader_parameter(&"daylight_fill", 0.245)
	var model: Node3D = SCENES[kind].instantiate()
	var body: MeshInstance3D = model.get_node("Rig/Skeleton3D/Body")
	body.material_override = _paint
	return model
