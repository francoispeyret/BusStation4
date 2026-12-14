extends "res://view/biomes/village_buildings.gd"
## Rangée de maisons mitoyennes du Village, façades vers +Z.
## Le faîtage court sous le ventre. La queue passe au-delà du dernier pignon.

const RIDGE := 10.2
const EAVES := 7.78
const TOWER := Vector3(-22.68, 0, -0.58)
const DIAL := TOWER + Vector3(0, 9.35, 3.23)
const OAK_BASE := Vector3(24.1, 0, 4.65)
const BRASS := Color("#ce9143")


func build() -> Mesh:
	# La chaussée se courbe au loin. Les petites dalles suivent sa projection.
	for i in 15:
		for j in 8:
			if (i >= 12 and j >= 7) or (i == 14 and j >= 6):
				continue
			var center := Vector3(-30 + i * 4, -0.14, -14 + j * 4)
			var color := LIMESTONE.lightened(0.06 * sin(2.1 * i + 4.2 * j))
			_body.box(center, Vector3(4, 0.4, 4), color)
	for i in 4:
		_house(i)
	_tower()
	_old_oak()
	# Porche entre la tour et la première maison.
	_body.box(Vector3(-17.8, 5.35, -0.7), Vector3(4.0, 0.7, 5.4), LIMESTONE)
	_gable(Vector3(-17.8, 5.7, -0.7), Vector2(6.1, 4.2), 1.15, TILE, LIMESTONE, PI / 2.0)
	var result := _body.mesh()
	# Un cadran rétroéclairé reste lisible même quand la tour est à contre-jour.
	var face := Shape.new()
	face.tube(DIAL + Vector3.BACK * 0.24, DIAL + Vector3.BACK * 0.33, 2.24, 2.24, Color("#ffd179"), 32)
	var light := Shape.PAINT.duplicate() as ShaderMaterial
	light.set_shader_parameter(&"luminous", true)
	light.set_shader_parameter(&"always_lit", true)
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, face.mesh().surface_get_arrays(0))
	result.surface_set_material(result.get_surface_count() - 1, light)
	return result


func _house(i: int) -> void:
	var x := 8.0 * (i - 1.5)
	var wall: Color = [Color("#efc17d"), Color("#e6a492"), Color("#f1cf9d"), Color("#b4d7b6")][i]
	var paint: Color = [Color("#317f80"), Color("#356582"), Color("#32796c"), Color("#9c3d56")][i]
	var tile: Color = [Color("#bc4e43"), Color("#cf603d"), TILE, Color("#bd5439")][i]
	var roof := Vector3(x, EAVES, -1.5)
	_body.box(Vector3(x, EAVES * 0.5, -1.5), Vector3(8.0, EAVES, 18.0), wall)
	_body.box(roof - Vector3.UP * 0.14, Vector3(8.0, 0.28, 18.3), OAK)
	_body.box(Vector3(x, 0.26, -1.5), Vector3(8.0, 0.52, 18.22), LIMESTONE)
	_gable(roof, Vector2(19, 8), RIDGE - EAVES, tile, wall, PI / 2.0)
	var door := Vector3(x, 0.06, 7.52)
	_arch(door, Vector3.BACK, 1.62, 2.05, 0.19, paint, TRIM)
	_body.box(door + Vector3(0, 0.09, 0.25), Vector3(2.14, 0.18, 0.67), TRIM)
	_body.lamp_box(door + Vector3(0, 2.10, 0.04), Vector3(1.02, 0.63, 0.06), Color("#ffda94"), Shape.Lens.WINDOW)
	for side: int in [-1, 1]:
		var sill := door + Vector3(2.58 * side, 1.97, 0)
		_window(sill, Vector3.BACK, paint)
		_window(sill + Vector3.UP * 3.48, Vector3.BACK, paint)
		_body.box(door + Vector3(3.88 * side, 3.84, 0), Vector3(0.21, 7.6, 0.16), TRIM)
	_window(door + Vector3.UP * 5.45, Vector3.BACK, paint)
	if i == 0 or i == 3:
		var outer := Vector3.LEFT if i == 0 else Vector3.RIGHT
		for z: float in [-8.0, -4.0, 0.0, 4.0]:
			_window(Vector3(x, 4.3, z) + outer * 4.01, outer, paint)
	if i == 0 or i == 2:
		var chimney := Vector3(x - 1.8 if i == 0 else x + 1.8, EAVES, 6.42)
		_body.box(chimney + Vector3.UP * 1.24, Vector3(0.90, 2.76, 0.91), wall)
		_body.box(chimney + Vector3.UP * 2.59, Vector3(1.12, 0.28, 1.12), TILE)
		Town.awning(_body, door + Vector3.UP * 3.8, Vector3.BACK, 7.3, 1.24, paint)


func _tower() -> void:
	_body.box(TOWER + Vector3.UP * 6.8, Vector3(6.4, 13.6, 6.4), LIMESTONE)
	for side: Vector3 in [Vector3.BACK, Vector3.RIGHT, Vector3.FORWARD, Vector3.LEFT]:
		_masonry(TOWER + side * 3.21, side, 6.2, 15, 0.88, LIMESTONE)
	for y: float in [0.35, 5.7, 13.6, 17.8]:
		_body.box(TOWER + Vector3.UP * y, Vector3(6.93, 0.36, 6.93), TRIM)
	var portal := TOWER + Vector3.BACK * 3.22 + Vector3.UP * 0.53
	_arch(portal, Vector3.BACK, 2.36, 2.76, 0.35, OAK, TRIM)
	_body.box(portal + Vector3(0, -0.22, 0.43), Vector3(3.7, 0.45, 1.1), LIMESTONE)
	for side: int in [-1, 1]:
		_body.lamp_box(portal + Vector3(side * 2.05, 2.85, 0.15), Vector3(0.38, 0.64, 0.37), Color("#ffc764"))
		for end: int in [-1, 1]:
			var corner := TOWER + Vector3(2.82 * side, 15.7, 2.82 * end)
			_body.box(corner, Vector3(0.82, 4.2, 0.82), LIMESTONE)
			_body.box(corner + Vector3.UP * 1.6, Vector3(1.02, 0.31, 1.02), TRIM)
	var bell := TOWER + Vector3.UP * 15.4
	_body.tube(bell, bell + Vector3.UP * 2.42, 1.33, 0.55, BRASS, 12)
	_body.tube(bell, bell + Vector3.UP * 0.37, 1.62, 1.21, BRASS, 12)
	_body.oval(bell - Vector3.UP * 0.23, Vector3(0.31, 0.44, 0.31), IRON)
	var rim := Shape.ring(TOWER + Vector3.UP * 18, Vector2.ONE * 5.34, 4, PI / 4.0)
	var peak := TOWER + Vector3.UP * 22.4
	for i in 4:
		_body.face(rim[i], rim[(i + 1) % 4], peak, SLATE.lightened(i * 0.032))
	_body.oval(peak, Vector3.ONE * 0.39, BRASS)
	_dial(DIAL)


func _dial(origin: Vector3) -> void:
	_body.tube(origin, origin + Vector3.BACK * 0.24, 2.45, 2.45, BRASS, 32)
	var face := origin + Vector3.BACK * 0.39
	for i in 12:
		var angle := TAU * i / 12.0
		var ray := Vector3(sin(angle), cos(angle), 0)
		_body.tube(face + 1.69 * ray, face + 2.05 * ray, 0.072, 0.072, IRON, 4)
	_body.tube(face, face + Vector3(-0.88, -0.91, 0), 0.15, 0.07, IRON, 6)
	_body.tube(face, face + Vector3(1.58, 1.14, 0), 0.10, 0.055, IRON, 6)
	_body.oval(face, Vector3.ONE * 0.21, BRASS)


# La fourche et les bouquets bas s’écartent vers la place. Le dessus de la
# couronne épouse le coude de la queue, qui retombe librement devant l’arbre.
func _old_oak() -> void:
	var fork := OAK_BASE + Vector3(-0.18, 4.24, -0.14)
	_body.tube(OAK_BASE - Vector3.UP * 0.42, OAK_BASE + Vector3.UP * 0.2, 2.92, 2.80, LIMESTONE, 12)
	_body.tube(OAK_BASE + Vector3.UP * 0.2, OAK_BASE + Vector3.UP * 0.26, 2.55, 2.55, Color("#6a883d"), 12)
	_body.tube(OAK_BASE, fork, 1.41, 0.87, OAK, 9)
	_body.tube(fork, OAK_BASE + Vector3(1.5, 9.3, -0.4), 0.84, 0.39, OAK, 8)
	for i in 9:
		var ray := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 9.0 + 0.29)
		_body.tube(OAK_BASE + Vector3.UP * 1.5, OAK_BASE + 2.43 * ray + Vector3.UP * 0.25, 0.63, 0.09, OAK)
		var joint := fork + ray * 2.78 + Vector3.UP * (0.32 + 0.32 * (i % 3))
		# La cime reste basse sous la queue et s’élève du côté de la rue.
		var height := 5.05 + 0.33 * (i % 3) + 2.8 * smoothstep(-0.65, 0.67, ray.x)
		var crown := OAK_BASE + ray * Vector3(4.65, 0.0, 3.76) + Vector3.UP * height
		_body.tube(fork - Vector3.UP * 0.6, joint, 0.52, 0.36, OAK, 6)
		_body.tube(joint, crown, 0.36, 0.17, OAK, 6)
		var green: Color = [Color("#39712f"), Color("#548a2e"), Color("#438442")][i % 3]
		_body.oval(crown, Vector3(3.14, 2.51, 2.58), green, 7, i)
		_body.oval(crown + ray * 1.24 - Vector3.UP * 0.48, Vector3(2.28, 1.86, 1.73), green, 5, i)
		_body.oval(crown - ray * 0.71 + Vector3.UP * 1.36, Vector3(2.69, 1.88, 2.34), green.lightened(0.07), 6, i)
	_body.oval(Vector3(20.51, 6.55, 4.62), Vector3(3.48, 2.24, 3.32), Color("#649932"), 9)
	_body.oval(OAK_BASE + Vector3(0.54, 8.44, 0.17), Vector3(4.33, 3.38, 4.03), Color("#508d34"), 8)
	_body.oval(OAK_BASE + Vector3(2.3, 10.1, -0.82), Vector3(3.81, 3.12, 3.62), Color("#689e39"), 8)
