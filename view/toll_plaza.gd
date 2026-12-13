extends Node3D
## Le péage suit le repère du tronçon. Les bras pivotent autour de leur moteur.

const Road := preload("res://arcade/road.gd")
const Grid := preload("res://view/biomes/terrain_grid.gd")
const Terrain := preload("res://view/biomes/terrain.gd")
const Toll := preload("res://arcade/toll.gd")
const SEE_AHEAD := 230.0
const GANTRY_Z := 2.30
const DOT_PITCH := 0.151
const DOT_COLUMNS := 6
const BOARD_BEFORE_GATE := 14.0
const DIFFICULTY_WIDTH := 2.76
const ORANGE := Color("#ffb249")
const DIM_ORANGE := Color("#dc903b")
const SIGN_FONT := preload("res://assets/archivo-black.woff2")
const GLYPHS := {
	"−": [0, 0, 0, 31, 0, 0, 0],
	"+": [0, 4, 4, 31, 4, 4, 0],
	"0": [14, 17, 17, 17, 17, 17, 14],
	"1": [4, 12, 4, 4, 4, 4, 14],
	"2": [14, 17, 1, 2, 4, 8, 31],
	"3": [30, 1, 1, 14, 1, 1, 30],
	"4": [2, 6, 10, 18, 31, 2, 2],
	"5": [31, 16, 16, 30, 1, 17, 14],
	"6": [6, 8, 16, 30, 17, 17, 14],
	"7": [31, 1, 2, 4, 8, 8, 8],
	"8": [14, 17, 17, 14, 17, 17, 14],
	"9": [14, 17, 17, 15, 1, 2, 12],
	"%": [24, 25, 2, 4, 8, 19, 3],
}

var _width := 0.0
var _arms: Dictionary[int, Node3D] = {}
var _signals: Dictionary[int, MeshInstance3D] = {}
var _materials: Dictionary[String, StandardMaterial3D] = {}
var _difficulty_board: Node3D
var _difficulty_display: MultiMeshInstance3D
var _difficulty_paint: StandardMaterial3D
var _displayed_difficulty := -1
var _difficulty_glow: SpotLight3D
var _lane_glows: Array[SpotLight3D] = []
var _night_lamps: Dictionary[OmniLight3D, float] = {}


func add_start_preview(parent: Node3D) -> void:
	_build(Road.ROAD_HALF_WIDTH)
	var copy := duplicate(0) as Node3D
	parent.add_child(copy)
	copy.show()


func render_run(run, stage, showroom: bool) -> void:
	var gate_z: float = run.toll_z_at(run.road_z)
	if gate_z == INF:
		gate_z = run.toll_z_at(run.road_z + SEE_AHEAD)
	var ahead: float = gate_z - run.road_z
	visible = not showroom and ahead > -75.0 and ahead < SEE_AHEAD
	if not visible:
		return
	if _width != run.road_half_width:
		_build(run.road_half_width)
	position = Vector3(Grid.center_at(gate_z), 0.0, -ahead)
	position.y = Terrain.ground_bend(global_position, stage.camera)
	rotation.y = -atan(Road.road_slope(gate_z))
	var board_z := gate_z - BOARD_BEFORE_GATE
	var board_origin := get_parent_node_3d().to_global(Vector3(Grid.center_at(board_z), 0.0, run.road_z - board_z))
	board_origin.y += Toll.MEDIAN_HEIGHT + Terrain.ground_bend(board_origin, stage.camera)
	_difficulty_board.global_position = board_origin
	_difficulty_board.rotation.y = -atan(Road.road_slope(board_z)) - rotation.y
	var gate: Toll = run.toll
	var time: float = run.world_driver().time
	var current: int = run.difficulty_percent
	if current != _displayed_difficulty:
		_displayed_difficulty = current
		var text := "%d%%" % current
		_set_dots(_difficulty_display, text)
		var width := (text.length() * DOT_COLUMNS - 1) * DOT_PITCH
		_difficulty_display.scale = Vector3(minf(1.12, DIFFICULTY_WIDTH / width), 1.11, 1.0)
	# Le chiffre reste lisible au creux du clignotement et l'horloge de course suit la pause.
	var pulse := 1.0 if stage.reduced_motion else smoothstep(-0.74, 0.0, cos(TAU * time / 1.50))
	_difficulty_paint.albedo_color = DIM_ORANGE.lerp(ORANGE, pulse)
	_update_lighting(stage.night, absf(ahead), pulse)
	for side: int in [-1, 1]:
		var progress := gate.opening(side, time) if gate != null and gate.z == gate_z else 0.0
		_arms[side].rotation.z = -side * deg_to_rad(83.0) * progress
		_signals[side].material_override = _material("#a7ff9a", true) if progress > 0.5 else _material("#fb573d", true)


func _build(road_half_width: float) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_width = road_half_width
	_displayed_difficulty = -1
	_lane_glows.clear()
	_night_lamps.clear()
	_build_difficulty_sign()
	var edge := road_half_width + Toll.WIDENING
	for side: int in [-1, 1]:
		var outer := float(side) * edge
		var inner := float(side) * Toll.INNER_EDGE
		_build_booth(side, outer)
		_build_gantry(side, outer, inner)
		_build_barrier(side, outer, inner)


func _build_booth(side: int, edge: float) -> void:
	var booth := edge + side * 1.53
	var annex := edge + side * 4.46
	_box(self, Vector3(edge + side * 2.96, 0.06, 0.5), Vector3(5.58, 0.29, 11.6), "#a5a59e")
	_box(self, Vector3(annex, 1.44, -1.32), Vector3(3.12, 2.53, 5.13), "#b9b9ae")
	_box(self, Vector3(annex, 2.79, -1.32), Vector3(3.32, 0.21, 5.39), "#dbded7")
	_box(self, Vector3(annex, 2.99, -2.04), Vector3(0.94, 0.28, 1.56), "#8f999c")
	_box(self, Vector3(annex - side * 0.35, 1.12, 1.28), Vector3(0.91, 1.92, 0.07), "#4d5862")
	_box(self, Vector3(annex - side * 0.70, 1.18, 1.33), Vector3(0.08, 0.11, 0.06), "#b5b79e")
	var porch := Vector3(annex - side * 0.35, 2.38, 1.35)
	_box(self, porch, Vector3(0.44, 0.13, 0.18), "#5b656e")
	_box(self, porch + Vector3(0.0, -0.07, 0.03), Vector3(0.36, 0.04, 0.12), "#ffe3b4", true)
	_add_night_lamp(porch + Vector3(0.0, -0.22, 0.38), Color("#ffd5a2"), 6.4, 1.55)
	_box(self, Vector3(annex - side * 1.58, 1.93, -0.5), Vector3(0.06, 0.72, 1.84), "#234457")
	_box(self, Vector3(booth, 1.56, -0.5), Vector3(1.93, 2.74, 3.03), "#dddcd2")
	_box(self, Vector3(booth, 3.03, -0.5), Vector3(2.16, 0.24, 3.27), "#9aa7ad")
	_box(self, Vector3(booth, 3.17, -0.5), Vector3(2.22, 0.09, 3.33), "#d8dfe1")
	_box(self, Vector3(booth, 2.17, 1.03), Vector3(1.59, 0.99, 0.055), "#25465c")
	_box(self, Vector3(booth + side * 0.72, 2.19, 1.067), Vector3(0.05, 0.97, 0.05), "#778d96")
	_box(self, Vector3(booth - side * 0.97, 2.17, -0.5), Vector3(0.045, 1.00, 2.55), "#305875")
	_box(self, Vector3(booth - side * 0.99, 2.60, -0.47), Vector3(0.06, 0.09, 2.56), "#7e9da8")
	_box(self, Vector3(booth - side * 1.01, 1.65, -0.50), Vector3(0.12, 0.08, 2.72), "#6f7a7e")
	for z: float in [3.44, 5.1]:
		_box(self, Vector3(edge + side * 0.58, 0.66, z), Vector3(0.16, 0.90, 0.16), "#e8e4d7")
		_box(self, Vector3(edge + side * 0.58, 0.85, z), Vector3(0.17, 0.13, 0.17), "#e95843")


func _build_gantry(side: int, edge: float, inner: float) -> void:
	var center := (edge + inner) * 0.5
	var span := absf(edge - inner) + 1.13
	for x: float in [edge + side * 0.65, inner - side * 0.37]:
		_box(self, Vector3(x, 0.43, GANTRY_Z), Vector3(0.62, 0.83, 0.67), "#aaaba2")
		_box(self, Vector3(x, 2.93, GANTRY_Z), Vector3(0.30, 5.33, 0.36), "#596771")
	_box(self, Vector3(center + side * 0.12, 5.55, GANTRY_Z), Vector3(span, 0.22, 0.32), "#89939b")
	_box(self, Vector3(center + side * 0.12, 5.04, GANTRY_Z), Vector3(span, 0.19, 0.34), "#68737b")
	_box(self, Vector3(center, 5.52, GANTRY_Z + 0.09), Vector3(5.46, 1.50, 0.40), "#707b81")
	_box(self, Vector3(center, 5.52, GANTRY_Z + 0.30), Vector3(5.22, 1.24, 0.055), "#171e28")
	for lamp_x: float in [center - 1.43, center + 1.43]:
		_box(self, Vector3(lamp_x, 4.72, GANTRY_Z + 0.04), Vector3(0.66, 0.12, 0.31), "#59636a")
		_box(self, Vector3(lamp_x, 4.65, GANTRY_Z + 0.06), Vector3(0.60, 0.055, 0.25), "#fff0bc", true)
	var hue := "#59caff" if side < 0 else "#ff6d52"
	var sign_z := GANTRY_Z + 0.34
	var display := _make_dot_display(self, Vector3(center + 0.61, 5.51, sign_z), _material(hue, true))
	_set_dots(display, "−10%" if side < 0 else "+10%")
	_add_night_lamp(Vector3(center, 4.52, GANTRY_Z - 0.82), Color("#fff0cf"), 11.75, 2.55)
	_lane_glows.append(_add_sign_light(self, Vector3(center, 5.0, sign_z + 0.29), Color(hue),
		Vector3(0.0, -1.0, 0.78), 15.0, 43.0))
	var icon := Vector3(center - 1.84, 5.49, sign_z)
	for tilt: float in [-1.0, 1.0]:
		var line := _box(self, icon + Vector3(tilt * 0.25, 0.05, 0.0), Vector3(0.93, 0.043, 0.022), hue, true)
		line.rotation.z = -tilt * deg_to_rad(58.0)
	_box(self, icon + Vector3(0, -0.355, 0), Vector3(0.99, 0.045, 0.022), hue, true)
	_box(self, icon + Vector3(0, -0.087, 0.014), Vector3(0.45, 0.15, 0.02), "#cbdce5", true)
	_box(self, icon + Vector3(0, 0.024, 0.013), Vector3(0.27, 0.09, 0.02), "#cbdce5", true)
	for lamp: float in [-0.145, 0.145]:
		_box(self, icon + Vector3(lamp, -0.089, 0.029), Vector3(0.062, 0.049, 0.016), "#365971", true)


func _build_difficulty_sign() -> void:
	_difficulty_board = Node3D.new()
	_difficulty_board.name = "PanneauDifficulte"
	add_child(_difficulty_board)
	_build_trailer(_difficulty_board)

	var frame := Node3D.new()
	frame.position = Vector3(0.0, 2.16, -0.12)
	# Le haut recule pour orienter la face vers le conducteur et sa caméra.
	frame.rotation_degrees.x = -12.0
	_difficulty_board.add_child(frame)
	_box(frame, Vector3.ZERO, Vector3(3.13, 1.94, 0.34), "#db772e")
	_box(frame, Vector3(0.0, 0.93, 0.06), Vector3(3.14, 0.10, 0.31), "#f19a47")
	_box(frame, Vector3(0.0, 0.025, 0.177), Vector3(2.94, 1.75, 0.04), "#111419")

	var title := Label3D.new()
	title.text = "DIFFICULTÉ"
	title.font = SIGN_FONT
	title.font_size = 40
	title.pixel_size = 0.0102
	title.outline_size = 0
	title.modulate = Color("#fff1d2")
	title.position = Vector3(0.0, 0.629, 0.218)
	frame.add_child(title)
	_difficulty_paint = _material("#ffb249", true).duplicate() as StandardMaterial3D
	_difficulty_display = _make_dot_display(frame, Vector3(0.0, -0.169, 0.218), _difficulty_paint, DOT_PITCH)
	_difficulty_glow = _add_sign_light(frame, Vector3(0.0, -0.74, 0.265), ORANGE,
		Vector3(0.0, -0.74, 1.0), 11.5, 58.0)


func _build_trailer(trailer: Node3D) -> void:
	_box(trailer, Vector3(0.0, 0.40, -0.10), Vector3(2.42, 0.22, 1.91), "#bc682d")
	_box(trailer, Vector3(0.0, 0.66, 0.79), Vector3(2.53, 0.27, 0.18), "#42434a")
	for stripe in 8:
		var color := "#f3eee1" if stripe % 2 == 0 else "#e4583e"
		var marker := _box(trailer, Vector3((stripe - 3.5) * 0.292, 0.66, 0.897), Vector3(0.28, 0.179, 0.021), color)
		marker.rotation_degrees.z = -16.0
	_box(trailer, Vector3(0.0, 0.41, 1.13), Vector3(0.19, 0.18, 0.71), "#61676d")
	_box(trailer, Vector3(0.0, 0.38, 1.52), Vector3(0.25, 0.15, 0.17), "#777e82")
	for side: float in [-1.0, 1.0]:
		var tire := _cylinder(trailer, Vector3(side * 1.18, 0.33, -0.45), 0.33, 0.33, 0.29, "#30363b")
		tire.rotation_degrees.z = 90.0
		var hub := _cylinder(trailer, Vector3(side * 1.34, 0.33, -0.45), 0.158, 0.158, 0.053, "#8c9393")
		hub.rotation_degrees.z = 90.0
		_box(trailer, Vector3(side * 1.19, 0.69, -0.46), Vector3(0.45, 0.12, 0.79), "#e29244")
		_box(trailer, Vector3(side * 0.90, 1.06, -0.16), Vector3(0.14, 1.42, 0.16), "#5b636b")
		var brace := _box(trailer, Vector3(side * 0.90, 0.87, -0.54), Vector3(0.10, 1.01, 0.12), "#7b8589")
		brace.rotation_degrees.x = 38.0
		_box(trailer, Vector3(side * 1.07, 0.24, 0.70), Vector3(0.11, 0.42, 0.11), "#777f84")
		_box(trailer, Vector3(side * 1.07, 0.04, 0.70), Vector3(0.37, 0.08, 0.34), "#454c4e")
		_box(trailer, Vector3(side * 0.93, 0.43, 0.886), Vector3(0.23, 0.10, 0.074), "#f7b75a", true)
		var cone := Vector3(side * 0.92, 0.0, 2.67 + side * 0.29)
		_box(trailer, cone + Vector3.UP * 0.035, Vector3(0.48, 0.07, 0.48), "#34373a")
		_cylinder(trailer, cone + Vector3.UP * 0.325, 0.065, 0.19, 0.51, "#f17835")
		_cylinder(trailer, cone + Vector3.UP * 0.366, 0.106, 0.136, 0.101, "#eee8d6")


func _add_night_lamp(at: Vector3, color: Color, reach: float, energy: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = color
	lamp.light_specular = 0.0
	lamp.omni_range = reach
	lamp.omni_attenuation = 0.85
	add_child(lamp)
	_night_lamps[lamp] = energy


func _add_sign_light(parent: Node3D, at: Vector3, color: Color, axis: Vector3, reach: float, angle: float) -> SpotLight3D:
	var lamp := SpotLight3D.new()
	lamp.position = at
	lamp.basis = Basis.looking_at(axis)
	lamp.light_color = color
	lamp.light_specular = 0.0
	lamp.spot_range = reach
	lamp.spot_angle = angle
	lamp.spot_attenuation = 0.88
	lamp.spot_angle_attenuation = 1.25
	parent.add_child(lamp)
	return lamp


func _update_lighting(night: float, distance: float, pulse: float) -> void:
	var proximity := 1.0 - smoothstep(56.0, 95.0, distance)
	var fixtures := proximity * night
	for lamp in _night_lamps:
		lamp.visible = fixtures > 0.001
		lamp.light_energy = _night_lamps[lamp] * fixtures
	var glow := proximity * lerpf(0.09, 1.0, night)
	for lamp in _lane_glows:
		lamp.visible = glow > 0.001
		lamp.light_energy = 1.55 * glow
	_difficulty_glow.visible = glow > 0.001
	_difficulty_glow.light_energy = 1.26 * glow * lerpf(0.58, 1.0, pulse)


func _build_barrier(side: int, edge: float, inner: float) -> void:
	var hinge := edge + side * 0.22
	_box(self, Vector3(hinge, 0.69, 0), Vector3(0.51, 1.36, 0.53), "#e8ad42")
	_box(self, Vector3(hinge, 0.16, 0), Vector3(0.64, 0.26, 0.69), "#787d77")
	_box(self, Vector3(hinge, 1.21, 0.24), Vector3(0.55, 0.40, 0.16), "#d69138")
	_box(self, Vector3(hinge, 1.19, 0.343), Vector3(0.21, 0.22, 0.043), "#35383d")
	_signals[side] = _box(self, Vector3(hinge, 1.19, 0.37), Vector3(0.113, 0.116, 0.039), "#fb573d", true)
	var arm := Node3D.new()
	arm.name = "BarriereGauche" if side < 0 else "BarriereDroite"
	arm.position = Vector3(hinge, 1.04, 0.05)
	add_child(arm)
	_arms[side] = arm
	var length := absf(hinge - inner) - 0.29
	var n := maxi(2, roundi(length / 0.63))
	for i in n:
		_box(arm, Vector3(-side * (i + 0.5) * length / n, 0, 0),
			Vector3(length / n + 0.001, 0.112, 0.135), "#ec573f" if i % 2 == 0 else "#fff3de")


func _make_dot_display(parent: Node3D, at: Vector3, paint: Material, dot_size := 0.108) -> MultiMeshInstance3D:
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * dot_size
	mesh.material = paint
	var display := MultiMeshInstance3D.new()
	display.multimesh = MultiMesh.new()
	display.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	display.multimesh.mesh = mesh
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	display.position = at
	parent.add_child(display)
	return display


func _set_dots(display: MultiMeshInstance3D, message: String) -> void:
	var pixels := PackedVector3Array()
	var center := (message.length() * DOT_COLUMNS - 2) * 0.5
	for char_index in message.length():
		var glyph: Array = GLYPHS[message[char_index]]
		for row in glyph.size():
			for column in range(5):
				if int(glyph[row]) & (1 << (4 - column)):
					var x := char_index * DOT_COLUMNS + column - center
					pixels.append(Vector3(x * DOT_PITCH, (3 - row) * DOT_PITCH, 0.0))
	display.multimesh.instance_count = pixels.size()
	for i in pixels.size():
		display.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, pixels[i]))


func _box(parent: Node3D, at: Vector3, size: Vector3, color: String, luminous := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _part(parent, at, mesh, color, luminous)


func _cylinder(parent: Node3D, at: Vector3, top: float, bottom: float, height: float, color: String) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 12
	mesh.rings = 1
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	return _part(parent, at, mesh, color)


func _part(parent: Node3D, at: Vector3, mesh: Mesh, color: String, luminous := false) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _material(color, luminous)
	instance.position = at
	parent.add_child(instance)
	return instance


func _material(color: String, luminous: bool) -> StandardMaterial3D:
	var key := color + ("+" if luminous else "")
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(color)
		material.roughness = 0.81
		if luminous:
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_materials[key] = material
	return _materials[key]
