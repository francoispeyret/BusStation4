extends RefCounted
## Composer les poses locales car les sections testées peuvent être hors de l'arbre.

static func bounds(body: MeshInstance3D, rig: Skeleton3D, pose: Transform3D) -> AABB:
	var points := vertices_at_pose(body, rig, pose)
	var box := AABB()
	for i in points.size():
		box = AABB(points[i], Vector3.ZERO) if i == 0 else box.expand(points[i])
	return box

static func vertices_at_pose(body: MeshInstance3D, rig: Skeleton3D, pose: Transform3D) -> PackedVector3Array:
	var skin := body.skin
	var bones := poses(rig)
	for i in bones.size():
		var parent := rig.get_bone_parent(i)
		bones[i] = (pose if parent < 0 else bones[parent]) * bones[i]
	var transforms: Array[Transform3D] = []
	for i in skin.get_bind_count():
		var bone := rig.find_bone(skin.get_bind_name(i))
		transforms.append(bones[bone] * skin.get_bind_pose(i))
	var arrays := body.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var joints: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var points := PackedVector3Array()
	points.resize(vertices.size())
	for i in vertices.size():
		var point := Vector3.ZERO
		for j in range(4 * i, 4 * i + 4):
			if weights[j] > 0.0:
				point += (transforms[joints[j]] * vertices[i]) * weights[j]
		points[i] = point
	return points

static func poses(rig: Skeleton3D) -> Array[Transform3D]:
	var bones: Array[Transform3D] = []
	for i in rig.get_bone_count():
		bones.append(rig.get_bone_pose(i))
	return bones
