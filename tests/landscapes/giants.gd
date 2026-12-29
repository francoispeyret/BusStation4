extends "../support/check_group.gd"

const GIANT_NODES := {5: "Bélier", 15: "Chat", 25: "Cerf", 35: "Tortue", 45: "Fennec",
	55: "Bernard-l’ermite", 65: "Baleine", 75: "Papillon", 85: "Lapin", 95: "Poule", 105: "PapillonDuCanyon",
	115: "Salamandre", 125: "Roussette", 135: "Flamant", 145: "Éléphant", 155: "Pieuvre"}


func _check_facets(mesh: Mesh, title: String) -> void:
	# Les trois sommets de chaque triangle partagent la normale de la face au repos.
	var arrays := mesh.surface_get_arrays(0)
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var flat := not indices.is_empty()
	for i in range(0, indices.size(), 3):
		var normal := normals[indices[i]]
		if not normal.is_equal_approx(normals[indices[i + 1]]) or not normal.is_equal_approx(normals[indices[i + 2]]):
			flat = false
			break
	_check(flat, title + " conserve ses facettes low poly")
