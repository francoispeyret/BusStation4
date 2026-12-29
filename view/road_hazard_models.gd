extends RefCounted
## Obstacles peints mis en cache par géométrie et par teinte.

const Creature := preload("res://view/road_creature.gd")
const Shape := preload("res://view/biomes/faceted_mesh.gd")
const Conifers := preload("res://view/biomes/painted_conifers.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const Hazards := preload("res://arcade/road_hazards.gd")
const BARK := Color("#694834")
const WOOD := Color("#c79b61")
const IRON := Color("#374249")
const ROCK_COLORS := {
	"forest": Color("#737974"), "hills": Color("#93765b"), "flowers": Color("#958668"), "mesa": Color("#bf8350"),
	"canyon": Color("#b86549"),
	"geode": Color("#7756ac"),
	"savanna": Color("#b85a35"),
	"caldera": Color("#625d88"),
	"desert": Color("#cea673"), "beach": Color("#d8b88b"), "snow": Color("#a4c4d2"),
	"swamp": Color("#8c7862"), "jungle": Color("#727369"),
}
const ROCK_PROFILES := [
	[5, 0.21, 1.04, Vector2(0.39, 0.48), Vector2(-0.31, 0.13)],
	[7, 0.33, 0.71, Vector2(0.67, 0.66), Vector2(0.11, -0.07)],
	[4, 0.46, 0.54, Vector2(0.92, 0.76), Vector2(0.07, -0.10)],
	[6, 0.16, 0.89, Vector2(0.27, 0.57), Vector2(0.43, 0.12)],
	[5, 0.53, 1.01, Vector2(0.50, 0.22), Vector2(-0.17, -0.38)],
	[8, 0.34, 0.83, Vector2(0.55, 0.85), Vector2(0.12, 0.18)],
]
static var _models: Dictionary[String, Mesh] = {}


static func model(kind: String, object: Dictionary) -> Mesh:
	if kind not in Hazards.DEFINITIONS or kind in Hazards.BREAKDOWNS:
		return null
	if kind in Creature.SCENES:
		return Creature.model(kind)
	var size := Hazards.visual_size(kind)
	if kind == "fallen_fir":
		var variant := posmod(int(object.get("variant", 0)), Hazards.FIR_VARIANTS)
		var fir_key := "fallen_fir_%d" % variant
		if not _models.has(fir_key):
			var standing := PaintedMesh.course(Conifers.make("forest", variant))
			_models[fir_key] = PaintedMesh.fit_to_size(standing, size, Basis(Vector3.RIGHT, -PI * 0.5))
		return _models[fir_key]
	var index := posmod(int(object.get("shape", 0)), ROCK_PROFILES.size())
	var rock_color: Color = ROCK_COLORS.get(object.get("biome", ""), ROCK_COLORS.forest)
	var key := "%s_%d_%s" % [kind, index, rock_color.to_html(false)] if kind == "boulder" else kind
	if _models.has(key):
		return _models[key]
	var shape := Shape.new()
	match kind:
		"tree_trunk": _trunk(shape)
		"boulder": _rock(shape, index, rock_color)
		"trash_bin": _trash_bin(shape)
		Hazards.DELIVERY_BOX: _delivery_box(shape)
		"washing_machine": _washing_machine(shape)
		"branch": _branch(shape)
		"sand_pile": _sand_pile(shape)
		Hazards.COW_PAT: _cow_pat(shape)
	var mesh := shape.mesh()
	if kind == "boulder":
		size.y = minf(size.y, 1.55 * mesh.get_aabb().size.y)
	_models[key] = PaintedMesh.fit_to_size(mesh, size)
	return _models[key]


static func _trunk(shape: Shape) -> void:
	# Garder les anneaux de coupe à l’intérieur des six mètres.
	var end_z := Hazards.TREE_HALF_LENGTH - 0.013
	var from := Vector3(0, 0.33, -end_z)
	var to := Vector3(0, 0.33, end_z)
	shape.tube(from, to, 0.28, 0.34, BARK, 10)
	for side: float in [-1, 1]:
		var radius := 0.265 if side < 0 else 0.322
		var face := from if side < 0 else to
		shape.tube(face - Vector3.BACK * side * 0.012, face + Vector3.BACK * side * 0.001,
			radius, radius, WOOD, 10)
		for ring in 3:
			var center := face + Vector3(0.017 * ring, -0.009 * ring, side * (0.002 + 0.004 * ring))
			var width := radius * (0.81 - 0.25 * ring)
			shape.tube(center, center + Vector3.BACK * side * 0.001, width, width, BARK.lightened(0.18), 9)
			shape.tube(center, center + Vector3.BACK * side * 0.003,
				width * 0.90, width * 0.90, WOOD.lightened(0.03 * ring), 9)
	shape.tube(Vector3(0.15, 0.45, 0.78), Vector3(0.30, 0.63, 0.93), 0.104, 0.054, BARK, 7)
	shape.tube(Vector3(-0.17, 0.47, -1.42), Vector3(-0.23, 0.62, -1.37), 0.078, 0.052, BARK, 6)


static func _rock(shape: Shape, index: int, color: Color) -> void:
	var profile: Array = ROCK_PROFILES[index]
	var sides: int = profile[0]
	var rise: float = profile[1]
	var height: float = profile[2]
	var top: Vector2 = profile[3]
	var lean: Vector2 = profile[4]
	var phase := index * 0.28
	var base := Shape.ring(Vector3.ZERO, Vector2(0.82, 0.65), sides, phase)
	var shoulder := Shape.ring(Vector3(0, rise, 0), Vector2(1.13, 0.90), sides, phase + 0.18)
	var crown := Shape.ring(Vector3(lean.x, height * 0.87, lean.y), top, sides, phase + 0.36)
	for facet in sides:
		shoulder[facet].y += 0.11 * sin(3.8 * facet + index)
		crown[facet].y += 0.084 * cos(2.2 * facet + index)
	for facet in sides:
		var next := (facet + 1) % sides
		shape.quad(base[facet], shoulder[facet], shoulder[next], base[next], color.darkened(0.11))
		shape.face(shoulder[facet], crown[facet], shoulder[next], color)
		shape.face(shoulder[next], crown[facet], crown[next], color.lightened(0.11))
	shape.cap(crown, Vector3(lean.x * 0.86, height, lean.y), color.lightened(0.16), true)


static func _trash_bin(shape: Shape) -> void:
	var paint := Color("#536259")
	shape.box(Vector3(0, 0.50, 0.03), Vector3(0.69, 0.83, 0.63), paint)
	shape.box(Vector3(0, 0.94, 0.02), Vector3(0.80, 0.12, 0.72), paint.lightened(0.18))
	shape.tube(Vector3(-0.29, 1.057, 0.24), Vector3(0.29, 1.057, 0.24), 0.031, 0.031, IRON, 6)
	for side: float in [-1, 1]:
		shape.tube(Vector3(side * 0.25, 0.15, 0.23), Vector3(side * 0.39, 0.15, 0.23),
			0.15, 0.15, IRON, 9)
		shape.box(Vector3(side * 0.24, 0.49, -0.29), Vector3(0.06, 0.55, 0.035), paint.lightened(0.11))


static func _delivery_box(shape: Shape) -> void:
	var cardboard := Color("#ba8b57")
	var tape := Color("#e4c185")
	shape.box(Vector3(0, 0.211, 0), Vector3(0.59, 0.422, 0.51), cardboard)
	shape.box(Vector3(0, 0.423, 0), Vector3(0.091, 0.006, 0.51), tape)
	for z: float in [-0.257, 0.257]:
		shape.box(Vector3(0, 0.339, z), Vector3(0.09, 0.166, 0.007), tape)
	shape.box(Vector3(0.142, 0.426, 0.06), Vector3(0.132, 0.004, 0.157), Color("#f1e4ce"))


static func _washing_machine(shape: Shape) -> void:
	var enamel := Color("#e1e3d6")
	shape.box(Vector3(0, 0.484, 0.025), Vector3(0.745, 0.895, 0.68), enamel)
	shape.box(Vector3(0, 0.80, -0.318), Vector3(0.72, 0.15, 0.033), Color("#b7c8ca"))
	shape.tube(Vector3(0, 0.44, -0.31), Vector3(0, 0.44, -0.361), 0.255, 0.231, IRON, 14)
	shape.tube(Vector3(0, 0.44, -0.360), Vector3(0, 0.44, -0.364), 0.183, 0.183, Color("#607983"), 14)
	shape.box(Vector3(-0.20, 0.791, -0.337), Vector3(0.19, 0.058, 0.016), enamel)
	shape.tube(Vector3(0.22, 0.805, -0.331), Vector3(0.22, 0.805, -0.355),
		0.053, 0.049, Color("#ddd8bd"), 8)


static func _branch(shape: Shape) -> void:
	# La fourche reste ouverte de face comme de côté après un quart de tour.
	var bark := Color("#c36b2e")
	var wood := Color("#ffda88")
	var base := Vector3(-1.32, 0.25, 1.16)
	var elbow := Vector3(-0.72, 0.19, 0.34)
	var fork := Vector3(-0.06, 0.15, 0.04)
	var cut := (base - elbow).normalized()
	shape.tube(base, elbow, 0.25, 0.19, bark, 8)
	shape.tube(base, base + cut * 0.025, 0.21, 0.206, wood, 8)
	shape.tube(elbow + cut * 0.08, fork, 0.19, 0.15, bark.lightened(0.08), 7)
	var stub := Vector3(-0.68, 0.47, 0.55)
	shape.tube(elbow, stub, 0.125, 0.085, bark, 6)
	shape.tube(stub, stub + (stub - elbow) * 0.05, 0.075, 0.07, wood, 6)
	var offshoot := Vector3(-1.04, 0.32, -0.46)
	shape.tube(elbow, offshoot, 0.13, 0.045, bark, 6)
	_branch_leaves(shape, offshoot, Vector3(-0.46, 0, -0.89))
	for direction: Vector3 in [Vector3(0.51, 0, -0.86), Vector3(0.84, 0, 0.54)]:
		var bend := fork + direction * 0.70
		var tip := bend + direction * 0.34 + Vector3(0.18, 0.18, -0.14)
		shape.tube(fork - direction * 0.07, bend, 0.15, 0.105, bark, 7)
		shape.tube(bend - direction * 0.07, tip, 0.10, 0.045, bark.lightened(0.14), 6)
		_branch_leaves(shape, tip, direction)


static func _branch_leaves(shape: Shape, stem: Vector3, direction: Vector3) -> void:
	var side := direction.cross(Vector3.UP)
	shape.leaf(stem, stem + direction * 0.68 + Vector3.UP * 0.15, 0.22, Color("#bddd38"))
	shape.leaf(stem, stem + direction * 0.22 + side * 0.54 - Vector3.UP * 0.17, 0.21, Color("#50ac44"))
	shape.leaf(stem, stem + direction * 0.17 - side * 0.48 + Vector3.UP * 0.04, 0.19, Color("#87cd30"))


static func _sand_pile(shape: Shape) -> void:
	var sand := Color("#d4a36a")
	var rim := Shape.ring(Vector3.ZERO, Vector2(1.04, 0.73), 10, 0.14)
	var waist := Shape.ring(Vector3(0.09, 0.24, -0.05), Vector2(0.60, 0.47), 10, 0.31)
	shape.bands(rim, waist, sand)
	shape.cap(waist, Vector3(0.31, 0.49, -0.12), sand.lightened(0.11), true)


static func _cow_pat(shape: Shape) -> void:
	var brown := Color("#664b2e")
	shape.oval(Vector3(0, 0.036, 0), Vector3(0.37, 0.036, 0.285), brown.darkened(0.10), 9, 0.43)
	shape.oval(Vector3(0.015, 0.075, 0.015), Vector3(0.27, 0.055, 0.216), brown, 8)
	shape.oval(Vector3(-0.025, 0.119, -0.017), Vector3(0.176, 0.061, 0.15), brown.lightened(0.06), 8)
	shape.oval(Vector3(-0.036, 0.16, 0.024), Vector3(0.090, 0.035, 0.087), brown.lightened(0.11), 7)
