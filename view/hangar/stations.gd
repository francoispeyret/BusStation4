extends Node3D
## Les pièces sont construites dans leur repère local, puis réparties en
## quatre postes. Le pot et la servante appartiennent au même poste.
const Cabinet := preload("res://view/hangar/cabinet.gd")
const PaintCans := preload("res://view/hangar/paint_cans.gd")
const Posters := preload("res://view/hangar/posters.gd")
const Wheels := preload("res://view/garage/wheels.gd")
const Geometry := preload("res://view/garage/geometry.gd")
const ICONS := preload("res://ui/pickup_popup.gd").ICONS
const DISPLAY := ["spring", "shield", "magnet", "rocket", "snowflake", "alien", "balloon", "gwen_eagle"]
const CART := Vector3(-4.82, 0, .36)
const ANGLE := .235
const HOLDER := Vector3(-1.049, 0, 1.137)

var groups: Array[Node3D] = []
var _finish := StandardMaterial3D.new()


func _ready() -> void:
	_finish.vertex_color_use_as_albedo = true
	_finish.vertex_color_is_srgb = true
	_finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	_finish.roughness = .57
	for title in ["Peinture", "Pneus", "Autocollants", "Pouvoirs"]:
		var group := Node3D.new()
		group.name = title
		groups.append(group)
		add_child(group)
	for i in [0, 2]:
		groups[i].position = CART
		groups[i].rotation.y = ANGLE
	var cabinet := Cabinet.new()
	cabinet.build()
	_piece(2, "Servante", cabinet)
	var posters := Posters.new()
	posters.build()
	_piece(2, "Affiches", posters).position = HOLDER
	var paint := PaintCans.new()
	paint.build()
	var cans := _piece(0, "Pots", paint)
	cans.position.y = Cabinet.TOP
	cans.scale = Vector3(1.09, 1, 1.09)
	var wheels := Wheels.new()
	wheels.build(false)
	groups[1].position = Vector3(5.41, 0, -.38)
	groups[1].rotation.y = -.985
	groups[1].scale = Vector3.ONE * .79
	_piece(1, "Roues", wheels).position = Vector3(3.76, 0, -.94)
	_board()
	_shadow(CART, Vector2(2.94, 1.72), ANGLE)
	_shadow(groups[2].transform * HOLDER, Vector2(.99, .98), 0)
	_shadow(groups[1].position, Vector2(2.45, 1.92), -.34)
	_fill_light(Vector3(-3.9, 3.65, 3.57), 6.3)
	_fill_light(Vector3(4.62, 3.5, 1.88), 4.3)


func _piece(index: int, title: String, model: Geometry) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = title
	piece.mesh = model.finish()
	piece.mesh.surface_set_material(0, _finish)
	piece.layers = 2
	groups[index].add_child(piece)
	return piece


func _board() -> void:
	var model := Geometry.new()
	model.box(Vector3.ZERO, Vector3(5.59, 2.79, .085), Color("e6813e"), Basis.IDENTITY, .04)
	for x in [-2.66, 2.66]:
		for y in [-1.27, 1.27]:
			model.cylinder(Vector3(x, y, .039), Vector3(x, y, .072), .055, Color("2c1e39"))
	groups[3].position = Vector3(-3.68, 3.055, -5.08)
	groups[3].rotation.y = .058
	_piece(3, "Panneau", model)
	for i in DISPLAY.size():
		var icon := Sprite3D.new()
		icon.texture = ICONS[DISPLAY[i]]
		icon.pixel_size = 1.105 / icon.texture.get_width()
		icon.modulate = Color(1.3, 1.25, 1.25)
		icon.position = Vector3((i % 4 - 1.5) * 1.25, .57 - floori(i / 4.0) * 1.13, .082)
		icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		groups[3].add_child(icon)


func _shadow(at: Vector3, extent: Vector2, angle: float) -> void:
	var shade := ShaderMaterial.new()
	shade.shader = preload("res://view/hangar/contact.gdshader")
	shade.render_priority = -2
	var quad := QuadMesh.new()
	quad.size = extent
	var plane := MeshInstance3D.new()
	plane.mesh = quad
	plane.material_override = shade
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plane.transform = Transform3D(Basis(Vector3.UP, angle) * Basis(Vector3.RIGHT, -PI / 2),
		at + Vector3.UP * .012)
	add_child(plane)


func _fill_light(at: Vector3, power: float) -> void:
	var bulb := OmniLight3D.new()
	bulb.position = at
	bulb.light_energy = power
	bulb.light_color = Color("fff2e4")
	bulb.omni_range = 6.1
	bulb.light_cull_mask = 2
	add_child(bulb)
