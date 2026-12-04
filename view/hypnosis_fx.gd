extends Node3D
## Deux traînées lumineuses et des étoiles en orbite au-dessus du poste de conduite.

const ORBIT_RADIUS := 1.53
const ARC_LENGTH := TAU * 0.41
const ARC_STEPS := 32
const TUBE_SIDES := 8
const STAR_SIZES := [0.30, 0.25, 0.33, 0.22, 0.28]

var _arcs: Array[Node3D] = []
var _stars: Array[MeshInstance3D] = []
var _orbit := Node3D.new()
var _light := OmniLight3D.new()
var _started_at := 0.0


func _ready() -> void:
	hide()
	add_child(_orbit)
	var ink := StandardMaterial3D.new()
	# Le mode éclairé permet à GL Compatibility d’afficher l’émission du matériau.
	ink.albedo_color = Color.BLACK
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Dessiner l’effet après la projection des ombres des nuages sur le décor.
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ink.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	ink.disable_ambient_light = true
	ink.disable_fog = true
	ink.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	ink.emission_enabled = true
	ink.emission = Color.WHITE
	ink.emission_energy_multiplier = 1.25
	var halo := ink.duplicate() as StandardMaterial3D
	halo.cull_mode = BaseMaterial3D.CULL_BACK
	halo.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	halo.albedo_color = Color(0.0, 0.0, 0.0, 0.23)
	halo.emission = Color("#ddd2ff")
	halo.emission_energy_multiplier = 0.80
	var arc_mesh := _arc_mesh(0.044)
	var halo_mesh := _arc_mesh(0.09)
	for i in 2:
		var arc := Node3D.new()
		_orbit.add_child(arc)
		_arcs.append(arc)
		_add_piece(arc, arc_mesh, ink)
		_add_piece(arc, halo_mesh, halo)
	var star_ink := ink.duplicate() as StandardMaterial3D
	star_ink.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	star_ink.billboard_keep_scale = true
	var star_mesh := _star_mesh()
	for size: float in STAR_SIZES:
		var star := _add_piece(_orbit, star_mesh, star_ink)
		star.scale = Vector3.ONE * size
		_stars.append(star)
	_light.position = Vector3(0.0, -0.05, 0.58)
	_light.light_color = Color.WHITE
	_light.light_energy = 0.0
	_light.light_specular = 0.35
	_light.omni_range = 3.0
	_light.omni_attenuation = 0.95
	add_child(_light)


func set_light_mask(mask: int) -> void:
	_light.light_cull_mask = mask


func set_active(active: bool, time: float, reduced_motion := false) -> void:
	if not active:
		hide()
		_light.light_energy = 0.0
		return
	if not visible or time < _started_at:
		_started_at = time
	show()
	var age := time - _started_at
	var turn := age * (0.90 if reduced_motion else 3.40)
	var pulse := (0.5 + 0.5 * sin(age * 5.2)) if not reduced_motion else 0.5
	var appear := smoothstep(0.0, 0.23, age)
	var pop := 0.08 * sin(PI * smoothstep(0.0, 0.42, age)) if not reduced_motion else 0.0
	_orbit.scale = Vector3.ONE * (lerpf(0.72, 1.0, appear) + pop)
	_arcs[0].position.y = -0.11
	_arcs[1].position.y = 0.17
	_arcs[0].rotation = Vector3(0.19, turn + 0.10, 0.13)
	_arcs[1].rotation = Vector3(-0.15, turn + PI + 0.08, -0.13)
	for i in _stars.size():
		var phase := TAU * float(i) / _stars.size()
		var angle := phase - turn * 0.79
		var bob := sin(phase * 2.0 + age * 4.0)
		var radius := ORBIT_RADIUS + 0.09 * cos(phase * 2.0)
		var lift := 0.20 + 0.27 * float(i % 2)
		var twinkle := 1.0 if reduced_motion else 0.94 + 0.17 * sin(phase + age * 7.3)
		var star := _stars[i]
		star.position = Vector3(cos(angle) * radius, lift + (0.035 if reduced_motion else 0.20) * bob,
			sin(angle) * radius)
		star.scale = Vector3.ONE * (float(STAR_SIZES[i]) * twinkle)
	_light.light_energy = 1.65 + 0.24 * pulse + 0.63 * (1.0 - appear)


static func _add_piece(parent: Node3D, mesh: Mesh, paint: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.material_override = paint
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece


static func _arc_mesh(width: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in ARC_STEPS + 1:
		var fraction := float(i) / ARC_STEPS
		var angle := (fraction - 0.5) * ARC_LENGTH
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		var taper := lerpf(0.08, 1.0, pow(sin(PI * fraction), 0.44))
		for j in TUBE_SIDES:
			var side := TAU * float(j) / TUBE_SIDES
			var normal := radial * cos(side) + Vector3.UP * sin(side)
			surface.set_normal(normal)
			surface.add_vertex(radial * ORBIT_RADIUS + normal * width * taper)
	for i in ARC_STEPS:
		for j in TUBE_SIDES:
			var start := i * TUBE_SIDES + j
			var next := i * TUBE_SIDES + (j + 1) % TUBE_SIDES
			for index in [start, next, start + TUBE_SIDES, next, next + TUBE_SIDES, start + TUBE_SIDES]:
				surface.add_index(index)
	return surface.commit()


static func _star_mesh() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_normal(Vector3.BACK)
	surface.add_vertex(Vector3.ZERO)
	for i in 10:
		var angle := PI / 2.0 + float(i) * TAU / 10.0
		var radius := 1.0 if i % 2 == 0 else 0.48
		surface.add_vertex(Vector3(cos(angle), sin(angle), 0.0) * radius)
	for i in 10:
		surface.add_index(0)
		surface.add_index(1 + i)
		surface.add_index(1 + (i + 1) % 10)
	return surface.commit()
