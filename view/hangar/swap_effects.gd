extends MeshInstance3D
## Accents de dessin animé dans le décor 3D, synchronisés avec les suspensions.
const Coach := preload("res://view/hangar/display_coach.gd")
const GOLD := Color("ffbf43")
const CREAM := Color("fff3ce")
const LOBES := 6

var _ink := ImmediateMesh.new()
var _cloud := MultiMesh.new()


func _ready() -> void:
	mesh = _ink
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.vertex_color_use_as_albedo = true
	material_override = paint
	var dust := MultiMeshInstance3D.new()
	dust.cast_shadow = SHADOW_CASTING_SETTING_OFF
	var puff := SphereMesh.new()
	puff.radial_segments = 10
	puff.rings = 5
	var tint := StandardMaterial3D.new()
	tint.albedo_color = Color("b9948c")
	tint.roughness = 1.0
	tint.emission_enabled = true
	tint.emission = Color("dfbac2")
	tint.emission_energy_multiplier = .53
	puff.material = tint
	_cloud.mesh = puff
	_cloud.transform_format = MultiMesh.TRANSFORM_3D
	_cloud.instance_count = 2 * LOBES
	dust.multimesh = _cloud
	add_child(dust)
	hide()


func draw_swap(t: float, outgoing: Coach, incoming: Coach) -> void:
	_ink.clear_surfaces()
	_cloud.visible_instance_count = 0
	visible = t > .09 and t < .99
	if not visible:
		return
	if t < .34:
		_puffs(outgoing, (t - .09) / .25, false)
	elif t > .76:
		_puffs(incoming, (t - .76) / .23, true)
	var exit_lines := Coach.beat(t, .27, .395, .59)
	var reverse_lines := Coach.beat(t, .415, .579, .68)
	if maxf(exit_lines, reverse_lines) > .001:
		_ink.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		_streaks(outgoing, 1, exit_lines)
		_streaks(incoming, -1, reverse_lines)
		_ink.surface_end()
	elif t > .806 and t < .97:
		_ink.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		_pop(incoming, (t - .806) / .164)
		_ink.surface_end()


func _puffs(bus: Coach, age: float, braking: bool) -> void:
	# Les nuages restent sur la fosse quand le bus s'éloigne.
	_cloud.visible_instance_count = _cloud.instance_count
	var frame := Basis(Vector3.UP, Coach.Maneuver.PARK)
	for i in _cloud.instance_count:
		var side := -1.0 if i < LOBES else 1.0
		var j := i % LOBES
		var u := clampf((age - .038 * j) * 1.25, 0, 1)
		var size := maxf(.001, (.69 - .082 * j) * sin(PI * pow(u, .7)))
		var step := 1.0 - (1.0 - u) * (1.0 - u)
		var x := bus.dimensions.x * bus.scale.x * .47 + (.52 + .38 * j) * step
		var y := .15 + .33 * u + (.24 if j % 2 else .0) * sin(PI * u)
		var z := bus.dimensions.z * bus.scale.z * (-.32 if braking else .28)
		var point := frame * Vector3(side * x, y, z + .34 * sin(j * 2.4) + .47 * step)
		var shape := Basis.from_scale(Vector3(1.23, .95, 1) * size)
		_cloud.set_instance_transform(i, Transform3D(shape, Coach.CENTER + point))


func _streaks(bus: Coach, direction: int, strength: float) -> void:
	if strength <= 0.0:
		return
	for i in 3:
		var height: float = bus.dimensions.y * (.32 + .16 * i)
		var start := bus.transform * Vector3(direction * bus.dimensions.x * .43,
			height, direction * bus.dimensions.z * .57)
		var end: Vector3 = start + Vector3.LEFT * strength * [1.55, 2.42, 1.17][i]
		_stroke(start, end, .059 * strength, GOLD if i == 1 else CREAM)


func _pop(bus: Coach, age: float) -> void:
	var size := sin(age * PI)
	var origin := bus.position + Vector3(-.2, bus.dimensions.y * bus.scale.y * .76, 0)
	for side: int in [-1, 1]:
		for i in 3:
			var axis := Vector3(side, .05 + i * .38, 0).normalized()
			var start := origin + Vector3.RIGHT * side * (bus.dimensions.z * bus.scale.x * .31 + .57)
			start += axis * (.32 + age * .43)
			_stroke(start + axis * size * (.73 if i == 1 else .49), start, .09 * size, CREAM if i == 1 else GOLD)


func _stroke(a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var normal := (b - a).cross(Vector3.BACK).normalized() * width
	_ink.surface_set_color(color)
	_ink.surface_add_vertex(a + normal)
	_ink.surface_add_vertex(a - normal)
	_ink.surface_add_vertex(b)
