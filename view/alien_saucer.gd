extends Node3D
## Même soucoupe pour la rencontre et le bonus. Le diamètre vaut cinq voies.

const Road := preload("res://arcade/road.gd")
const PaintedMesh := preload("res://view/painted_mesh.gd")
const LAMP_SHADER := preload("res://view/alien_saucer_lights.gdshader")
const CANOPY_SHADER := preload("res://view/alien_canopy.gdshader")
const PILOT_SCENE := preload("res://assets/alien-tourist.glb")
const PILOT_SHADER := preload("res://view/alien_pilot.gdshader")
const PILOT_IDLE := &"ChairSitIdle"
const PILOT_SCALE := 4.71
const COCKPIT_LAYER := 1 << 1
const RADIUS := 2.5 * Road.LANE_WIDTH
const DEPTH_SCALE := 0.86
const CANOPY_BASE := 1.63
const CANOPY_RADIUS := 3.00
const CANOPY_RISE := 4.00
const CANOPY_THICKNESS := 0.15
const CANOPY_BANDS := 24
const COCKPIT_FLOOR := 0.40
const BELLY := -0.80
const PANELS := 18
const SECTORS := PANELS * 8
const LAMPS_PER_PANEL := 5
const UPPER_LAMP_RADIUS := 8.67
const STEEL := Color("#9baeb9")
const EDGE := Color("#394956")
const INSET := Color("#273a4b")
const FRAME := Color("#d0ced0")
const COOL := Color("#70f9ff")
const WARM := Color("#ffcc72")
const BOSS_BLUE := Color("#4095ff")
const BOSS_YELLOW := Color("#ffe057")
const BEACON_PERIOD := 3.6

static var _hull: ArrayMesh
static var _seat: Mesh
static var _canopy: Mesh
static var _lamps: MultiMesh

var is_boss := false
var _pilot_animation: AnimationPlayer
var _pilot_idle_length := 0.0
var _pilot_idle_time := -1.0
var _canopy_paint: ShaderMaterial
var _lamp_paint := ShaderMaterial.new()
var _lights := MultiMeshInstance3D.new()
var _ground_lights: Array[SpotLight3D] = []


func _ready() -> void:
	if not _hull:
		_hull = _make_hull()
		_seat = _make_seat()
		_canopy = _make_canopy()
		_lamps = _make_lamps()
	_add_part("Hull", _hull)
	_add_part("PilotSeat", _seat).layers = COCKPIT_LAYER
	_add_pilot()
	var canopy := _add_part("Canopy", _canopy)
	_canopy_paint = _canopy.surface_get_material(0).duplicate()
	canopy.set_surface_override_material(0, _canopy_paint)
	_lamp_paint.shader = LAMP_SHADER
	_lights.name = "RunningLights"
	_lights.multimesh = _lamps
	_lights.material_override = _lamp_paint
	_lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lights)
	if is_boss:
		_make_boss_details()


func sample(time: float, reduced_motion: bool, hit: float, thrust := 0.0) -> void:
	_sample_pilot(time, reduced_motion)
	_canopy_paint.set_shader_parameter("gas_time", 0.0 if reduced_motion else time)
	var boost := thrust * (0.46 if reduced_motion else 1.0)
	_lamp_paint.set_shader_parameter("sweep", 0.0 if reduced_motion else fposmod(time * 0.38, 1.0))
	_lamp_paint.set_shader_parameter("hit", hit * (0.48 if reduced_motion else 1.0))
	_lamp_paint.set_shader_parameter("thrust", boost)
	if is_boss:
		var wave := 0.5 + 0.5 * cos(TAU * time / BEACON_PERIOD)
		var blue := 0.5 if reduced_motion else smoothstep(0.06, 0.94, wave)
		var pulses := Vector2(blue, 1.0 - blue)
		_lamp_paint.set_shader_parameter("beacon_pulse", pulses)
		for i in _ground_lights.size():
			_ground_lights[i].light_energy = lerpf(lerpf(0.28, 5.8, pulses[i]), 7.3, boost)


func _add_pilot() -> void:
	var pilot := PILOT_SCENE.instantiate() as Node3D
	pilot.name = "Pilot"
	pilot.position = Vector3(-0.82, -1.42, 1.18)
	pilot.scale = Vector3.ONE * PILOT_SCALE
	add_child(pilot)
	var cutoff_height := (COCKPIT_FLOOR - 0.30 - pilot.position.y) / PILOT_SCALE
	for mesh: MeshInstance3D in pilot.find_children("*", "MeshInstance3D", true, false):
		var source := mesh.mesh.surface_get_material(0) as BaseMaterial3D
		var paint := ShaderMaterial.new()
		paint.shader = PILOT_SHADER
		paint.set_shader_parameter("albedo_texture", source.albedo_texture)
		paint.set_shader_parameter("roughness", source.roughness)
		paint.set_shader_parameter("cutoff_height", cutoff_height)
		mesh.set_surface_override_material(0, paint)
		mesh.layers = COCKPIT_LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cabin_light := OmniLight3D.new()
	cabin_light.name = "CockpitLight"
	cabin_light.position = Vector3(1.05, 4.45, 2.35)
	cabin_light.light_cull_mask = COCKPIT_LAYER
	cabin_light.light_color = Color("#fff1db")
	cabin_light.light_energy = 2.0
	cabin_light.omni_range = 5.80
	cabin_light.omni_attenuation = 0.75
	add_child(cabin_light)
	_pilot_animation = pilot.get_node("AnimationPlayer")
	_pilot_animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_pilot_idle_length = _pilot_animation.get_animation(PILOT_IDLE).length
	_pilot_animation.play(PILOT_IDLE)
	_sample_pilot(0.0, false)


func _sample_pilot(time: float, reduced_motion: bool) -> void:
	# Échantillonner le temps de course fige la pose pendant une pause.
	var idle_time := 0.0 if reduced_motion else fposmod(time, _pilot_idle_length)
	if idle_time != _pilot_idle_time:
		_pilot_animation.seek(idle_time, true)
		_pilot_idle_time = idle_time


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


func _add_part(part_name: String, mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part


static func _make_hull() -> ArrayMesh:
	var alloy := _surface(_paint(0.38, 0.48))
	var panels := [
		Vector3(0.0, BELLY, 0), Vector3(2.21, BELLY, 0), Vector3(2.42, -0.72, 0),
		Vector3(3.74, -0.72, 0), Vector3(5.50, -0.59, 0), Vector3(6.26, -0.51, 0),
		Vector3(6.39, -0.47, 0), Vector3(8.78, -0.22, 0), Vector3(8.99, -0.13, 0),
		Vector3(RADIUS, 0.05, 0), Vector3(RADIUS, 0.16, 0), Vector3(9.04, 0.30, 0),
		Vector3(8.78, 0.38, 0), Vector3(8.11, 0.48, 0), Vector3(7.97, 0.46, 0),
		Vector3(7.83, 0.53, 0), Vector3(5.53, 1.03, 0), Vector3(5.28, 1.02, 0),
		Vector3(5.12, 1.15, 0), Vector3(3.78, 1.46, 0), Vector3(CANOPY_RADIUS + 0.29, 1.59, 0),
		Vector3(CANOPY_RADIUS + 0.14, 1.72, 0), Vector3(CANOPY_RADIUS - 0.02, 1.72, 0),
		Vector3(CANOPY_RADIUS - 0.26, 1.54, 0), Vector3(CANOPY_RADIUS - 0.54, COCKPIT_FLOOR, 0),
		Vector3(0.0, COCKPIT_FLOOR, 0),
	]
	var colors := [INSET, EDGE, STEEL, EDGE, STEEL, INSET, STEEL, EDGE, FRAME, EDGE, FRAME,
		EDGE, STEEL, INSET, EDGE, STEEL, INSET, FRAME, STEEL, STEEL, EDGE, FRAME, EDGE, INSET, INSET]
	_lathe(alloy, panels, colors, DEPTH_SCALE, true)
	var pearl := _surface(_paint(0.14, 0.58, 0.28))
	var vents := _surface(_paint(0.0, 0.73))
	var ellipsoid := _unit_sphere()
	var box := BoxMesh.new()
	for i in PANELS:
		var angle := TAU * (i + 0.5) / PANELS
		var radial := Vector3(cos(angle), 0, DEPTH_SCALE * sin(angle))
		var yaw := PI * 0.5 - angle
		var pose := Basis(Vector3.UP, yaw)
		_primitive(alloy, box, Transform3D(pose * Basis.from_scale(Vector3(1.31, 0.075, 0.38)),
			radial * 7.17 + Vector3.UP * 0.719), EDGE)
		for slot: float in [-1.0, 0.0, 1.0]:
			var louver := radial * 7.17 + Vector3.UP * 0.766 + pose.x * slot * 0.36
			_primitive(vents, box, Transform3D(pose * Basis.from_scale(Vector3(0.22, 0.045, 0.20)), louver), INSET)
		_oval(vents, ellipsoid, radial * UPPER_LAMP_RADIUS + Vector3.UP * 0.39,
			Vector3(0.63, 0.18, 0.55), INSET, _lamp_yaw(angle))
		_oval(alloy, ellipsoid, radial * 6.44 - Vector3.UP * 0.44, Vector3(0.91, 0.30, 0.91), EDGE)
		_oval(pearl, ellipsoid, radial * 6.44 - Vector3.UP * 0.56, Vector3(0.60, 0.11, 0.60), COOL)
	for outlet: float in [-4.7, 0.0, 4.7]:
		var center := Vector3(outlet, -0.59, 0.0)
		_oval(alloy, ellipsoid, center, Vector3(1.70, 0.42, 1.70), FRAME)
		_oval(vents, ellipsoid, center - Vector3.UP * 0.12, Vector3(1.47, 0.17, 1.47), EDGE)
		_oval(pearl, ellipsoid, center - Vector3.UP * 0.18, Vector3(1.13, 0.06, 1.13), COOL)
	var mesh := _commit(alloy)
	_commit(vents, mesh)
	_commit(pearl, mesh)
	return PaintedMesh.standard(mesh) as ArrayMesh


static func _make_seat() -> Mesh:
	var surface := _surface(_paint(0.04, 0.65))
	var cushion := _unit_sphere()
	_oval(surface, cushion, Vector3(0, 0.66, -0.64), Vector3(1.75, 0.70, 1.50), INSET)
	_oval(surface, cushion, Vector3(0, 1.04, -0.67), Vector3(2.22, 0.48, 1.74), EDGE)
	_oval(surface, cushion, Vector3(0, 1.98, -1.20), Vector3(2.22, 2.20, 0.62), EDGE)
	return PaintedMesh.standard(_commit(surface))


static func _make_canopy() -> Mesh:
	var outer_size := Vector2(CANOPY_RADIUS, CANOPY_RISE)
	var inner_size := outer_size - Vector2.ONE * CANOPY_THICKNESS
	var exterior := _surface(_canopy_paint_for(outer_size, false))
	var interior := _surface(_canopy_paint_for(inner_size, true))
	var outer_profile: Array[Vector3] = [Vector3(inner_size.x, CANOPY_BASE, 0)]
	var inner_profile: Array[Vector3] = []
	var colors: Array[Color] = []
	colors.resize(CANOPY_BANDS + 1)
	colors.fill(Color.WHITE)
	for i in range(CANOPY_BANDS + 1):
		var angle := PI * 0.5 * i / CANOPY_BANDS
		var arc := Vector2(cos(angle), sin(angle))
		outer_profile.append(Vector3(outer_size.x * arc.x, CANOPY_BASE + outer_size.y * arc.y, 0))
		inner_profile.append(Vector3(inner_size.x * arc.x, CANOPY_BASE + inner_size.y * arc.y, 0))
	_lathe(exterior, outer_profile, colors, DEPTH_SCALE, false)
	_lathe(interior, inner_profile, colors, DEPTH_SCALE, false)
	return _commit(interior, _commit(exterior))


static func _canopy_paint_for(size: Vector2, interior: bool) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = CANOPY_SHADER
	paint.render_priority = -1 if interior else 0
	paint.set_shader_parameter("interior_face", interior)
	paint.set_shader_parameter("profile_base", CANOPY_BASE)
	paint.set_shader_parameter("profile_radii", Vector3(size.x, size.y, size.x * DEPTH_SCALE))
	return paint


static func _make_lamps() -> MultiMesh:
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_colors = true
	mesh.use_custom_data = true
	mesh.mesh = _unit_sphere()
	mesh.instance_count = PANELS * LAMPS_PER_PANEL
	for i in mesh.instance_count:
		var a := TAU * (i + 0.5) / mesh.instance_count
		var heading := Basis(Vector3.UP, _lamp_yaw(a))
		var center := Vector3(cos(a), 0.0, DEPTH_SCALE * sin(a)) * UPPER_LAMP_RADIUS + Vector3.UP * 0.47
		var beacon := i % LAMPS_PER_PANEL == 2
		var size := Vector3(0.50, 0.21, 0.31) if beacon else Vector3(0.23, 0.12, 0.21)
		mesh.set_instance_transform(i, Transform3D(heading * Basis.from_scale(size), center))
		mesh.set_instance_color(i, WARM if beacon else COOL)
		mesh.set_instance_custom_data(i, Color(float(i) / mesh.instance_count, float(beacon), 0.0, 1.0))
	return mesh


static func _lamp_yaw(angle: float) -> float:
	# L’axe long des feux suit la tangente de la coque elliptique.
	return PI * 0.5 - atan2(sin(angle), DEPTH_SCALE * cos(angle))


static func _lathe(surface: SurfaceTool, profile: Array, colors: Array, depth: float, plated: bool) -> void:
	for band in range(profile.size() - 1):
		var lower: Vector3 = profile[band]
		var upper: Vector3 = profile[band + 1]
		var normal := Vector2(upper.y - lower.y, lower.x - upper.x).normalized()
		for sector in SECTORS:
			var from := TAU * sector / SECTORS
			var to := TAU * (sector + 1) / SECTORS
			var a := Vector3(cos(from), 0, sin(from))
			var b := Vector3(cos(to), 0, sin(to))
			var normal_a := Vector3(a.x * normal.x, normal.y, a.z * normal.x / depth).normalized()
			var normal_b := Vector3(b.x * normal.x, normal.y, b.z * normal.x / depth).normalized()
			a.z *= depth
			b.z *= depth
			var tint: Color = colors[band]
			if plated and band not in [0, 8, 9, 10] and upper.x > 0.0001:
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
		yaw := 0.0) -> void:
	_primitive(surface, unit, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(size), center), tint)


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
