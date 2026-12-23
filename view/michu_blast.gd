extends Node3D
## Explosion sur l’horloge de la séquence. Pas de particules libres après la reprise.

const Michu := preload("res://arcade/bosses/michu.gd")
const Model := preload("res://view/michu_model.gd")
const GROUND := preload("res://view/spider_ground.gdshader")

var glow := OmniLight3D.new()
var fire := MultiMesh.new()
var sparks := MultiMesh.new()
var _smoke := MultiMesh.new()
var _wave := MeshInstance3D.new()
var _scorch := MeshInstance3D.new()
var _fragments: Array[MeshInstance3D] = []
var _starts: Array[Transform3D] = []
var _scrap := ShaderMaterial.new()


func _init() -> void:
	name = "Deflagration"
	add_child(glow)
	glow.light_specular = 0.24
	for mark: MeshInstance3D in [_wave, _scorch]:
		mark.mesh = PlaneMesh.new()
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shader := ShaderMaterial.new()
		shader.shader = GROUND if mark == _scorch else preload("res://view/michu_wave.gdshader")
		mark.material_override = shader
		add_child(mark)
	var flame := ShaderMaterial.new()
	flame.shader = preload("res://view/michu_burst.gdshader")
	var puff := SphereMesh.new()
	puff.radial_segments = 10
	puff.rings = 5
	batch(self, fire, puff, flame, 23, true)
	var flash := StandardMaterial3D.new()
	flash.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.vertex_color_use_as_albedo = true
	flash.vertex_color_is_srgb = true
	batch(self, sparks, BoxMesh.new(), flash, 54)
	var soot := ShaderMaterial.new()
	soot.shader = preload("res://view/engine_smoke.gdshader")
	soot.set_shader_parameter("tint", Color("#625969"))
	soot.set_shader_parameter("size_scale", 2.75)
	batch(self, _smoke, QuadMesh.new(), soot, 20, true)
	hide()


static func batch(parent: Node3D, buffer: MultiMesh, mesh: Mesh, paint: Material, amount: int, custom := false) -> void:
	buffer.transform_format = MultiMesh.TRANSFORM_3D
	buffer.mesh = mesh
	buffer.use_custom_data = custom
	buffer.use_colors = not custom
	buffer.instance_count = amount
	buffer.visible_instance_count = 0
	var part := MultiMeshInstance3D.new()
	part.extra_cull_margin = 12.0
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.material_override = paint
	part.multimesh = buffer
	parent.add_child(part)


func prepare(van: Model) -> void:
	# Même géométrie, mais leur incandescence dépend du souffle et non de la dernière
	# image où le fourgon était encore visible (reprise d’une sauvegarde comprise).
	_scrap.shader = Model.PAINT
	_scrap.set_shader_parameter("night", 0.7)
	_scrap.set_shader_parameter("lamps", 0.0)
	for source: MeshInstance3D in [van.wheels[0], van.wheels[3], van.doors[0], van.doors[1]]:
		var part := MeshInstance3D.new()
		part.mesh = source.mesh
		part.material_override = _scrap
		add_child(part)
		_fragments.append(part)
		_starts.append(van.global_transform.affine_inverse() * source.global_transform)


func render_blast(pose: Transform3D, age: float, finale: bool, reduced: bool, yaw := 0.0) -> void:
	var duration := Michu.OUTRO_SECONDS - Michu.EXPLODE_AT if finale else Michu.BLAST_SECONDS
	var t := clampf(age / duration, 0.0, 1.0)
	visible = t < 1.0
	if not visible:
		return
	transform = pose
	var scale_fx := 1.0 if finale else 0.37
	var power := 1.0 - smoothstep(0.015, 0.52, t)
	glow.position = Vector3.UP * 3.25 * scale_fx
	glow.omni_range = 29.0 * scale_fx
	glow.light_color = Color("#ffde83").lerp(Color("#ff5820"), smoothstep(0.0, 0.27, t))
	glow.light_energy = (2.1 if reduced else 10.0) * power
	# La couronne file au ras de la route, la marque refroidit sur place.
	var radius := scale_fx * lerpf(2.4, 13.2, 1.0 - pow(1.0 - t, 3.0))
	_wave.position.y = 0.11
	_wave.scale = Vector3(radius, 1, radius)
	(_wave.material_override as ShaderMaterial).set_shader_parameter("amplitude",
		(0.42 if reduced else 1.0) * (1.0 - smoothstep(0.06, 0.48, t)))
	_scorch.position.y = 0.069
	_scorch.scale = Vector3(8, 1, 8) * scale_fx
	(_scorch.material_override as ShaderMaterial).set_shader_parameter("decal",
		Vector4(1, power, 0.3, 1.0 - smoothstep(0.57, 1.0, t)))
	_fireballs(t, scale_fx, reduced)
	_embers(t, scale_fx, reduced)
	_debris(age, t, yaw, finale and not reduced)


func _fireballs(t: float, size: float, reduced: bool) -> void:
	var count := 0
	var haze := 0
	for i in (9 if reduced else fire.instance_count):
		var seed := fposmod(0.31 + i * 0.618034, 1.0)
		var a := i * 2.4
		var dir := Vector3(cos(a), 0, sin(a))
		# Noyau immédiat, seconde poussée latérale, puis panache vertical.
		var delay := 0.0 if i < 6 else 0.04 + seed * 0.23
		var u := (t - delay) / (0.64 + 0.36 * seed - delay)
		if u < 0.0 or u >= 1.0:
			continue
		var spread := 1.0 - pow(1.0 - u, 4)
		var radius := (4.1 + 2.96 * seed) * (1.0 - smoothstep(0.24, 1.0, u))
		radius *= lerpf(0.78 if i < 6 else 0.0, 1.0, smoothstep(0.0, 0.17, u))
		var pos := dir * ((1.5 if i < 6 else 0.35) + spread * (2.1 + 4.0 * (1.0 - seed)))
		pos.y = 2.6 + seed * 1.75 + u * (1.8 + seed * 7.6) - 1.6 * u * u
		var basis := Basis(Vector3.UP, a + u * 0.9).scaled_local(Vector3(1.0, 0.88 + 0.25 * seed, 1.0) * radius * size)
		fire.set_instance_transform(count, Transform3D(basis, pos * size))
		var heat := 0.83 - 1.42 * u - 0.41 * seed + 0.15 * sin(a * 1.32)
		fire.set_instance_custom_data(count, Color(heat, seed, 0.0, 1.0))
		count += 1
		if haze < _smoke.instance_count and u > 0.19:
			var drift := pos + dir * 0.7 + Vector3.UP * u * 3.4
			_smoke.set_instance_transform(haze, Transform3D(Basis.IDENTITY, drift * size))
			_smoke.set_instance_custom_data(haze, Color(u, seed, size, smoothstep(0.19, 0.55, u) * size))
			haze += 1
	fire.visible_instance_count = count
	_smoke.visible_instance_count = haze


func _embers(t: float, size: float, reduced: bool) -> void:
	var count := 0
	for i in (0 if reduced else sparks.instance_count):
		var seed := fposmod(0.37 + i * 0.618034, 1.0)
		var u := (t - 0.062 * seed) / (0.52 + 0.28 * seed)
		if u <= 0.0 or u >= 1.0:
			continue
		var velocity := Vector3(cos(2.4 * i), 0, sin(2.4 * i)) * (14.2 + 9.8 * seed)
		velocity.y = 5.0 + 16.0 * fposmod(i * 0.413, 1.0)
		var pos := velocity * (u + 0.105) + Vector3.UP * (3.4 - 10.6 * u * u)
		if pos.y < 0.1:
			continue
		var direction := velocity - Vector3.UP * 21.2 * u
		var streak := Vector3(0.105, 0.105, 1.5 + seed * 2.3) * size * (1.0 - u)
		var basis := Basis.looking_at(direction).scaled_local(streak)
		sparks.set_instance_transform(count, Transform3D(basis, pos * size))
		sparks.set_instance_color(count, Color("#fff9bd").lerp(Color("#ff671a"), u))
		count += 1
	sparks.visible_instance_count = count


func _debris(age: float, t: float, yaw: float, enabled: bool) -> void:
	_scrap.set_shader_parameter("heat", 0.56 * (1.0 - smoothstep(0.0, 0.52, t)))
	for i in _fragments.size():
		var part := _fragments[i]
		part.visible = enabled and t < 0.94
		if not part.visible:
			continue
		var start := Basis(Vector3.UP, yaw) * _starts[i].origin
		var side := -1.0 if i % 2 == 0 else 1.0
		var wheel := i < 2
		var dir := Vector3(side * (7.2 if wheel else 5.3), 9.3 + i * 0.96, 4.7 - 1.3 * i)
		var point := start + dir * age - Vector3.UP * 13.5 * age * age
		var floor_y := 1.15 if wheel else 2.18
		if point.y < floor_y:
			var landing := (dir.y + sqrt(dir.y * dir.y + 54.0 * (start.y - floor_y))) / 27.0
			var bounce := maxf(0.0, age - landing)
			point.y = floor_y + maxf(0.0, bounce * (3.4 - 13.5 * bounce))
		var spin := Vector3(8.7, side * 2.1, 0.7) if wheel else Vector3(4.2, side * 6.4, 3.4)
		var basis := Basis.from_euler(spin * age) * Basis(Vector3.UP, yaw) * _starts[i].basis
		part.transform = Transform3D(basis.scaled(Vector3.ONE * (1.0 - smoothstep(0.66, 0.94, t))), point)
