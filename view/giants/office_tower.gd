extends "res://view/biomes/city_buildings.gd"
## Tour à gradins de Grande ville. Les baies utilisent le vitrage et la
## mise en lumière des bureaux du quartier, avec un étage panoramique.

const HALL := 4.5
const FLOORS := 16
const PITCH := 3.15
const OFFICE_Y := HALL + 6.5 * PITCH
const STONE := Color("#6d888d")
const TRIM := Color("#93a6a1")
const STEEL := Color("#4b5e76")
const BRASS := Color("#c2a277")


func build(feet: Array, base_y: float) -> Mesh:
	var top := HALL + FLOORS * PITCH
	var windows := ShaderMaterial.new()
	windows.shader = preload("res://view/giants/moth_windows.gdshader")
	windows.set_shader_parameter(&"office_y", OFFICE_Y)
	_lit.set_material(windows)
	# Les vitres et les montants affleurent à Z = 0 sur toute la hauteur du Papillon.
	_body.box(Vector3(0, top * 0.5 - 0.05, 3.8), Vector3(19.92, top + 0.10, 7.52), STONE)
	for side: Vector3 in SIDES:
		var long_side := side.x == 0.0
		var reach := (0.0 if side.z < 0.0 else 7.6) if long_side else 10.0
		var shift := 0.0 if long_side else side.x * 3.8
		_bays(side, reach, shift, 8 if long_side else 3)
	# Hall traversant et marquise latérale en retrait de la pointe des ailes.
	_body.box(Vector3(0, HALL - 0.10, 3.8), Vector3(20.3, 0.36, 7.9), TRIM)
	_body.box(Vector3(0, 3.54, -0.75), Vector3(6.6, 0.21, 1.65), BRASS)
	_body.lamp_box(Vector3(0, 3.41, -1.32), Vector3(6.14, 0.06, 0.18), LIGHT)
	for sign_: int in [-1, 1]:
		_body.box(Vector3(2.84 * sign_, 1.70, -1.10), Vector3(0.32, 3.48, 0.32), STONE)
		for edge: float in [0.26, 7.34]:
			_body.box(Vector3(9.74 * sign_, top * 0.5, edge), Vector3(0.57, top, 0.57), TRIM)
	for level in 4:
		var y := top + level * 2.65
		var width := 20.0 - 4.3 * level
		var depth := 7.6 - 1.5 * level
		_body.box(Vector3(0, y, 3.8), Vector3(width + 0.35, 0.40, depth + 0.35), TRIM)
		_body.box(Vector3(0, y + 1.35, 3.8), Vector3(width - 1.2, 2.4, depth - 0.55), STONE)
		for bay in 8 - level * 2:
			var x := 2.15 * (bay - 3.5 + level)
			_panel(Vector3.FORWARD, 0.5 * depth - 4.03, Vector2(x - 0.76, y + 0.68),
				Vector2(x + 0.76, y + 2.25), LIGHT, true)
	var peak := Vector3(0, top + 10.4, 3.8)
	_body.tube(peak, peak + Vector3.UP * 5.8, 0.35, 0.12, STEEL, 6)
	_body.lamp_box(peak + Vector3.UP * 5.8, Vector3(0.34, 0.38, 0.34), Color("#ea6951"))
	var result := _body.mesh()
	_lit.index()
	_lit.commit(result)
	_contacts(result, feet, base_y)
	return result


func _bays(side: Vector3, reach: float, shift: float, count: int) -> void:
	var across := side.cross(Vector3.UP)
	for bay in count:
		var x := shift + (bay + 0.5 - count * 0.5) * 2.5
		var door := absf(x) < 2.0 and side.z < 0.0
		_panel(side, reach, Vector2(x - 1.07, 0.10 if door else 0.6), Vector2(x + 1.07, 3.84),
			LIGHT if door else GLASS, door)
		for level in FLOORS:
			var y := HALL + (level + 0.5) * PITCH
			var panorama := level == 6
			var pattern := (level * 11 + bay * 7 + count) % 17
			var lit := panorama or pattern in [1, 5, 6, 11]
			var color := LIGHT if pattern % 3 else OFFICE_LIGHT
			if panorama:
				color = Color("#ffb75a").lightened(0.08 * (bay % 3))
			elif not lit:
				color = GLASS.lerp(STEEL, 0.18 * (pattern % 5))
			if panorama:
				for edge: float in [-1.4, 1.4]:
					_panel(side, reach, Vector2(x - 1.25, y + edge - 0.08),
						Vector2(x + 1.25, y + edge + 0.08), BRASS)
			var half := Vector2(1.19, 1.32) if panorama else Vector2(1.08, 1.12)
			_panel(side, reach, Vector2(x, y) - half, Vector2(x, y) + half, color, lit)
		if bay + 1 < count:
			var center := side * (reach - 0.045) + across * (x + 1.25)
			var width := across.abs() * 0.23 + side.abs() * 0.09
			for span: Vector2 in [Vector2(HALL, HALL + 6 * PITCH), Vector2(HALL + 7 * PITCH, HALL + FLOORS * PITCH)]:
				_body.box(center + Vector3.UP * (span.x + span.y) * 0.5, width + Vector3.UP * (span.y - span.x), TRIM)


# Les fenêtres émissives ne reçoivent pas l’ombre du soleil. Conserver un
# léger assombrissement sous le thorax et une empreinte au bout de chaque patte.
func _contacts(mesh_: ArrayMesh, feet: Array, base_y: float) -> void:
	var shade := SurfaceTool.new()
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://view/giants/moth_contacts.gdshader")
	shade.begin(Mesh.PRIMITIVE_TRIANGLES)
	shade.set_material(paint)
	_spot(shade, Vector2(0, base_y + 13.5), Vector2(7.5, 10.5), 0.24)
	for foot: Vector3 in feet:
		_spot(shade, Vector2(foot.x, base_y + foot.y - 0.08), Vector2(0.66, 0.49), 0.66)
	shade.commit(mesh_)


func _spot(shade: SurfaceTool, center: Vector2, radii: Vector2, opacity: float) -> void:
	shade.set_color(Color(1.0, 1.0, 1.0, opacity))
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var p := center + radii * corner
		shade.set_uv(corner)
		shade.add_vertex(Vector3(p.x, p.y, -0.018))
