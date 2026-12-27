extends "res://view/garage/geometry.gd"
## Servante roulante, tiroir entrouvert et planche d'autocollants.
const Paints := preload("res://view/coach_paints.gd")
const INK := Color("22172a")
const STEEL := Color("c6ccd8")
const TOP := 1.52


func build() -> void:
	var red: Color = Paints.paint("alpin", 0).color
	for x in [-.87, .87]:
		for z in [-.4, .4]:
			var hub := Vector3(x, .097, z)
			cylinder(hub - Vector3.BACK * .05, hub + Vector3.BACK * .05, .097, INK, 20)
			cylinder(hub, hub + Vector3.BACK * .06, .058, STEEL, 16)
			box(hub + Vector3(0, .068, .069), Vector3(.075, .16, .025), Color("565363"), Basis.IDENTITY, .01)
			cylinder(hub, hub + Vector3.BACK * .09, .022, STEEL)
	box(Vector3(0, .81, 0), Vector3(2.02, 1.22, 1.0), red, Basis.IDENTITY, .035)
	box(Vector3(0, .82, .502), Vector3(1.94, 1.16, .018), INK)
	box(Vector3(0, .219, 0), Vector3(2.04, .084, 1.07), red, Basis.IDENTITY, .018)
	for side in [-1, 1]:
		box(Vector3(side * .984, .86, .51), Vector3(.055, 1.22, .08), red, Basis.IDENTITY, .012)
	for y in [.446, .807]:
		box(Vector3(0, y, .535), Vector3(1.9, .34, .075), red, Basis.IDENTITY, .018)
		for x in [-.78, .78]:
			cylinder(Vector3(x, y - .008, .57), Vector3(x, y - .008, .653), .032, INK)
		cylinder(Vector3(-.82, y - .008, .649), Vector3(.82, y - .008, .649), .036, STEEL, 16)
	# Le papier se déroule sur le chant du tiroir, au-dessus des deux poignées.
	box(Vector3(0, 1.026, .62), Vector3(1.88, .04, .24), red.darkened(.3))
	for x in [-.932, .932]:
		box(Vector3(x, 1.188, .62), Vector3(.04, .33, .24), red.darkened(.3))
	box(Vector3(0, 1.17, .733), Vector3(1.9, .32, .055), red, Basis.IDENTITY, .016)
	box(Vector3(0, 1.47, 0), Vector3(2.1, .1, 1.13), red, Basis.IDENTITY, .021)
	for side in [-1, 1]:
		box(Vector3(1.028 * side, 1.54, 0), Vector3(.044, .068, 1.11), red, Basis.IDENTITY, .01)
	box(Vector3(0, 1.54, -.54), Vector3(2.08, .068, .046), red, Basis.IDENTITY, .01)


func finish() -> ArrayMesh:
	var mesh := super.finish()
	# Une seule image imprimée sur le papier. Les UV suivent la longueur
	# déroulée de la feuille, y compris sur l'arrondi du tiroir.
	var bend := PackedVector2Array([Vector2(1.36, .51)])
	for i in 9:
		var angle := i * PI / 16
		bend.append(Vector2(1.253 + .107 * cos(angle), .696 + .107 * sin(angle)))
	bend.append(Vector2(.96, .821))
	var length := 0.0
	for i in range(1, bend.size()):
		length += bend[i].distance_to(bend[i-1])
	var paper := SurfaceTool.new()
	paper.begin(Mesh.PRIMITIVE_TRIANGLES)
	var distance := 0.0
	for i in bend.size():
		if i > 0:
			distance += bend[i].distance_to(bend[i-1])
		var direction := (bend[mini(i+1, bend.size()-1)] - bend[maxi(i-1, 0)]).normalized()
		for side in 2:
			paper.set_normal(Vector3(0, direction.y, -direction.x))
			paper.set_uv(Vector2(side, distance / length))
			paper.add_vertex(Vector3(1.89 * (side - .5), bend[i].x, bend[i].y))
		if i > 0:
			for corner in [0, 1, 2, 2, 1, 3]:
				paper.add_index(2 * (i - 1) + corner)
	var print_material := StandardMaterial3D.new()
	print_material.albedo_texture = preload("res://view/hangar/stickers.svg")
	print_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	print_material.texture_repeat = false
	print_material.roughness = .8
	paper.set_material(print_material)
	paper.commit(mesh)
	return mesh
