extends MeshInstance3D
## Caisse et roues du trafic. Les GLB sont convertis par tools/traffic_bake/bake.gd.

const MODELS := preload("res://view/traffic_models.res")
const CAR_COUNT := 3

var wheels: Array[MeshInstance3D] = []
var _close: Mesh
var _distant: Mesh


static func model(kind: String, variant := 0) -> Mesh:
	var key := "car%d" % posmod(variant, CAR_COUNT) if kind == "car" else kind
	var id := MODELS.find_item_by_name(key)
	return MODELS.get_item_mesh(id) if id >= 0 else null


func _init(kind: String, variant := 0) -> void:
	_close = model(kind, variant)
	_distant = _close.get_meta("lod1", _close)
	mesh = _close
	for axle: Dictionary in mesh.get_meta("wheels"):
		var wheel := MeshInstance3D.new()
		wheel.mesh = axle.mesh
		wheel.position = axle.position
		wheels.append(wheel)
		add_child(wheel)


func set_nearby(nearby: bool) -> void:
	var target := _close if nearby else _distant
	if mesh == target:
		return
	# Les deux niveaux ont les mêmes pivots et les mêmes emplacements de
	# matériaux. Conserver les nœuds, le braquage, les feux et la peinture.
	mesh = target
	var axles: Array = mesh.get_meta("wheels")
	for index in wheels.size():
		wheels[index].mesh = axles[index].mesh


func roll(metres: float, steering: float) -> void:
	for wheel in wheels:
		# Les pivots sont à une hauteur d'un rayon, y compris les deux
		# diamètres du tracteur. L'avant du véhicule est vers -Z.
		var angle := -fposmod(metres / wheel.position.y, TAU)
		wheel.rotation = Vector3(angle, steering if wheel.position.z < 0.0 else 0.0, 0)
