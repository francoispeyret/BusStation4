@tool
extends RefCounted
## Assemble les pièces d’un même poste en un maillage à facettes et couleurs de sommet.
## Les fonctions de dessin utilisent le repère local « frame », avec Y vers le haut.

var frame := Transform3D.IDENTITY
var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _indices := PackedInt32Array()


func finish() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var start := _vertices.size()
	var normal := (frame.basis * (b - a)).cross(frame.basis * (c - a)).normalized()
	for p: Vector3 in [a, b, c]:
		_vertices.append(frame * p)
		_normals.append(normal)
		_colors.append(color)
	_indices.append(start)
	_indices.append(start + 2)
	_indices.append(start + 1)


func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var start := _vertices.size()
	tri(a, b, c, color)
	_vertices.append(frame * d)
	_normals.append(_normals[start])
	_colors.append(color)
	_indices.append(start)
	_indices.append(start + 3)
	_indices.append(start + 2)


func box(center: Vector3, size: Vector3, color: Color, basis := Basis.IDENTITY, bevel := 0.0) -> void:
	var h := size * 0.5
	var cut := minf(bevel, h[h.min_axis_index()] * 0.99)
	var inner := h - Vector3.ONE * cut
	for i in 3:
		var j := (i + 1) % 3
		var k := (i + 2) % 3
		var u := basis[j] * inner[j]
		for sign_i: float in [-1.0, 1.0]:
			var normal := basis[i] * sign_i
			var p := center + normal * h[i]
			var v := basis[k] * inner[k] * sign_i
			quad(p - u - v, p + u - v, p + u + v, p - u + v, color)
			if cut > 0.0:
				for sign_j: float in [-1.0, 1.0]:
					var edge := p + u * sign_j
					var offset := (basis[j] * sign_j - normal) * cut
					var span := v * sign_j
					quad(edge - span, edge + offset - span, edge + offset + span, edge + span, color)
	if cut > 0.0:
		for corner in 8:
			var signs := Vector3(1 if corner & 1 else -1, 1 if corner & 2 else -1, 1 if corner & 4 else -1)
			var p := center + basis * (inner * signs)
			var x := p + basis.x * signs.x * cut
			var y := p + basis.y * signs.y * cut
			var z := p + basis.z * signs.z * cut
			if signs.x * signs.y * signs.z > 0:
				tri(x, y, z, color)
			else:
				tri(x, z, y, color)


func _perpendicular(axis: Vector3) -> Vector3:
	return axis.cross(Vector3.UP if absf(axis.y) < 0.99 else Vector3.BACK).normalized()


func beam(a: Vector3, b: Vector3, width: float, depth: float, color: Color) -> void:
	var axis := (b - a).normalized()
	var x := _perpendicular(axis)
	box((a + b) * 0.5, Vector3(width, depth, a.distance_to(b)), color, Basis(x, axis.cross(x), axis))


func cylinder(a: Vector3, b: Vector3, radius: float, color: Color, sides := 12, end_radius := -1.0) -> void:
	_lathe(a, b, radius, radius if end_radius < 0 else end_radius, 0, color, sides)


func tube(a: Vector3, b: Vector3, outer_radius: float, inner_radius: float, color: Color, sides := 16) -> void:
	_lathe(a, b, outer_radius, outer_radius, inner_radius, color, sides)


func _lathe(a: Vector3, b: Vector3, r: float, end: float, hole: float, color: Color, sides: int) -> void:
	var axis := (b - a).normalized()
	var u := _perpendicular(axis)
	var v := axis.cross(u)
	var prev := u
	for i in range(1, sides + 1):
		var angle := TAU * i / sides
		var n := u * cos(angle) + v * sin(angle)
		quad(a + prev * r, a + n * r, b + n * end, b + prev * end, color)
		if hole > 0.0:
			quad(a + prev * hole, b + prev * hole, b + n * hole, a + n * hole, color)
			quad(a + prev * r, a + prev * hole, a + n * hole, a + n * r, color)
			quad(b + prev * end, b + n * end, b + n * hole, b + prev * hole, color)
		else:
			tri(a, a + n * r, a + prev * r, color)
			tri(b, b + prev * end, b + n * end, color)
		prev = n


func torus(center: Vector3, axis: Vector3, major_radius: float, wire_radius: float, color: Color, segments := 20, sides := 6) -> void:
	var normal := axis.normalized()
	var u := _perpendicular(normal)
	var prev := u
	for i in range(1, segments + 1):
		var n := u.rotated(normal, TAU * i / segments)
		var a := center + prev * (major_radius + wire_radius)
		var b := center + n * (major_radius + wire_radius)
		for j in range(1, sides + 1):
			var angle := TAU * j / sides
			var radius := major_radius + wire_radius * cos(angle)
			var offset := center + normal * wire_radius * sin(angle)
			var c := offset + n * radius
			var d := offset + prev * radius
			quad(a, b, c, d, color)
			a = d
			b = c
		prev = n
