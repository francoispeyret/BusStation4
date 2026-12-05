extends Node3D
## Brice, sa planche et le pavillon blanc de la scène de victoire.

const SKIN := Color("#d28c53")
const SHIRT := Color("#60a719")
const SHIRT_EDGE := Color("#2d641e")
const SHORTS := Color("#294d68")
const HAIR := Color("#e9b64d")
const IVORY := Color("#fff1c8")
const CORD := Color("#3d292b")

var _sphere := SphereMesh.new()
var _limb := CylinderMesh.new()
var _rider := Node3D.new()
var _chest := Node3D.new()
var _arm: Array[Node3D] = []
var _flag := Node3D.new()


func _init() -> void:
	name = "BriceDOsgord"
	_sphere.radial_segments = 10
	_sphere.rings = 5
	_limb.radial_segments = 8
	_limb.top_radius = 0.41
	_limb.bottom_radius = 0.50
	_limb.height = 1.0
	_piece(self, _longboard(), Vector3.ZERO, Vector3.ONE, Color.WHITE)
	add_child(_rider)
	_rider.rotation.y = -0.92
	_rider.add_child(_chest)
	_legs()
	_upper_body()
	_make_flag()
	pose(0.0, 0.0, 0.0, false)


func pose(time: float, throw: float, farewell: float, reduced_motion: bool) -> void:
	var balance := sin(time * 3.2) * (0.03 if reduced_motion else 0.085)
	_chest.rotation.z = balance - 0.20 * throw
	var raise_flag := smoothstep(0.01, 0.22, farewell)
	var shoulder := Vector3(0.38, 1.97, 0.0)
	var elbow := Vector3(0.70, 1.70, 0.13).lerp(Vector3(0.67, 1.98, 0.25), throw)
	var grip := Vector3(1.03, 1.66, 0.23).lerp(Vector3(0.91, 2.23, 0.84), throw)
	var wave := sin(time * 10.0) * (0.10 if reduced_motion else 0.24)
	elbow = elbow.lerp(Vector3(0.68, 2.19, 0.17), raise_flag)
	grip = grip.lerp(Vector3(0.82 + wave, 2.65, 0.19), raise_flag)
	_align_limb(_arm[0], shoulder, shoulder.lerp(elbow, 0.44), 0.26)
	_align_limb(_arm[1], shoulder.lerp(elbow, 0.34), elbow, 0.23)
	_align_limb(_arm[2], elbow, grip, 0.19)
	_arm[3].position = grip
	_flag.visible = raise_flag > 0.05
	_flag.position = grip
	_flag.rotation.z = -0.24 + wave * 2.2


func _legs() -> void:
	_oval(_rider, Vector3(-0.02, 1.21, 0.03), Vector3(0.76, 0.47, 0.55), SHORTS)
	for side: float in [-1.0, 1.0]:
		var hip := Vector3(side * 0.24, 1.26, 0.02)
		var knee := Vector3(side * 0.49, 0.73, 0.33 + side * 0.24)
		var ankle := Vector3(side * 0.54, 0.22, -0.16 - side * 0.15)
		_link(_rider, hip, hip.lerp(knee, 0.82), 0.36, SHORTS)
		_link(_rider, hip.lerp(knee, 0.71), knee, 0.29, SKIN)
		_oval(_rider, knee, Vector3(0.27, 0.24, 0.27), SKIN)
		_link(_rider, knee, ankle, 0.24, SKIN)
		_oval(_rider, ankle + Vector3(0.0, -0.025, 0.10), Vector3(0.25, 0.15, 0.47), SKIN)


func _upper_body() -> void:
	var torso := CylinderMesh.new()
	torso.top_radius = 0.46
	torso.bottom_radius = 0.34
	torso.height = 0.67
	torso.radial_segments = 10
	_piece(_chest, torso, Vector3(0.0, 1.63, 0.0), Vector3(1.0, 1.0, 0.63), SHIRT)
	_oval(_chest, Vector3(0.0, 1.90, 0.0), Vector3(0.82, 0.34, 0.58), SHIRT)
	_oval(_chest, Vector3(0.0, 2.04, 0.02), Vector3(0.45, 0.12, 0.39), SHIRT_EDGE)
	_oval(_chest, Vector3(0.0, 2.13, 0.03), Vector3(0.35, 0.40, 0.33), SKIN)
	var shoulder := Vector3(-0.39, 1.96, 0.0)
	var elbow := Vector3(-0.68, 1.68, -0.18)
	var grip := Vector3(-0.93, 1.55, -0.29)
	_link(_chest, shoulder, shoulder.lerp(elbow, 0.64), 0.30, SHIRT)
	_link(_chest, shoulder.lerp(elbow, 0.48), elbow, 0.25, SKIN)
	_link(_chest, elbow, grip, 0.20, SKIN)
	_oval(_chest, grip, Vector3(0.27, 0.18, 0.18), SKIN)
	for color: Color in [SHIRT, SKIN, SKIN]:
		_arm.append(_piece(_chest, _limb, Vector3.ZERO, Vector3.ONE, color))
	_arm.append(_oval(_chest, Vector3.ZERO, Vector3(0.25, 0.21, 0.19), SKIN))
	_head()
	_necklace()


func _head() -> void:
	_oval(_chest, Vector3(0.0, 2.44, 0.03), Vector3(0.71, 0.70, 0.62), SKIN)
	_oval(_chest, Vector3(0.0, 2.29, 0.15), Vector3(0.57, 0.35, 0.49), SKIN)
	_oval(_chest, Vector3(0.0, 2.49, 0.34), Vector3(0.16, 0.19, 0.18), SKIN.lightened(0.22))
	for side: float in [-1.0, 1.0]:
		_oval(_chest, Vector3(side * 0.33, 2.45, 0.03), Vector3(0.14, 0.21, 0.16), SKIN)
		_oval(_chest, Vector3(side * 0.13, 2.51, 0.32), Vector3(0.14, 0.063, 0.053), IVORY)
		_oval(_chest, Vector3(side * 0.13 - 0.02, 2.51, 0.35), Vector3(0.042, 0.052, 0.022), CORD)
		var brow := _oval(_chest, Vector3(side * 0.14, 2.57, 0.31), Vector3(0.17, 0.053, 0.062), HAIR.darkened(0.40))
		brow.rotation.z = side * 0.20
	var smile := _oval(_chest, Vector3(0.05, 2.32, 0.37), Vector3(0.28, 0.066, 0.062), CORD)
	smile.rotation.z = 0.22
	var teeth := _oval(_chest, Vector3(0.05, 2.34, 0.40), Vector3(0.20, 0.029, 0.028), IVORY)
	teeth.rotation.z = 0.22
	_oval(_chest, Vector3(0.02, 2.66, -0.067), Vector3(0.78, 0.42, 0.67), HAIR.darkened(0.17))
	for i in 4:
		var x := -0.31 + float(i) * 0.18
		var crest := 2.68 + 0.12 * sin(PI * (float(i) + 1.0) / 5.0)
		var lock := _oval(_chest, Vector3(x, crest, 0.14), Vector3(0.43, 0.25, 0.45),
			HAIR.lightened(0.28 * sin(i * 2.7)))
		lock.rotation.z = -0.62
		lock.rotation.x = 0.30
	for side: float in [-1.0, 1.0]:
		var lock := _oval(_chest, Vector3(side * 0.32, 2.54, -0.067), Vector3(0.23, 0.45, 0.43), HAIR)
		lock.rotation.z = -0.20 * side


func _necklace() -> void:
	var bead := Vector3(0.02, 1.73, 0.318)
	for side: float in [-1.0, 1.0]:
		var collar := Vector3(side * 0.17, 2.07, 0.14)
		var turn := Vector3(side * 0.27, 1.91, 0.27)
		_link(_chest, collar, turn, 0.032, CORD)
		_link(_chest, turn, bead, 0.032, CORD)
	_oval(_chest, bead, Vector3(0.070, 0.071, 0.067), CORD)
	var tooth := SurfaceTool.new()
	tooth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex: Vector3 in [Vector3(-0.12, 0.0, 0.0), Vector3(0.11, 0.007, 0.0),
			Vector3(0.00, -0.22, 0.026), Vector3(-0.12, 0.0, 0.0),
			Vector3(0.00, -0.22, 0.026), Vector3(0.004, -0.055, 0.082),
			Vector3(0.004, -0.055, 0.082), Vector3(0.00, -0.22, 0.026), Vector3(0.11, 0.007, 0.0)]:
		tooth.add_vertex(vertex)
	tooth.generate_normals()
	_piece(_chest, tooth.commit(), bead, Vector3.ONE, IVORY)


func _make_flag() -> void:
	_chest.add_child(_flag)
	_link(_flag, Vector3.DOWN * 0.22, Vector3.UP * 1.37, 0.064, Color("#965d3c"))
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var u := float(i) / 8.0
		var v := float(i + 1) / 8.0
		var a := _flag_point(u, true)
		var b := _flag_point(v, true)
		var c := _flag_point(v, false)
		var d := _flag_point(u, false)
		for vertex: Vector3 in [a, b, d, b, c, d]:
			cloth.add_vertex(vertex)
	cloth.generate_normals()
	var mesh := _piece(_flag, cloth.commit(), Vector3.ZERO, Vector3.ONE, Color("#fff6df"))
	var paint := mesh.material_override as StandardMaterial3D
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED


static func _flag_point(u: float, top: bool) -> Vector3:
	var ripple := sin(TAU * u * 1.3) * 0.18
	var sag := -0.27 * u * u
	return Vector3(u * 1.35, (1.32 if top else 0.44) + sag + ripple * 0.36, ripple)


func _oval(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	return _piece(parent, _sphere, at, size, color)


func _link(parent: Node3D, start: Vector3, end: Vector3, width: float, color: Color) -> MeshInstance3D:
	var joint := _piece(parent, _limb, Vector3.ZERO, Vector3.ONE, color)
	_align_limb(joint, start, end, width)
	return joint


static func _align_limb(mesh: Node3D, start: Vector3, end: Vector3, width: float) -> void:
	var axis := start - end
	var right := Vector3.FORWARD.cross(axis).normalized()
	var up := axis.normalized()
	mesh.transform = Transform3D(Basis(right * width, axis, right.cross(up) * width), (start + end) * 0.5)


static func _piece(parent: Node3D, mesh: Mesh, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.position = at
	piece.scale = size
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.80
	paint.emission_enabled = true
	paint.emission = color
	paint.emission_energy_multiplier = 0.30
	piece.material_override = paint
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece


static func _longboard() -> ArrayMesh:
	const LONGITUDE := [-2.95, -2.76, -2.40, -1.85, -1.10, 0.0, 1.15, 1.90, 2.42, 2.73, 2.87]
	const OUTLINE := [0.02, 0.33, 0.56, 0.68, 0.77, 0.79, 0.76, 0.66, 0.53, 0.38, 0.03]
	const WIDTHS := [-1.0, -0.87, -0.49, -0.42, -0.13, -0.04, 0.04, 0.13, 0.42, 0.49, 0.87, 1.0]
	const COLOR := ["#a63c23", "#e7974e", "#f9d697", "#e6a054", "#d88b41", "#8a401f",
		"#d88b41", "#e6a054", "#f9d697", "#e7974e", "#a63c23"]
	var board := SurfaceTool.new()
	board.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in LONGITUDE.size() - 1:
		for rail in WIDTHS.size() - 1:
			var a := _deck_point(WIDTHS[rail], OUTLINE[row], LONGITUDE[row])
			var b := _deck_point(WIDTHS[rail + 1], OUTLINE[row], LONGITUDE[row])
			var c := _deck_point(WIDTHS[rail + 1], OUTLINE[row + 1], LONGITUDE[row + 1])
			var d := _deck_point(WIDTHS[rail], OUTLINE[row + 1], LONGITUDE[row + 1])
			var pigment := Color(COLOR[rail])
			if row < 2 and rail not in [0, 5, 10]:
				pigment = Color("#119797") if row == 0 else Color("#79cdb3")
			board.set_color(pigment.lightened((row % 3) * 0.024))
			for vertex: Vector3 in [a, b, d, b, c, d]:
				board.add_vertex(vertex)
		for side: float in [-1.0, 1.0]:
			var at := _deck_point(side, OUTLINE[row], LONGITUDE[row])
			var next := _deck_point(side, OUTLINE[row + 1], LONGITUDE[row + 1])
			var low := Vector3(at.x * 0.89, at.y - 0.12, at.z)
			var low_next := Vector3(next.x * 0.89, next.y - 0.12, next.z)
			board.set_color(Color("#b9512c"))
			var triangles := [at, next, low, next, low_next, low]
			if side > 0.0:
				triangles.reverse()
			for vertex: Vector3 in triangles:
				board.add_vertex(vertex)
	board.generate_normals()
	return board.commit()


static func _deck_point(width: float, outline: float, z: float) -> Vector3:
	var rocker := 0.20 * pow(absf(z) / 2.95, 4.0)
	return Vector3(width * outline, 0.13 + rocker + 0.045 * (1.0 - width * width), z)
