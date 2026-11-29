extends Node3D
## Même soucoupe pour la rencontre et le bonus. Le diamètre vaut cinq voies.

const Road := preload("res://arcade/road.gd")
const LAMP_SHADER := preload("res://view/alien_saucer_lights.gdshader")
const RADIUS := 2.5 * Road.LANE_WIDTH
const DEPTH_SCALE := 0.86
const BELLY := -0.80
const PANELS := 18
const SECTORS := PANELS * 8
const STEEL := Color("#9baeb9")
const EDGE := Color("#394956")
const INSET := Color("#273a4b")
const FRAME := Color("#d0ced0")
const COOL := Color("#70f9ff")
const WARM := Color("#ffcc72")
const BOSS_BLUE := Color("#4095ff")
const BOSS_YELLOW := Color("#ffe057")
const BEACON_PERIOD := 3.6
const BREAKUP_SECTORS := [1, 4, 2, 5, 3, 0]
const PANELS_PER_SECTOR := 3

static var _hull: ArrayMesh
static var _pilot: ArrayMesh
static var _canopy: Mesh
static var _lamps: MultiMesh
static var _hull_sections: Array[ArrayMesh] = []

var is_boss := false
var _lamp_paint := ShaderMaterial.new()
var _hull_part: MeshInstance3D
var _pilot_part: MeshInstance3D
var _canopy_part: MeshInstance3D
var _lights := MultiMeshInstance3D.new()
var _ground_lights: Array[SpotLight3D] = []
var _sections: Array[MeshInstance3D] = []
var _lost_sections := 0


func _ready() -> void:
	if not _hull:
		_hull = _make_hull()
		_pilot = _make_pilot()
		_canopy = _make_canopy()
		_lamps = _make_lamps()
	_hull_part = _add_part("Hull", _hull)
	_pilot_part = _add_part("Pilot", _pilot)
	_canopy_part = _add_part("Canopy", _canopy)
	_lamp_paint.shader = LAMP_SHADER
	_lights.name = "RunningLights"
	_lights.multimesh = _lamps
	_lights.material_override = _lamp_paint
	_lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lights)
	if is_boss:
		_make_boss_details()


func sample(time: float, reduced_motion: bool, hit: float, power: float) -> void:
	_lamp_paint.set_shader_parameter("sweep", 0.0 if reduced_motion else fposmod(time * 0.38, 1.0))
	_lamp_paint.set_shader_parameter("hit", hit * (0.48 if reduced_motion else 1.0))
	_lamp_paint.set_shader_parameter("power", power)
	if is_boss:
		var wave := 0.5 + 0.5 * cos(TAU * time / BEACON_PERIOD)
		var blue := 0.5 if reduced_motion else smoothstep(0.06, 0.94, wave)
		var pulses := Vector2(blue, 1.0 - blue)
		_lamp_paint.set_shader_parameter("beacon_pulse", pulses)
		for i in _ground_lights.size():
			_ground_lights[i].light_energy = lerpf(0.28, 5.8, pulses[i]) * power


func _make_boss_details() -> void:
	_lamp_paint.set_shader_parameter("boss_lights", true)
	for side: float in [1.0, -1.0]:
		var light := SpotLight3D.new()
		light.name = "BlueGroundLight" if side > 0.0 else "YellowGroundLight"
		light.light_color = BOSS_BLUE if side > 0.0 else BOSS_YELLOW
		light.light_energy = 0.0
		light.light_specular = 0.15
		light.spot_range = 42.0
		light.spot_angle = 53.0
		light.spot_attenuation = 0.70
		light.spot_angle_attenuation = 0.85
		light.position = Vector3(side * 4.7, BELLY, 1.2)
		light.basis = Basis.looking_at(Vector3(side * 0.24, -1.0, 0.11), Vector3.FORWARD)
		add_child(light)
		_ground_lights.append(light)


func show_breakup(lost_sections: int) -> void:
	if lost_sections == _lost_sections:
		return
	_lost_sections = lost_sections
	while _sections.size() < BREAKUP_SECTORS.size():
		prepare_breakup()
	_hull_part.visible = lost_sections == 0
	_lights.visible = lost_sections == 0
	_pilot_part.visible = lost_sections < _sections.size()
	_canopy_part.visible = _pilot_part.visible
	for i in _sections.size():
		_sections[i].visible = lost_sections > 0 and i >= lost_sections


func prepare_breakup() -> void:
	if _sections.size() < BREAKUP_SECTORS.size():
		var i := _sections.size()
		var section := _add_part("HullSection%d" % i, breakup_mesh(i))
		section.hide()
		_sections.append(section)


static func breakup_mesh(index: int) -> ArrayMesh:
	while _hull_sections.size() <= index:
		var sector: int = BREAKUP_SECTORS[_hull_sections.size()]
		_hull_sections.append(_make_hull(sector * PANELS_PER_SECTOR, PANELS_PER_SECTOR))
	return _hull_sections[index]


static func breakup_center(index: int) -> Vector3:
	var angle := TAU * (float(BREAKUP_SECTORS[index]) + 0.5) / BREAKUP_SECTORS.size()
	return Vector3(cos(angle), 0.08, DEPTH_SCALE * sin(angle)) * 5.65


func _add_part(part_name: String, mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part


static func _make_hull(first_panel := 0, panel_count := PANELS) -> ArrayMesh:
	var alloy := _surface(_paint(0.38, 0.48))
	var panels := [
		Vector3(0.0, BELLY, 0), Vector3(2.21, BELLY, 0), Vector3(2.42, -0.72, 0),
		Vector3(3.74, -0.72, 0), Vector3(5.50, -0.59, 0), Vector3(6.26, -0.51, 0),
		Vector3(6.39, -0.47, 0), Vector3(8.78, -0.22, 0), Vector3(8.99, -0.13, 0),
		Vector3(RADIUS, 0.05, 0), Vector3(RADIUS, 0.16, 0), Vector3(9.04, 0.30, 0),
		Vector3(8.78, 0.38, 0), Vector3(8.11, 0.48, 0), Vector3(7.97, 0.46, 0),
		Vector3(7.83, 0.53, 0), Vector3(5.53, 1.03, 0), Vector3(5.28, 1.02, 0),
		Vector3(5.12, 1.15, 0), Vector3(3.78, 1.46, 0), Vector3(2.82, 1.61, 0),
		Vector3(2.50, 1.72, 0), Vector3(2.34, 1.72, 0), Vector3(2.10, 1.54, 0),
		Vector3(0.0, 1.54, 0),
	]
	var colors := [INSET, EDGE, STEEL, EDGE, STEEL, INSET, STEEL, EDGE, FRAME, EDGE, FRAME,
		EDGE, STEEL, INSET, EDGE, STEEL, INSET, FRAME, STEEL, STEEL, EDGE, FRAME, EDGE, INSET]
	var last_panel := first_panel + panel_count
	_lathe(alloy, panels, colors, DEPTH_SCALE, true, first_panel * 8, last_panel * 8)
	var pearl := _surface(_paint(0.14, 0.58, 0.28))
	var vents := _surface(_paint(0.0, 0.73))
	var ellipsoid := _unit_sphere()
	var box := BoxMesh.new()
	for i in range(first_panel, last_panel):
		var angle := TAU * (i + 0.5) / PANELS
		var radial := Vector3(cos(angle), 0, DEPTH_SCALE * sin(angle))
		var yaw := PI * 0.5 - angle
		var pose := Basis(Vector3.UP, yaw)
		_primitive(alloy, box, Transform3D(pose * Basis.from_scale(Vector3(1.31, 0.075, 0.38)),
			radial * 7.17 + Vector3.UP * 0.719), EDGE)
		for slot: float in [-1.0, 0.0, 1.0]:
			var louver := radial * 7.17 + Vector3.UP * 0.766 + pose.x * slot * 0.36
			_primitive(vents, box, Transform3D(pose * Basis.from_scale(Vector3(0.22, 0.045, 0.20)), louver), INSET)
		_oval(vents, ellipsoid, radial * 8.67 + Vector3.UP * 0.39, Vector3(0.63, 0.18, 0.55), INSET)
		_oval(alloy, ellipsoid, radial * 6.44 - Vector3.UP * 0.44, Vector3(0.91, 0.30, 0.91), EDGE)
		_oval(pearl, ellipsoid, radial * 6.44 - Vector3.UP * 0.56, Vector3(0.60, 0.11, 0.60), COOL)
	for outlet: float in [-4.7, 0.0, 4.7]:
		var panel := PANELS / 2 if outlet < 0.0 else 0
		if panel < first_panel or panel >= last_panel:
			continue
		var center := Vector3(outlet, -0.59, 0.0)
		_oval(alloy, ellipsoid, center, Vector3(1.70, 0.42, 1.70), FRAME)
		_oval(vents, ellipsoid, center - Vector3.UP * 0.12, Vector3(1.47, 0.17, 1.47), EDGE)
		_oval(pearl, ellipsoid, center - Vector3.UP * 0.18, Vector3(1.13, 0.06, 1.13), COOL)
	var mesh := _commit(alloy)
	_commit(vents, mesh)
	_commit(pearl, mesh)
	return mesh


static func _make_pilot() -> ArrayMesh:
	var body := _surface(_paint(0.0, 0.91, 0.37))
	var eyes := _surface(_paint(0.08, 0.25))
	var ellipsoid := _unit_sphere()
	var upholstery := Color("#31495e")
	var skin := Color("#b1bcba")
	var shirt := Color("#d63b45")
	var flower := Color("#ffdc8b")
	_oval(body, ellipsoid, Vector3(0, 2.16, -0.39), Vector3(1.22, 1.71, 0.43), upholstery)
	_oval(body, ellipsoid, Vector3(0, 1.92, -0.08), Vector3(1.73, 0.72, 1.51), upholstery)
	_oval(body, ellipsoid, Vector3(0, 2.13, 0.27), Vector3(1.31, 1.18, 0.77), shirt)
	_oval(body, ellipsoid, Vector3(0, 2.51, 0.30), Vector3(0.45, 0.56, 0.38), skin.darkened(0.19))
	_oval(body, ellipsoid, Vector3(0, 2.82, 0.39), Vector3(1.12, 0.93, 0.85), skin)
	_oval(body, ellipsoid, Vector3(0, 3.18, 0.35), Vector3(1.47, 1.20, 1.15), skin)
	_oval(body, ellipsoid, Vector3(0, 2.71, 0.755), Vector3(0.285, 0.035, 0.063), skin.darkened(0.49))
	for side: float in [-1.0, 1.0]:
		_oval(body, ellipsoid, Vector3(side * 0.63, 2.21, 0.33), Vector3(0.57, 0.57, 0.55), shirt,
			Vector3(0.0, 0.0, side * 0.43))
		_oval(body, ellipsoid, Vector3(side * 0.74, 1.96, 0.59), Vector3(0.26, 0.37, 0.67), skin,
			Vector3(0.35, -side * 0.27, 0.0))
		_oval(body, ellipsoid, Vector3(side * 0.23, 2.41, 0.58), Vector3(0.18, 0.39, 0.077), shirt.lightened(0.30),
			Vector3(0.0, 0.0, side * 0.48))
		_oval(eyes, ellipsoid, Vector3(side * 0.40, 3.10, 0.794), Vector3(0.59, 0.30, 0.18), Color("#050b17"),
			Vector3(0.0, side * 0.37, side * 0.46))
		_oval(body, ellipsoid, Vector3(side * 0.45 - 0.08, 3.17, 0.876), Vector3(0.110, 0.043, 0.032), FRAME)
		_oval(body, ellipsoid, Vector3(side * 0.092, 2.878, 0.811), Vector3(0.044, 0.055, 0.038), skin.darkened(0.47))
		for spot: Vector3 in [Vector3(side * 0.44, 2.19, 0.589), Vector3(side * 0.22, 1.99, 0.607),
			Vector3(side * 0.68, 2.34, 0.546)]:
			for petal in 5:
				var angle := TAU * petal / 5.0
				var radial := Vector3(cos(angle), sin(angle), 0)
				_oval(body, ellipsoid, spot + radial * 0.065, Vector3(0.113, 0.064, 0.035), flower,
					Vector3(0.0, 0.0, angle))
			_oval(body, ellipsoid, spot + Vector3.BACK * 0.017, Vector3(0.066, 0.066, 0.035), WARM)
	var mesh := _commit(body)
	_commit(eyes, mesh)
	return mesh


static func _make_canopy() -> Mesh:
	var glass := _paint(0.0, 0.18)
	glass.albedo_color = Color(0.44, 0.87, 0.94, 0.22)
	glass.rim_enabled = true
	glass.rim = 0.85
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var surface := _surface(glass)
	var radii: Array[Vector3] = []
	var colors: Array[Color] = []
	for i in range(16):
		var angle := PI * 0.5 * i / 15.0
		radii.append(Vector3(2.36 * cos(angle), 1.63 + 2.36 * sin(angle), 0))
		if i > 0:
			colors.append(Color.WHITE)
	_lathe(surface, radii, colors, DEPTH_SCALE, false)
	return _commit(surface)


static func _make_lamps() -> MultiMesh:
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.use_custom_data = true
	mesh.mesh = _unit_sphere()
	mesh.instance_count = PANELS * 5
	for i in mesh.instance_count:
		var a := TAU * i / mesh.instance_count
		var heading := Basis(Vector3.UP, PI * 0.5 - a)
		var center := Vector3(8.67 * cos(a), 0.47, DEPTH_SCALE * 8.67 * sin(a))
		var beacon := i % 5 == 2
		var size := Vector3(0.50, 0.21, 0.31) if beacon else Vector3(0.23, 0.12, 0.21)
		mesh.set_instance_transform(i, Transform3D(heading * Basis.from_scale(size), center))
		mesh.set_instance_color(i, WARM if beacon else COOL)
		mesh.set_instance_custom_data(i, Color(float(i) / mesh.instance_count, float(beacon), 0.0, 1.0))
	return mesh


static func _lathe(surface: SurfaceTool, profile: Array, colors: Array, depth: float, plated: bool,
		first_sector := 0, last_sector := SECTORS) -> void:
	for band in range(profile.size() - 1):
		var lower: Vector3 = profile[band]
		var upper: Vector3 = profile[band + 1]
		var normal := Vector2(upper.y - lower.y, lower.x - upper.x).normalized()
		for sector in range(first_sector, last_sector):
			var from := TAU * sector / SECTORS
			var to := TAU * (sector + 1) / SECTORS
			var a := Vector3(cos(from), 0, sin(from))
			var b := Vector3(cos(to), 0, sin(to))
			var normal_a := Vector3(a.x * normal.x, normal.y, a.z * normal.x / depth).normalized()
			var normal_b := Vector3(b.x * normal.x, normal.y, b.z * normal.x / depth).normalized()
			a.z *= depth
			b.z *= depth
			var tint: Color = colors[band]
			if plated and band not in [0, 8, 9, 10, 23]:
				var panel := sector / 8
				var shade := 0.97 + 0.05 * cos(TAU * float(panel % 6) / 6.0)
				if sector % 8 in [0, 7]:
					shade -= 0.08 if band > 11 else 0.045
				tint *= shade
				tint.a = 1.0
			surface.set_color(tint)
			var low_a := a * lower.x + Vector3.UP * lower.y
			var low_b := b * lower.x + Vector3.UP * lower.y
			var high_a := a * upper.x + Vector3.UP * upper.y
			var high_b := b * upper.x + Vector3.UP * upper.y
			if lower.x > 0.0001:
				_vertex(surface, low_a, normal_a)
				_vertex(surface, low_b, normal_b)
				_vertex(surface, high_a, normal_a)
			if upper.x > 0.0001:
				_vertex(surface, low_b, normal_b)
				_vertex(surface, high_b, normal_b)
				_vertex(surface, high_a, normal_a)


static func _oval(surface: SurfaceTool, unit: Mesh, center: Vector3, size: Vector3, tint: Color,
		rotation := Vector3.ZERO) -> void:
	_primitive(surface, unit, Transform3D(Basis.from_euler(rotation) * Basis.from_scale(size), center), tint)


static func _primitive(surface: SurfaceTool, mesh: Mesh, pose: Transform3D, tint: Color) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var normal_basis := pose.basis.inverse().transposed()
	surface.set_color(tint)
	for index in indices:
		_vertex(surface, pose * points[index], (normal_basis * normals[index]).normalized())


static func _vertex(surface: SurfaceTool, point: Vector3, normal: Vector3) -> void:
	surface.set_normal(normal)
	surface.add_vertex(point)


static func _surface(material: Material) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(material)
	return surface


static func _commit(surface: SurfaceTool, mesh: ArrayMesh = null) -> ArrayMesh:
	surface.index()
	return surface.commit(mesh)


static func _paint(metallic: float, roughness: float, emission := 0.0) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.metallic = metallic
	paint.roughness = roughness
	paint.emission_enabled = emission > 0.0
	paint.emission = Color.WHITE
	paint.emission_energy_multiplier = emission
	return paint


static func _unit_sphere() -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 0.50
	mesh.height = 1.0
	mesh.radial_segments = 16
	mesh.rings = 7
	return mesh
