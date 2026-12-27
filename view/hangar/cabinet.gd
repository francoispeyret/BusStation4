extends "res://view/garage/geometry.gd"
## Servante roulante, tiroir entrouvert et planche d'autocollants.
const RED := Color("dc2034")
const CHERRY := Color("98122a")
const INK := Color("22172a")
const STEEL := Color("c6ccd8")
const TOP := 1.52


func build() -> void:
	for x in [-.87, .87]:
		for z in [-.4, .4]:
			var hub := Vector3(x, .097, z)
			cylinder(hub - Vector3.BACK * .05, hub + Vector3.BACK * .05, .097, INK, 20)
			cylinder(hub, hub + Vector3.BACK * .06, .058, STEEL, 16)
			box(hub + Vector3(0, .068, .069), Vector3(.075, .16, .025), Color("565363"), Basis.IDENTITY, .01)
			cylinder(hub, hub + Vector3.BACK * .09, .022, STEEL)
	box(Vector3(0, .81, 0), Vector3(2.02, 1.22, 1.0), CHERRY, Basis.IDENTITY, .035)
	box(Vector3(0, .82, .502), Vector3(1.94, 1.16, .018), INK)
	box(Vector3(0, .219, 0), Vector3(2.04, .084, 1.07), RED, Basis.IDENTITY, .018)
	for side in [-1, 1]:
		box(Vector3(side * .984, .86, .51), Vector3(.055, 1.22, .08), RED, Basis.IDENTITY, .012)
	for y in [.446, .807]:
		box(Vector3(0, y, .535), Vector3(1.9, .34, .075), RED, Basis.IDENTITY, .018)
		for x in [-.78, .78]:
			cylinder(Vector3(x, y - .008, .57), Vector3(x, y - .008, .653), .032, INK)
		cylinder(Vector3(-.82, y - .008, .649), Vector3(.82, y - .008, .649), .036, STEEL, 16)
	# Le papier se déroule sur le chant du tiroir, au-dessus des deux poignées.
	box(Vector3(0, 1.026, .62), Vector3(1.88, .04, .24), CHERRY)
	for x in [-.932, .932]:
		box(Vector3(x, 1.188, .62), Vector3(.04, .33, .24), CHERRY)
	box(Vector3(0, 1.17, .733), Vector3(1.9, .32, .055), RED, Basis.IDENTITY, .016)
	box(Vector3(0, 1.47, 0), Vector3(2.1, .1, 1.13), Color("f3343e"), Basis.IDENTITY, .021)
	for side in [-1, 1]:
		box(Vector3(1.028 * side, 1.54, 0), Vector3(.044, .068, 1.11), RED, Basis.IDENTITY, .01)
	box(Vector3(0, 1.54, -.54), Vector3(2.08, .068, .046), RED, Basis.IDENTITY, .01)
	_sheet()


func _sheet() -> void:
	var bend := [Vector2(1.36, .51), Vector2(1.36, .68)]
	for i in 9:
		var angle := i * PI / 16
		bend.append(Vector2(1.253 + .107 * cos(angle), .696 + .107 * sin(angle)))
	bend.append(Vector2(.96, .821))
	for i in range(1, bend.size()):
		var a: Vector2 = bend[i - 1]
		var b: Vector2 = bend[i]
		var delta := b - a
		var slope := Basis(Vector3.RIGHT, -atan2(delta.y, -delta.x))
		box(Vector3(0, a.x + b.x, a.y + b.y) * .5, Vector3(1.89, delta.length() + .003, .009),
			Color("ffe6ac"), slope)
	var star := PackedVector2Array()
	for i in 10:
		star.append(Vector2.UP.rotated(i * PI / 5.0) * (-.142 if i % 2 == 0 else -.074))
	_decal(-.577, star, Color("ffcb12"))
	_decal(-.186, PackedVector2Array([Vector2(-.02,.148), Vector2(.085,.148), Vector2(.012,.029),
		Vector2(.094,.029), Vector2(-.08,-.15), Vector2(-.026,-.019), Vector2(-.103,-.019)]), Color("ff8509"))
	_decal(.213, PackedVector2Array([Vector2(-.184,-.093), Vector2(-.06,.105), Vector2(.006,.035),
		Vector2(.068,.135), Vector2(.19,-.093)]), Color("3197bc"))
	_decal(.267, PackedVector2Array([Vector2(-.06,.038), Vector2(.014,.135), Vector2(.073,.035),
		Vector2(.014,.062)]), Color("f1ffff"), false)
	for i in 8:
		var ray := Vector3(cos(i * PI / 4), sin(i * PI / 4), 0)
		var center := Vector3(.66, 1.15, .836)
		cylinder(center + ray * .113, center + ray * .15, .012, Color("d77113"))
	cylinder(Vector3(.66, 1.15, .822), Vector3(.66, 1.15, .84), .101, Color("a24c12"), 24)
	cylinder(Vector3(.66, 1.15, .84), Vector3(.66, 1.15, .845), .093, Color("ffb415"), 24)


func _decal(x: float, contour: PackedVector2Array, tint: Color, outline := true) -> void:
	var indices := Geometry2D.triangulate_polygon(contour)
	for layer in [0, 1] if outline else [2]:
		var points := PackedVector3Array()
		for uv in contour:
			var p := uv * (1.16 if layer == 0 else 1.0)
			points.append(Vector3(x + p.x, 1.15 + p.y, .825 + layer * .005 - p.y * .06))
		for i in range(0, indices.size(), 3):
			tri(points[indices[i]], points[indices[i+1]], points[indices[i+2]], INK if layer == 0 else tint)
