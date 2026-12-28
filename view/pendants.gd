@tool
extends Node3D
## Suspension Blender commune aux deux travées, avec le pivot au centre de l’abat-jour.

const Model := preload("res://assets/pendant.glb")
const MOTION_FPS := 30.0
const RIM_DROP := .18

var mounts: Array[Node3D] = []
var cables: Array[Cable] = []
var _anchors: Array[Vector3] = []
var _links := MultiMesh.new()
var _elapsed := 0.0


# Câble de masse répartie. Point 0 fixé au plafond, six tronçons souples, puis
# la douille et le centre de masse de la lampe reliés par une tige rigide.
class Cable:
	const LINKS := 6
	const CENTER := LINKS + 1
	const NECK := .35
	const STEPS := 4
	const DT := 1.0 / (MOTION_FPS * STEPS)
	const GRAVITY := 9.81
	const INV_MASS := [0.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.4, 0.12]

	var points := PackedVector3Array()
	var _previous := PackedVector3Array()
	var remaining := 0
	var _drop: float
	var _segment: float

	func _init(drop: float) -> void:
		_drop = drop
		_segment = (drop - NECK) / LINKS
		points.resize(CENTER + 1)
		reset()

	func reset() -> void:
		for i in LINKS + 1:
			points[i] = Vector3.DOWN * i * _segment
		points[CENTER] = Vector3.DOWN * _drop
		_previous = points.duplicate()
		remaining = 0

	func kick(direction: float) -> void:
		# Pousser l’abat-jour et sa douille. Borner l’énergie cinétique disponible
		# en fonction de la hauteur déjà gagnée, même après des clics rapprochés.
		var height := _drop + points[CENTER].y
		var limit := sqrt(maxf(0.0, 2.45 * 2.45 - 2.0 * GRAVITY * height))
		var impulse := Vector3(direction, 0.0, -0.13) * 1.95
		for i in [LINKS, CENTER]:
			var velocity := (points[i] - _previous[i]) / DT + impulse
			_previous[i] = points[i] - velocity.limit_length(limit) * DT
		remaining = roundi(14.0 / DT)

	func advance(frames: int) -> void:
		if remaining <= 0:
			return
		var steps := mini(frames * STEPS, remaining)
		remaining -= steps
		if remaining == 0:
			reset()
			return
		for step in steps:
			# Intégration de Verlet à 120 Hz, amortissement et projection des longueurs.
			for i in range(1, CENTER + 1):
				var point := points[i]
				points[i] += (point - _previous[i]) * 0.993 + Vector3.DOWN * (GRAVITY * DT * DT)
				_previous[i] = point
			for iteration in 12:
				for i in range(1, CENTER + 1):
					var delta := points[i] - points[i - 1]
					var length := NECK if i == CENTER else _segment
					var correction := delta - delta.normalized() * length
					var share: float = INV_MASS[i] / (INV_MASS[i] + INV_MASS[i - 1])
					points[i] -= correction * share
					points[i - 1] += correction * (1.0 - share)


func build(centers: Array, ceiling: float) -> void:
	set_process(false)
	var wire := CylinderMesh.new()
	wire.top_radius = .034
	wire.bottom_radius = .034
	wire.height = 1.0
	wire.radial_segments = 12
	wire.rings = 0
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color("202036")
	wire.material = rubber
	_links.transform_format = MultiMesh.TRANSFORM_3D
	_links.mesh = wire
	_links.instance_count = centers.size() * Cable.LINKS
	var bundle := MultiMeshInstance3D.new()
	bundle.multimesh = _links
	add_child(bundle)
	var filament := StandardMaterial3D.new()
	filament.emission_enabled = true
	filament.emission = Color("ffcf74")
	filament.emission_energy_multiplier = 3.4
	for center: Vector3 in centers:
		var mount: Node3D = Model.instantiate()
		var i := mounts.size()
		mount.name = "Lampe%d" % i
		var bulb: MeshInstance3D = mount.get_node("Bulb")
		bulb.material_override = filament
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mount)
		mounts.append(mount)
		_anchors.append(Vector3(center.x, ceiling, center.z))
		cables.append(Cable.new(ceiling - center.y))
		pose(i, 0.0)


func anchor(index: int) -> Vector3:
	return to_global(_anchors[index])


func pick(origin: Vector3, direction: Vector3) -> int:
	# La zone de clic suit l’abat-jour, la douille et l’ampoule même inclinés.
	const SHADE := AABB(Vector3(-.60, -.22, -.60), Vector3(1.20, .39, 1.20))
	const SOCKET := AABB(Vector3(-.22, -.34, -.22), Vector3(.44, .7, .44))
	for i in mounts.size():
		var inverse := mounts[i].global_transform.affine_inverse()
		var start := inverse * origin
		var ray := inverse.basis * direction
		if SHADE.intersects_ray(start, ray) != null or SOCKET.intersects_ray(start, ray) != null:
			return i
	return -1


func kick(index: int, direction: float) -> void:
	if index < 0 or index >= cables.size():
		return
	var side := signf(direction)
	if side == 0.0:
		side = -1.0 if _anchors[index].x > 0.0 else 1.0
	cables[index].kick(side)


func reset() -> void:
	set_process(false)
	_elapsed = 0.0
	for i in cables.size():
		cables[i].reset()
		pose(i, 0.0)


func advance(frames: int) -> void:
	for cable in cables:
		cable.advance(frames)


func pose(index: int, angle: float) -> void:
	var wind := Transform3D(Basis(Vector3.BACK, angle), _anchors[index])
	var points := cables[index].points
	var top := wind.origin
	for i in Cable.LINKS:
		var end := wind * points[i + 1]
		var basis := Basis(Quaternion(Vector3.UP, (top - end).normalized()))
		# Léger recouvrement pour éviter les fentes aux articulations.
		basis.y *= top.distance_to(end) + 0.012
		_links.set_instance_transform(index * Cable.LINKS + i, Transform3D(basis, (top + end) * 0.5))
		top = end
	var center := wind * points[Cable.CENTER]
	var tilt := Basis(Quaternion(Vector3.UP, (top - center).normalized()))
	mounts[index].transform = Transform3D(tilt, center)


func _process(delta: float) -> void:
	# Dans le hangar, seul un clic réveille les lampes. Dans le garage, le
	# courant d’air et les éclairages suivent l’horloge du reste du décor.
	_elapsed += delta * MOTION_FPS
	var frames := floori(_elapsed)
	if frames < 1:
		return
	_elapsed -= frames
	advance_hanging(mini(4, frames))


func advance_hanging(frames: int) -> void:
	advance(frames)
	var active := false
	for i in cables.size():
		pose(i, 0.0)
		active = active or cables[i].remaining > 0
	set_process(active)
