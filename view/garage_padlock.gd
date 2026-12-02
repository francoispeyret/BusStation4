extends Node3D
## Cadenas placé devant la silhouette sur l'axe qui la relie à la caméra.

const PaintedMesh := preload("res://view/painted_mesh.gd")
const SHACKLE_HINGE := 0.52
const SHACKLE_THICKNESS := 0.12

var _shackle: MeshInstance3D
var _departure := 0.0


func _init() -> void:
	name = "GaragePadlock"
	hide()


func _ready() -> void:
	var steel := _metal(Color("#b4c3ca"), 0.66, 0.30)
	var brass := _metal(Color("#be812b"), 0.42, 0.38)
	var face := _metal(Color("#fac364"), 0.32, 0.34)
	var recess := _metal(Color("#251b19"), 0.0, 0.78)

	_shackle = _part(_shackle_mesh(), steel, Vector3(SHACKLE_HINGE, 0.0, 0.0))

	_part(_beveled_box(Vector3(1.64, 1.13, 0.52), 0.19, 0.075), brass, Vector3(0.0, -0.29, 0.0))
	_part(_beveled_box(Vector3(1.43, 0.91, 0.13), 0.13, 0.045), face, Vector3(0.0, -0.29, 0.26))
	_part(_beveled_box(Vector3(1.48, 0.08, 0.54), 0.045, 0.018), brass, Vector3(0.0, -0.68, 0.0))
	var socket := CylinderMesh.new()
	socket.top_radius = 0.14
	socket.bottom_radius = 0.14
	socket.height = 0.012
	socket.radial_segments = 16
	for side: float in [-1.0, 1.0]:
		_part(socket, recess, Vector3(side * SHACKLE_HINGE, 0.278, 0.0))

	var keyhole := CylinderMesh.new()
	keyhole.top_radius = 0.128
	keyhole.bottom_radius = 0.128
	keyhole.height = 0.018
	keyhole.radial_segments = 16
	keyhole.rings = 1
	_part(keyhole, recess, Vector3(0.0, -0.20, 0.329)).rotation.x = PI * 0.5
	_part(_beveled_box(Vector3(0.15, 0.24, 0.022), 0.026, 0.006), recess, Vector3(0.0, -0.34, 0.328))


func set_unlock_pose(progress: float, reduced_motion: bool) -> void:
	var lift := smoothstep(0.13, 0.40, progress)
	var swing := smoothstep(0.31, 0.57, progress)
	_shackle.position.y = 0.42 * lift
	_shackle.rotation.y = 0.82 * swing
	_departure = 0.0 if reduced_motion else smoothstep(0.57, 0.96, progress)


func frame(center: Vector3, camera: Camera3D) -> void:
	var eye := camera.global_position
	var position_on_axis := center.lerp(eye, 0.47)
	var face_camera := Basis.looking_at(eye - position_on_axis, camera.global_basis.y, true)
	var turn := Basis.from_euler(Vector3(-0.08 + 0.36 * _departure, 0.34, -0.065 - 0.50 * _departure))
	var drop := Vector3(0.80 * _departure, -2.10 * _departure * _departure, -0.40 * _departure)
	var size := lerpf(1.0, 0.05, _departure)
	global_transform = Transform3D((face_camera * turn).scaled(Vector3.ONE * size),
		position_on_axis + face_camera * drop)


func _part(mesh: Mesh, paint: Material, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	if mesh is PrimitiveMesh:
		mesh.material = paint
	else:
		mesh.surface_set_material(0, paint)
	part.mesh = PaintedMesh.standard(mesh, [0])
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.position = at
	add_child(part)
	return part


static func _metal(tint: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	paint.metallic = metallic
	paint.roughness = roughness
	paint.emission_enabled = true
	paint.emission = tint
	paint.emission_energy_multiplier = 0.24
	return paint


static func _shackle_mesh() -> ArrayMesh:
	# L'anse se lève puis pivote autour de la jambe droite, plus longue.
	const ARC_SEGMENTS := 20
	const TUBE_SIDES := 12
	var path := PackedVector2Array([Vector2(-SHACKLE_HINGE, 0.02)])
	for step in ARC_SEGMENTS + 1:
		var angle := PI * (1.0 - float(step) / ARC_SEGMENTS)
		path.append(Vector2(SHACKLE_HINGE * cos(angle), 0.38 + 0.66 * sin(angle)))
	path.append(Vector2(SHACKLE_HINGE, -0.37))
	var rings: Array[PackedVector3Array] = []
	for index in path.size():
		var tangent := (path[mini(index + 1, path.size() - 1)] - path[maxi(0, index - 1)]).normalized()
		var outward := Vector2(-tangent.y, tangent.x)
		var ring := PackedVector3Array()
		for side in TUBE_SIDES:
			var angle := TAU * float(side) / TUBE_SIDES
			var point := path[index] + outward * (SHACKLE_THICKNESS * cos(angle))
			ring.append(Vector3(point.x - SHACKLE_HINGE, point.y, SHACKLE_THICKNESS * sin(angle)))
		rings.append(ring)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in rings.size() - 1:
		for side in TUBE_SIDES:
			var next := (side + 1) % TUBE_SIDES
			_triangle(tool, rings[index][side], rings[index + 1][side], rings[index + 1][next])
			_triangle(tool, rings[index][side], rings[index + 1][next], rings[index][next])
	tool.set_smooth_group(-1)
	var free_end := Vector3(path[0].x - SHACKLE_HINGE, path[0].y, 0.0)
	var hinge_end := Vector3(0.0, path[-1].y, 0.0)
	for side in TUBE_SIDES:
		var next := (side + 1) % TUBE_SIDES
		_triangle(tool, free_end, rings[0][side], rings[0][next])
		_triangle(tool, hinge_end, rings[-1][next], rings[-1][side])
	tool.generate_normals()
	tool.index()
	return tool.commit()


static func _beveled_box(size: Vector3, corner: float, bevel: float) -> ArrayMesh:
	var half := size * 0.5
	var outline := _rim(Vector2(half.x, half.y), corner)
	var inner := _rim(Vector2(half.x - bevel, half.y - bevel), corner - bevel)
	var surfaces: Array[PackedVector2Array] = [inner, outline, outline, inner]
	var depths := [-half.z, -half.z + bevel, half.z - bevel, half.z]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for i in outline.size():
		var next := (i + 1) % outline.size()
		_triangle(tool, Vector3(0.0, 0.0, depths[0]),
			_point(inner[i], depths[0]), _point(inner[next], depths[0]))
		_triangle(tool, Vector3(0.0, 0.0, depths[3]),
			_point(inner[next], depths[3]), _point(inner[i], depths[3]))
		for band in range(surfaces.size() - 1):
			var front := surfaces[band + 1]
			var rear := surfaces[band]
			var a := _point(front[i], depths[band + 1])
			var b := _point(front[next], depths[band + 1])
			var c := _point(rear[next], depths[band])
			var d := _point(rear[i], depths[band])
			_triangle(tool, a, b, c)
			_triangle(tool, a, c, d)
	tool.generate_normals()
	return tool.commit()


static func _rim(half: Vector2, corner: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-half.x + corner, -half.y), Vector2(half.x - corner, -half.y),
		Vector2(half.x, -half.y + corner), Vector2(half.x, half.y - corner),
		Vector2(half.x - corner, half.y), Vector2(-half.x + corner, half.y),
		Vector2(-half.x, half.y - corner), Vector2(-half.x, -half.y + corner),
	])


static func _point(on_rim: Vector2, depth: float) -> Vector3:
	return Vector3(on_rim.x, on_rim.y, depth)


static func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	tool.add_vertex(a)
	tool.add_vertex(b)
	tool.add_vertex(c)
