extends BaseButton
## Comme dans le garage, l'enveloppe projetée de chaque pièce est cliquable.
## Le masque de rendu garde les creux et masque les faces cachées.
var pieces: Array[MeshInstance3D] = []
var _hulls: Array[PackedVector2Array] = []
var _extent := Rect2()
var blocked: Callable


func setup(group: Node3D, camera: Camera3D, mask: SubViewport) -> void:
	focus_mode = FOCUS_ALL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for piece in group.get_children():
		if not piece is MeshInstance3D:
			continue
		var copy := MeshInstance3D.new()
		copy.mesh = piece.mesh
		copy.transform = piece.global_transform
		mask.add_child(copy)
		pieces.append(copy)
		var view: Transform3D = camera.global_transform.affine_inverse() * piece.global_transform
		var points := PackedVector2Array()
		for surface in copy.mesh.get_surface_count():
			var vertices: PackedVector3Array = copy.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for vertex in vertices:
				var p := view * vertex
				points.append(Vector2(p.x, -p.y) / -p.z)
		var hull := Geometry2D.convex_hull(points)
		if _hulls.is_empty():
			_extent = Rect2(hull[0], Vector2.ZERO)
		_hulls.append(hull)
		for point in hull:
			_extent = _extent.expand(point)


func arrange(area: Vector2, camera: Camera3D) -> void:
	var focal := area.y * .5 / tan(deg_to_rad(camera.fov) * .5)
	position = area * .5 + _extent.position * focal
	size = _extent.size * focal


func _has_point(point: Vector2) -> bool:
	if not Rect2(Vector2.ZERO, size).has_point(point):
		return false
	if blocked.is_valid() and blocked.call(position + point):
		return false
	var projected := _extent.position + point / size * _extent.size
	for hull in _hulls:
		if Geometry2D.is_point_in_polygon(projected, hull):
			return true
	return false


func ink(material: Material) -> void:
	for piece in pieces:
		piece.material_override = material
