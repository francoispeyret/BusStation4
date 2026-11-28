extends RefCounted
## Trois silhouettes à l'échelle de la route, l'avant orienté vers -Z comme la flotte.
## Chaque côté de clignotant regroupe ses lentilles avant et arrière.

const BODY := 0
const TRIM := 1
const HEADLIGHTS := 2
const TAILLIGHTS := 3
const LEFT_INDICATOR := 4
const RIGHT_INDICATOR := 5
const PALETTE := [Color("#ec584f"), Color("#ffb642"), Color("#207db1"), Color("#5dbca5"),
	Color("#e4e0cb"), Color("#9369c6"), Color("#94ba51"), Color("#e57b9b")]
const RUBBER := Color("#29343d")
const CHROME := Color("#c6d1ce")
const GLASS := Color("#45697e")
const SKY_GLASS := Color("#8eb8c7")

# Demi-longueur, hauteur de ceinture et de toit, débuts/fins du vitrage au pied et au toit.
const PROFILES := [
	[1.68, 0.89, 1.52, -1.01, 1.41, -0.47, 1.06], # Citadine à hayon court.
	[2.04, 0.94, 1.55, -1.02, 1.80, -0.43, 1.56], # Break à galerie.
	[1.95, 0.76, 1.22, -0.89, 1.39, -0.27, 0.64], # Coupé à capot long.
]

var _surfaces: Array[SurfaceTool] = []

func build(variant: int) -> ArrayMesh:
	for i in RIGHT_INDICATOR + 1:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_smooth_group(-1)
		_surfaces.append(surface)
	var p: Array = PROFILES[variant]
	var end: float = p[0]
	var belt: float = p[1]
	var roof: float = p[2]
	# Les coins coupés de la caisse dégagent les roues et arrondissent les pare-chocs.
	var bottom := _ring(0.74, 0.27, end - 0.09)
	var waist := _ring(0.85, belt - 0.18, end)
	var hood := _ring(0.80, belt, end - 0.11)
	_join(bottom, waist, BODY)
	_join(waist, hood, BODY)
	_cap(hood, BODY)
	bottom.reverse()
	_cap(bottom, TRIM, RUBBER)

	var sill := PackedVector3Array([Vector3(-0.77, belt, p[3]), Vector3(0.77, belt, p[3]),
		Vector3(0.77, belt, p[4]), Vector3(-0.77, belt, p[4])])
	var top := PackedVector3Array([Vector3(-0.63, roof, p[5]), Vector3(0.63, roof, p[5]),
		Vector3(0.63, roof, p[6]), Vector3(-0.63, roof, p[6])])
	_join(sill, top, BODY)
	_cap(top, BODY)
	for i in 4:
		var next := (i + 1) % 4
		var corners := PackedVector3Array([sill[i], sill[next], top[next], top[i]])
		# La fine bordure de carrosserie et les montants découpent le vitrage.
		_pane(corners, 0.07, 0.93, 0.10, 0.90, GLASS, 0.003)
		_pane(corners, 0.08, 0.92, 0.72, 0.87, SKY_GLASS, 0.005)
		if i % 2 == 1:
			var pillar := 0.52 if i == 1 else 0.48
			_pane(corners, pillar - 0.018, pillar + 0.018, 0.09, 0.91, RUBBER, 0.008)

	for sign_z: float in [-1.0, 1.0]:
		var face := sign_z * (end - 0.035)
		var light_y := belt - 0.20
		var lens := HEADLIGHTS if sign_z < 0 else TAILLIGHTS
		for side: float in [-1.0, 1.0]:
			_box(Vector3(side * 0.47, light_y, face), Vector3(0.32, 0.155, 0.10), TRIM, RUBBER)
			_box(Vector3(side * 0.47, light_y, face + sign_z * 0.045), Vector3(0.27, 0.115, 0.035), lens)
			var indicator := LEFT_INDICATOR if side < 0.0 else RIGHT_INDICATOR
			_box(Vector3(side * 0.72, light_y + 0.04, face - sign_z * 0.025),
				Vector3(0.26, 0.20, 0.22), indicator)
			_wheel(side, sign_z * (end - 0.58))
		_box(Vector3(0, 0.39, face), Vector3(1.40, 0.12, 0.15), TRIM, RUBBER)
		_box(Vector3(0, 0.49, face + sign_z * 0.058), Vector3(0.31, 0.10, 0.035), TRIM, CHROME)
		if sign_z < 0.0:
			_box(Vector3(0, light_y, face + sign_z * 0.04), Vector3(0.56, 0.09, 0.04), TRIM, RUBBER)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * 0.83, belt + 0.08, p[3] + 0.27), Vector3(0.21, 0.13, 0.17), BODY)
		_box(Vector3(side * 0.83, belt - 0.09, 0.05), Vector3(0.03, 0.045, 0.17), TRIM, CHROME)
		if variant == 1:
			_box(Vector3(side * 0.50, roof + 0.045, 0.58), Vector3(0.065, 0.09, 1.75), TRIM, RUBBER)
	if variant == 1:
		for z: float in [-0.06, 1.17]:
			_box(Vector3(0, roof + 0.11, z), Vector3(1.15, 0.045, 0.065), TRIM, CHROME)
	var mesh := ArrayMesh.new()
	for surface in _surfaces:
		surface.generate_normals()
		surface.index()
		surface.commit(mesh)
	_surfaces.clear()
	return mesh

func _ring(width: float, y: float, end: float) -> PackedVector3Array:
	return PackedVector3Array([Vector3(-width + 0.15, y, -end), Vector3(width - 0.15, y, -end),
		Vector3(width, y, -end + 0.20), Vector3(width, y, end - 0.20),
		Vector3(width - 0.15, y, end), Vector3(-width + 0.15, y, end),
		Vector3(-width, y, end - 0.20), Vector3(-width, y, -end + 0.20)])

func _join(lower: PackedVector3Array, upper: PackedVector3Array, material: int, color := Color.WHITE) -> void:
	for i in lower.size():
		var next := (i + 1) % lower.size()
		_quad(lower[i], lower[next], upper[next], upper[i], material, color)

func _cap(ring: PackedVector3Array, material: int, color := Color.WHITE) -> void:
	for i in range(1, ring.size() - 1):
		_tri(ring[0], ring[i], ring[i + 1], material, color)

func _pane(face: PackedVector3Array, left: float, right: float, low: float, high: float, color: Color, lift: float) -> void:
	var normal := (face[3] - face[0]).cross(face[1] - face[0]).normalized() * lift
	var a := face[0].lerp(face[1], left) + normal
	var b := face[0].lerp(face[1], right) + normal
	var c := face[3].lerp(face[2], right) + normal
	var d := face[3].lerp(face[2], left) + normal
	_quad(a.lerp(d, low), b.lerp(c, low), b.lerp(c, high), a.lerp(d, high), TRIM, color)

func _box(center: Vector3, size: Vector3, material: int, color := Color.WHITE) -> void:
	var half := size * 0.5
	var base := PackedVector3Array([center + Vector3(-half.x, -half.y, -half.z),
		center + Vector3(half.x, -half.y, -half.z), center + Vector3(half.x, -half.y, half.z),
		center + Vector3(-half.x, -half.y, half.z)])
	var top := base * Transform3D(Basis.IDENTITY, Vector3.DOWN * size.y)
	_join(base, top, material, color)
	_cap(top, material, color)
	base.reverse()
	_cap(base, material, color)

func _wheel(side: float, z: float) -> void:
	var axis := Vector3(side * 0.87, 0.32, z)
	var rim := PackedVector3Array()
	var outer := PackedVector3Array()
	var inner := PackedVector3Array()
	for i in 12:
		var angle := -side * TAU * i / 12.0
		var spoke := Vector3(0, cos(angle), sin(angle))
		outer.append(axis + spoke * 0.32)
		inner.append(axis + spoke * 0.32 - Vector3.RIGHT * side * 0.17)
		rim.append(axis + spoke * 0.17 + Vector3.RIGHT * side * 0.009)
	_join(inner, outer, TRIM, RUBBER)
	_cap(outer, TRIM, RUBBER)
	_cap(rim, TRIM, CHROME)

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, material: int, color: Color) -> void:
	_tri(a, b, c, material, color)
	_tri(a, c, d, material, color)

func _tri(a: Vector3, b: Vector3, c: Vector3, material: int, color: Color) -> void:
	var surface := _surfaces[material]
	surface.set_color(color)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)
